"""
    insert_node(cdag::ComputableDAG, )

Adds the node to the DAG on the DAG's entry device.
"""
function insert_node(cdag::ComputableDAG, node::Node)
    return cdag.nodes[node.id] = node
end

function _insert_node!(
        cdag::ComputableDAG,
        node::Node;
        track::Boolean = true,
        invalidate_cache = true
    )
    @assert !haskey(cdag.nodes, node.id) "Node to insert already exists!"

    # 1: mute
    cdag.nodes[node.id] = node

    # 2: keep track
    if (track)
        push!(cdag.diff.added_nodes, node)
    end

    # 3: invalidate caches
    if (!invalidate_cache)
        return node
    end
    push!(cdag.dirty_nodes, node.id)

    return node
end

function _insert_dependency_edge!(
        cdag::CDAG,
        node1::Node,
        node2::Node;
        index::Int = 0,
        track::Boolean = true,
        invalidate_cache::Boolean = true
    )
    @assert (node2 ∉ dependents(node1)) && (node1 ∉ dependencies(node2)) "Dependency edge to insert already exists"

    # 1: mutate
    # edge points from node1 to node2
    push!(node1.dependents, node2.id)
    push!(node2.dependencies, (node1.id, index))

    # 2: keep track
    if (track)
        # TODO: is it okay to act as if this is one edge
        # or does the diff *need* to accumulate hyperedges?
        # Does it even need to be a struct or is Tuple{Node, Node} enough?
        push!(cdag.diff.added_dependency_edges, make_dependency_edge(node1, node2, index))
    end

    # 3: invalidate caches
    if (!invalidate_cache)
        return nothing
    end

    push!(cdag.dirty_nodes, node1.id)
    push!(cdag.dirty_nodes, node2.id)

    return nothing
end

function _insert_schedule_edge!(
        cdag::CDAG,
        node1::Node,
        node2::Node;
        track::Boolean = true,
        invalidate_cache::Boolean = true
    )
    @assert antecedent(node1) == NULL_ID "node1 already has an antecedent"
    @assert precedent(node2) == NULL_ID "node2 already has a precedent"

    # 1: mutate
    node1.antecedent = node2.id
    node2.precedent = node1.id

    # 2: keep track
    if (track)
        push!(cdag.diff.added_scheduler_edges, make_scheduler_edge(node1, node2, index))
    end

    # 3: invalidate caches
    if (!invalidate_cache)
        return nothing
    end

    push!(cdag.dirty_nodes, node1.id)
    return push!(cdag.dirty_nodes, node2.id)
end
