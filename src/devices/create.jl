"""
    CPU(nthreads::Int, entry_dev::Bool)

Construct a CPU device with a random ID and the given properties.
"""
function CPU(nthreads::Int, entry_dev::Bool)
    return CPU(UUIDs.uuid1(), nthreads, entry_dev)
end
