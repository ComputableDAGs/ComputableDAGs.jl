function _socket_path_from_ids(shared_dir_path::String, id1::UUID, id2::UUID)
    s1 = string(base64encode(UInt128(id1)))
    s2 = string(base64encode(UInt128(id2)))
    return joinpath(shared_dir_path, "cdags_$(s1)_$(s2).socket")
end

function _bind_tcp_on_free_port(socket::Socket, hostname::String)
    port = MANAGEMENT_PORT + 1
    cont = true
    while cont
        try
            bind(socket, "tcp://$(hostname):" * string(port))
            cont = false
        catch e
            if e isa StateError
                port += 1
            else
                rethrow(e)
            end
        end
    end

    return port
end

"""
    create_device_manager(
        cluster::Cluster{ZMQDeviceManager},
        this::UUID,
    )

Create a [`ZMQDeviceManager`](@ref) from the given cluster for the given
device ID.

See also: [`close_device_manager`](@ref)
"""
function create_device_manager(
        cluster::Cluster{ZMQDeviceManager},
        this::UUID;
        shared_dir_path::String = joinpath(homedir(), ".ipc_comm/"),
        local_ipc_path::String = "/tmp/",
    )
    ctx = ZMQ.context()

    devices_on_machine = local_devices(cluster, this)
    devices_off_machine = network_devices(cluster, this)

    # TODO: set up socket on management port with some sort of publish/subscribe protocol for every device to publish
    # its own address/port and collect every other device's address/port
    if !isempty(devices_off_machine)
        @info "Setting up off_machine communication"

        if !isdir(shared_dir_path)
            @info "Path for temporary IPC sockets '$shared_dir_path' did not exist, creating"
            mkpath(shared_dir_path)
        end
    end

    # Set up own IPC sockets per off-machine device in a shared filesystem first
    tcp_ipc_sockets = Dict{UUID, Socket}()
    @info "Setting up temporary ipc sockets in $(shared_dir_path)"
    for dev in devices_off_machine
        @info "temporarily connecting/binding $dev on $this for off machine networking"

        tcp_ipc_sockets[dev.id] = Socket(ctx, PAIR)

        # smaller id creates the socket, bigger id connects
        if this < dev.id
            @info "Creating socket file '$(_socket_path_from_ids(shared_dir_path, this, dev.id))'"
            bind(tcp_ipc_sockets[dev.id], "ipc://" * _socket_path_from_ids(shared_dir_path, this, dev.id))
        else
            @info "Connecting to socket file '$(_socket_path_from_ids(shared_dir_path, dev.id, this))'"
            # TODO: make this a non-busy wait somehow
            while !issocket(_socket_path_from_ids(shared_dir_path, dev.id, this))
                sleep(0.001)
                yield()
            end
            @info "Done waiting"
            connect(tcp_ipc_sockets[dev.id], "ipc://" * _socket_path_from_ids(shared_dir_path, dev.id, this))
        end
    end

    # TODO: can we make sure this resolves to an interface that has infiniband/high bandwidth?
    hostname = gethostname()

    @info "Connecting to off_machine devices, own socket is on hostname '$(hostname)'"
    tcp_sockets = Dict{UUID, Socket}()
    # Set up own TCP socket per off-machine device
    for dev in devices_off_machine
        tcp_sockets[dev.id] = Socket(ctx, PAIR)

        # smaller id creates the socket, bigger id connects
        if this < dev.id
            # creating socket means we find a free port, open it, and send the connection info to the corresponding device
            port = _bind_tcp_on_free_port(tcp_sockets[dev.id], hostname)

            @info "Bound to $hostname:$port, sending to other device"
            # ZMQ.send(tcp_ipc_sockets[dev.id], _serialize("$(hostname):$(port)"))
        else
            # connecting to the socket means we wait for the other side to open theirs, which means waiting for a message on the corresponding temporary ipc socket telling us where to connect, then connecting accordingly
            msg = _deserialize(ZMQ.recv(tcp_ipc_sockets[dev.id]))
            @info "Received info from other device to connect to $msg"

            connect(tcp_sockets[dev.id], "tcp://$(msg)")
        end
    end

    # Close temporary IPC sockets for tcp setup again
    @info "Removing temporary ipc sockets"
    for (dev_id, s) in tcp_ipc_sockets
        close(s)
        # only remove the ones this device created
        if (this < dev_id)
            try
                sock_path = _socket_path_from_ids(shared_dir_path, this, dev_id)
                rm(sock_path)
            catch
                @warn "failed to remove socket file"
            end
        end
    end


    # Set up own IPC socket per on-machine device
    ipc_sockets = Dict{UUID, Socket}()
    for dev in devices_on_machine
        @info "connecting/binding $dev on $this"

        ipc_sockets[dev.id] = Socket(ctx, PAIR)

        # smaller id creates the socket, bigger id connects
        if this < dev.id
            bind(ipc_sockets[dev.id], "ipc://" * _socket_path_from_ids(local_ipc_path, this, dev.id))
        else
            # TODO: make this a non-busy wait somehow
            while !issocket(_socket_path_from_ids(local_ipc_path, dev.id, this))
                sleep(0.001)
                yield()
            end
            connect(ipc_sockets[dev.id], "ipc://" * _socket_path_from_ids(local_ipc_path, dev.id, this))
        end
    end

    @info "Device Manager created"
    # TODO: add off-machine devices here

    return ZMQDeviceManager(
        shared_dir_path,
        tcp_sockets,
        ipc_sockets,
    )
end

"""
    close_device_manager(manager::ZMQDeviceManager, this::UUID)

Closes the own sockets of the given manager and deletes the temporary socket files.

See also: [`create_device_manager`](@ref)
"""
function close_device_manager(manager::ZMQDeviceManager, this::UUID)
    @info "closing ZMQ Device Manager with ID $this"

    # RAII would be cool :(
    for (dev_id, s) in manager.ipc_sockets
        close(s)
        # only remove the ones this device created
        if (this < dev_id)
            try
                sock_path = _socket_path_from_ids("/tmp/", this, dev_id)
                rm(sock_path)
            catch
                @warn "failed to remove socket file"
            end
        end
    end
    for (_, s) in manager.tcp_sockets
        close(s)
    end

    return nothing
end
