"""
    device_manager_type(::CDAGCluster{T})

Helper function which returns the device manager type of the given cluster.
"""
device_manager_type(::CDAGCluster{T}) where {T} = T

"""
    has_device(machine::Machine, device_id::UUID)

Return whether the `Device` with the given id is part of the
[`Machine`](@ref).
"""
function has_device(machine::Machine, device_id::UUID)
    return any(dev -> dev.id == device_id, machine.exec_groups)
end

"""
    has_devices(cluster::CDAGCluster, device_id::UUID)

Return whether the `Device` with the given id is part of the
[`CDAGCluster`](@ref).
"""
function has_device(cluster::CDAGCluster{T}, device_id::UUID) where {T}
    no_machines = sum(has_device.(cluster.virtual_cluster.machines, Ref(device_id)))

    if no_machines > 1
        @warn "device with id $device_id is part of more than one machine ($no_machines machines) in the given cluster"
    end

    return no_machines >= 1
end

"""
    local_devices(cluster::CDAGCluster, device_id::UUID)

Return the vector of other devices in the [`CDAGCluster`](@ref) that are
reachable without network, i.e., that live on the same [`Machine`](@ref).
"Other" devices means excluding the one with the given device id.

See also: [`network_devices`](@ref)
"""
function local_devices(cluster::CDAGCluster, device_id::UUID)
    for (m, num) in cluster.virtual_cluster.machines
        num == 1 || @warn "Virtual cluster has an exec group with multiplicity, this is ignored by CDAGs\nexec_group: $(m)"
        if has_device(m, device_id)
            return filter(dev -> dev.id != device_id, m.exec_groups)
        end
    end
    @warn "local_devices requested of a device (id: $device_id) that is not part of the cluster"
    return Device[]
end

"""
    network_devices(cluster::CDAGCluster, device_id::UUID)

Return the list of other devices in the [`CDAGCluster`](@ref) that are
only reachable through the network, i.e., that live on other
[`Machine`](@ref)s.

See also: [`local_devices`](@ref)
"""
function network_devices(cluster::CDAGCluster, device_id::UUID)
    devs = Device[]
    for (m, num) in cluster.virtual_cluster.machines
        num == 1 || @warn "Virtual cluster has an exec group with multiplicity, this is ignored by CDAGs\nexec_group: $(m)"
        if !has_device(m, device_id)
            append!(devs, m.accelerators)
        end
    end

    return devs
end

"""
    is_entry_device(cluster::CDAGCluster, device_id::UUID)

Return whether the given `device_id` is that of the entry device in the given [`CDAGCluster`](@ref).
"""
function is_entry_device(cluster::CDAGCluster, device_id::UUID)
    return cluster.entry_dev_id == device_id
end

"""
    is_entry_device(cluster::CDAGCluster, device::ExecGroup)

Return whether the given `ExecGroup` is the entry device in the given [`CDAGCluster`](@ref).
"""
function is_entry_device(cluster::CDAGCluster, device::ExecGroup)
    return is_entry_device(cluster, device.id)
end
