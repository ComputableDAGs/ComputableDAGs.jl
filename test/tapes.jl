using ComputableDAGs
using UUIDs
using Random
using VirtualClusters

using ComputableDAGs: Tape, TapeRack, lower, tape_function, to_var_name
using ComputableDAGs: AbstractInstruction, ExprAssignment, FunctionCall,
    SendInstruction, RecvInstruction, Machine, ZMQDeviceManager

ComputableDAGs.init(@__MODULE__)

RNG = Random.Xoshiro(654)

square(x) = x * x
foo(x, y) = y - x
bar(x, y, z) = (x * y, x * z)

TEST_CPU = CPUCore(2, 2.0)
TEST_DEV = Device(2, TEST_CPU)
TEST_MACHINE = Machine(; exec_groups = [TEST_DEV])
TEST_VC = VirtualCluster()
add!(TEST_VC, TEST_MACHINE)
TEST_CLUSTER = CDAGCluster{ZMQDeviceManager}(TEST_VC, TEST_DEV.id)

TESTING_TAPE = Tape{typeof(TEST_CPU)}(
    [ExprAssignment(Expr(:call, getindex, :input, 1), :x)],
    AbstractInstruction[
        FunctionCall(square, (2,), Symbol[], [:t_1]),          # t_1 = square(2)
        FunctionCall(foo, (), [:t_1, :x], [:t_2]),             # t_2 = foo(t_1, x)
        FunctionCall(bar, (2,), [:t_1, :t_2], [:t_3, :t_4]),   # (t_3, t_4) = bar(2, t_1, t_2)
        FunctionCall(foo, (), [:t_3, :t_4], [:output]),        # output = foo(t_3, t_4)
    ],
    :output,
    TEST_DEV
)

@testset "Construction and Execution" begin
    func = tape_function(TESTING_TAPE, TEST_CLUSTER, @__MODULE__)
    @test -6 == func(5)
end

@noinline function function_barrier(tape, cluster, input)
    func = tape_function(tape, cluster, @__MODULE__)
    return func(input)
end

@testset "Test World Age Problems" begin
    @test -14 == function_barrier(TESTING_TAPE, TEST_CLUSTER, 1)
end

function f1(x)
    return 2 * x
end

function f2(x, y)
    return x + y
end

function f3(x, y, z)
    return x * y + z
end

@testset "Multiple Device Test" begin
    cpu0 = CPUCore(1, 2.0)
    cpu1 = CPUCore(1, 2.0)
    cpu2 = CPUCore(1, 2.0)

    eg0 = Device(2, cpu0)
    eg1 = Device(2, cpu1)
    eg2 = Device(2, cpu2)

    machine = Machine(; exec_groups = [eg0, eg1, eg2])
    vc = VirtualCluster()
    add!(vc, machine)
    cluster = CDAGCluster{ZMQDeviceManager}(vc, eg2.id)

    data_ids = Dict{Int, UUID}()
    data_syms = Dict{Int, Symbol}()

    for i in 0:8
        data_ids[i] = UUIDs.uuid1()
        data_syms[i] = Symbol(to_var_name(data_ids[i]))
    end

    tape0 = Tape{CPUCore}(
        ExprAssignment[],
        AbstractInstruction[
            RecvInstruction(eg2.id, true, data_ids[0], Int),
            RecvInstruction(eg1.id, true, data_ids[1], Int),
            FunctionCall(f2, (), [data_syms[0], data_syms[1]], [data_syms[2]]),
            SendInstruction(eg1.id, true, data_ids[2]),
            FunctionCall(f1, (), [data_syms[2]], [data_syms[5]]),
            SendInstruction(eg1.id, true, data_ids[5]),
        ],
        :output,
        eg0
    )
    tape1 = Tape{CPUCore}(
        ExprAssignment[],
        AbstractInstruction[
            RecvInstruction(eg2.id, true, data_ids[0], Int),
            FunctionCall(f1, (), [data_syms[0]], [data_syms[1]]),
            SendInstruction(eg0.id, true, data_ids[1]),
            SendInstruction(eg2.id, true, data_ids[1]),
            FunctionCall(f1, (), [data_syms[1]], [data_syms[3]]),
            RecvInstruction(eg0.id, true, data_ids[2], Int),
            FunctionCall(f2, (), [data_syms[2], data_syms[3]], [data_syms[6]]),
            RecvInstruction(eg0.id, true, data_ids[5], Int),
            RecvInstruction(eg2.id, true, data_ids[7], Int),
            FunctionCall(f3, (), [data_syms[5], data_syms[6], data_syms[7]], [data_syms[8]]),
            SendInstruction(eg2.id, true, data_ids[8]),
        ],
        :output, # unused since this is not the entry device
        eg1
    )
    tape2 = Tape{CPUCore}(
        ExprAssignment[
            ExprAssignment(Expr(:call, getindex, :input, 1), :data),
        ],
        AbstractInstruction[
            FunctionCall(f1, (), [:data], [data_syms[0]]),
            SendInstruction(eg1.id, true, data_ids[0]),
            SendInstruction(eg0.id, true, data_ids[0]),
            RecvInstruction(eg1.id, true, data_ids[1], Int),
            FunctionCall(f1, (), [data_syms[1]], [data_syms[4]]),
            FunctionCall(f1, (), [data_syms[4]], [data_syms[7]]),
            SendInstruction(eg1.id, true, data_ids[7]),
            RecvInstruction(eg1.id, true, data_ids[8], Int),
            FunctionCall(identity, (), [data_syms[8]], [:output]),
        ],
        :output,
        eg2
    )

    tape0_func = tape_function(tape0, cluster, @__MODULE__)
    tape1_func = tape_function(tape1, cluster, @__MODULE__)
    tape2_func = tape_function(tape2, cluster, @__MODULE__)

    t0_task = Threads.@spawn tape0_func()
    t1_task = Threads.@spawn tape1_func()
    t2_task = Threads.@spawn tape2_func((1,))

    @test isnothing(fetch(t0_task))
    @test isnothing(fetch(t1_task))
    @test fetch(t2_task) == 184
end
