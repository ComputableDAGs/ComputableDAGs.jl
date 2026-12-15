"""
    ComputableDAG

The representation of the graph as a set of [`Node`](@ref)s, connected by
hyperedges representing data dependencies, and connected by normal edges to
represent scheduling order.

This object should only be accessed and interacted with through its functional
interface, as the internal state is not always 'clean', i.e., the node list
might not be exactly what a user expects at every given point in time.

See also: [`nodes`](@ref).
"""
struct ComputableDAG
    nodes::Dict{UUID, Node}
    dev_nodes::Dict{UUID, DeviceNode}

    vc::VirtualCluster

    # TODO: add operation stack, diff, etc. back in

    # A stack keeping all applied operations before the current state.
    # This allows to push onto or pop again to return to previous states.
    applied_operations::Stack{AppliedOperation}

    # Queued operations that have been stacked already but not yet been
    # actually evaluated. They are applied when necessary.
    operations_to_apply::Deque{Operation}

    # A struct listing all operations that are possible from the last time
    # this was updated
    # Should be accessed only through the interface, which updates it before
    # returning if necessary
    possible_operations::PossibleOperations

    # Keeps track of nodes that have been touched by operations, requiring
    # a recomputation of possible operations for them
    dirty_nodes::Set{UUID}

    # A up-to-date diff of the current state to the state of the CDAG
    # the last time the diff was cleared
    diff::Diff
end
