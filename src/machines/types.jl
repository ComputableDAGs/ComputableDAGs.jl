"""
    CDAGCluster{DEV_MANAGER <: AbstractDeviceManager}

A thin wrapper around a VirtualClusters.jl Cluster. It contains additional
information about the entry device, namely its ID.

A cluster represents the entirety of the hardware that a
[`ComputableDAG`](@ref) can be executed on. It is made up of one or more
[`Machine`](@ref)s. It also knows about the type of
[`AbstractDeviceManager`](@ref) used by the cluster.
"""
struct CDAGCluster{DEV_MANAGER <: AbstractDeviceManager}
    virtual_cluster::VirtualCluster
    entry_dev_id::UUID
end
