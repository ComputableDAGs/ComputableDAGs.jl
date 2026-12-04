"""
    Tape{ACC_T}

Lowered representation of a computation, generated from a [`ComputableDAG`](@ref).

The `ACC_T` template parameter defines which target architecture the tape compiles for.
This must be consistent with the given device, which needs to have that accelerator, or
none if `ACC_T` is `CPUCore`
"""
struct Tape{ACC_T <: Union{Accelerator, CPUCore}}
    input_assignment_code::Vector{ExprAssignment}
    schedule::Vector{AbstractInstruction}
    output_symbol::Symbol
    device::Device
end

"""
    TapeRack

A collection of tapes, one tape per device in the target executor. Generated from a [`ComputableDAG`](@ref).
"""
struct TapeRack
    tapes::Dict{Device, Tape}
end
