"""
    _serialize(data::Any)

Small wrapper function serializing the given data into something usable as a Message on sockets.
"""
function _serialize(data::Any)
    iob = IOBuffer()
    serialize(iob, data)
    seekstart(iob)
    return read(iob)
end

"""
    _deserialize(message::ZMQMessage)

Small wrapper function deserializing the given ZMQMessage into the original data.
"""
function _deserialize(message::ZMQ.Message)
    iob = IOBuffer(message)
    return deserialize(iob)
end
