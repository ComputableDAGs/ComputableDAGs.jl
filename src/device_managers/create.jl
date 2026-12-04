function _socket_path_from_ids(shared_dir_path::String, id1::UUID, id2::UUID)
    s1 = string(base64encode(UInt128(id1)))
    s2 = string(base64encode(UInt128(id2)))
    return joinpath(shared_dir_path, replace("cdags_$(s1)_$(s2).socket", "/" => "_"))
end

function _file_path_from_ids(shared_dir_path::String, id1::UUID, id2::UUID)
    s1 = string(id1)
    s2 = string(id2)
    return joinpath(shared_dir_path, "cdags_$(s1)_$(s2).txt")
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
        cluster::CDAGCluster{ZMQDeviceManager},
        this::UUID,
    )

Create a [`ZMQDeviceManager`](@ref) from the given cluster for the given
device ID.

See also: [`close_device_manager`](@ref)
"""
function create_device_manager(
        cluster::CDAGCluster{ZMQDeviceManager},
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
        @debug "Setting up off_machine communication"

        if !isdir(shared_dir_path)
            @debug "Path for temporary IPC sockets '$shared_dir_path' did not exist, creating"
            mkpath(shared_dir_path)
        end
    end

    # TODO: can we make sure this resolves to an interface that has infiniband/high bandwidth?
    hostname = gethostname()

    @debug "Connecting to off_machine devices, own socket is on hostname '$(hostname)'"
    tcp_sockets = Dict{UUID, Socket}()
    # Set up own TCP socket per off-machine device
    for dev in devices_off_machine
        tcp_sockets[dev.id] = Socket(ctx, PAIR)

        # smaller id creates the socket, bigger id connects
        if this < dev.id
            port = _bind_tcp_on_free_port(tcp_sockets[dev.id], hostname)

            filepath = _file_path_from_ids(shared_dir_path, this, dev.id)
            @debug "Bound to $hostname:$port, writing file for other device at $(filepath)"
            open(filepath, "w") do f
                print(f, "$(hostname):$(port)")
            end
        else
            filepath = _file_path_from_ids(shared_dir_path, dev.id, this)
            while !isfile(filepath)
                sleep(0.001)
                yield()
            end
            @debug "Done waiting for file"
            msg = readline(filepath)
            rm(filepath)
            @debug "Received info from other device to connect to $msg, connecting"
            connect(tcp_sockets[dev.id], "tcp://$(msg)")
        end

        @debug "Connected to device $(dev.id)"
    end

    # Set up own IPC socket per on-machine device
    ipc_sockets = Dict{UUID, Socket}()
    for dev in devices_on_machine
        @debug "connecting/binding $dev on $this"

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

    @debug "Device Manager created"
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
    @debug "closing ZMQ Device Manager with ID $this"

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
