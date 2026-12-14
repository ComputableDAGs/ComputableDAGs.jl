"""
    ComputableDAG()

Construct and return an empty [`ComputableDAG`](@ref).

This implicitly creates a single execution group in its
virtual cluster.
"""
function ComputableDAG()
    v = VirtualCluster()
    d = ExecGroup(1, CPUCore(2, 4.0))
    m = Machine(; exec_groups = [d])

    add!(v, m)

    return ComputableDAG(v)
end

function ComputableDAG(vc::VirtualCluster)
    dev_node_dict = Dict{UUID, DeviceNode}()

    for (m, _) in vc.machines
        for exec_group in m.exec_groups
            dev_node = DeviceNode(UUIDs.uuid1(), NULL_UUID, exec_group.id)
            dev_node_dict[dev_node.id] = dev_node
        end
    end

    return ComputableDAG(
        Dict{UUID, Node}(),
        dev_node_dict,
        vc
    )
end
