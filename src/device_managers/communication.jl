"""
    send(dm::ZMQDeviceManager, on_machine::Val{true}, destination_dev::UUID, data::Any, data_id::UUID)

Sends the given data to the device manager with the given dest UUID.
"""
function send(dm::ZMQDeviceManager, on_machine::Val{true}, destination_dev::UUID, data::Any, ::UUID)
    dest_socket = dm.ipc_sockets[destination_dev]

    content = _serialize(data)

    @debug "Trying to send $(length(content)) Bytes to $(dest_socket) (on_device through ipc)"
    return ZMQ.send(dest_socket, content)
end

function send(dm::ZMQDeviceManager, on_machine::Val{false}, destination_dev::UUID, data::Any, ::UUID)
    dest_socket = dm.tcp_sockets[destination_dev]

    content = _serialize(data)

    @debug "Trying to send $(length(content)) Bytes to $(dest_socket) (off_device through tcp)"
    return ZMQ.send(dest_socket, content)
end

"""
    get(dm::ZMQDeviceManager, on_machine::Val{true}, origin_dev::UUID, data_id::UUID, ::Type{T})::T where {T}

Get the value with the given ID from the buffer and subsequently delete it
from the buffer. It will be cast into the given type. If the requested value
was not yet received, this function will block until it arrived.

The `on_machine` Val{boolean} switch determines which of the sockets the function
tries to receive from. `true` uses the IPC socket to receive from a device in
the same machine, `false` receives from the TCP socket.
"""
function get(dm::ZMQDeviceManager, on_machine::Val{true}, origin_dev::UUID, data_id::UUID, ::Type{T})::T where {T}
    origin_socket = dm.ipc_sockets[origin_dev]

    @debug "Trying to receive from $(origin_socket) (on_device through ipc)"
    msg = ZMQ.recv(origin_socket)

    return _deserialize(msg)
end

function get(dm::ZMQDeviceManager, on_machine::Val{false}, origin_dev::UUID, data_id::UUID, ::Type{T})::T where {T}
    origin_socket = dm.tcp_sockets[origin_dev]

    @debug "Trying to receive from $(origin_socket) (off_device through tcp)"
    msg = ZMQ.recv(origin_socket)

    return _deserialize(msg)
end
