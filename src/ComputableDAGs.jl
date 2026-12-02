"""
    ComputableDAGs

A module containing tools to represent computations as DAGs.
"""
module ComputableDAGs

using UUIDs
using ZMQ
using Serialization
using Base64

using RuntimeGeneratedFunctions
RuntimeGeneratedFunctions.init(@__MODULE__)

export ComputableDAG, CDAG, Cluster, tape_files
export @compute_task, @assemble_cdag

include("utility.jl")

include("tasks/types.jl")
include("nodes/types.jl")
include("computable_dags/types.jl")
include("devices/types.jl")
include("device_managers/types.jl")
include("machines/types.jl")
include("instructions/types.jl")
include("tapes/types.jl")

include("tasks/properties.jl")
include("tasks/macros.jl")

include("nodes/create.jl")
include("nodes/print.jl")
include("nodes/properties.jl")

include("computable_dags/create.jl")
include("computable_dags/macros.jl")
include("computable_dags/properties.jl")

include("devices/create.jl")
include("devices/properties.jl")

include("instructions/utils.jl")
include("instructions/code_gen.jl")

include("device_managers/utils.jl")
include("device_managers/communication.jl")
include("device_managers/create.jl")
include("device_managers/code_gen.jl")

include("machines/utils.jl")

include("tapes/code_gen.jl")
include("tapes/create.jl")

end # module ComputableDAGs
