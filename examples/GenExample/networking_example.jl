using UUIDs
using Random
using ComputableDAGs
using GenExample

using ComputableDAGs: Tape, TapeRack, lower, tape_function, to_var_name
using ComputableDAGs: AbstractInstruction, ExprAssignment, FunctionCall,
    SendInstruction, RecvInstruction, CPU, Cluster, Machine, ZMQDeviceManager,
    AbstractDevice, tape_files

ComputableDAGs.init(GenExample)

RNG = Random.Xoshiro(654)

cpu0 = CPU(1, false)
cpu1 = CPU(1, false)
cpu2 = CPU(1, true)

machine1 = Machine([cpu0, cpu1], false)
machine2 = Machine([cpu2], true)
cluster = Cluster{ZMQDeviceManager}([machine1, machine2])

data_ids = Dict{Int, UUID}()
data_syms = Dict{Int, Symbol}()

for i in 0:8
    data_ids[i] = UUIDs.uuid1()
    data_syms[i] = Symbol(to_var_name(data_ids[i]))
end

tape0 = Tape(
    ExprAssignment[],
    AbstractInstruction[
        RecvInstruction(cpu2, false, data_ids[0], Int),
        RecvInstruction(cpu1, true, data_ids[1], Int),
        FunctionCall(f2, (), [data_syms[0], data_syms[1]], [data_syms[2]]),
        SendInstruction(cpu1, true, data_ids[2]),
        FunctionCall(f1, (), [data_syms[2]], [data_syms[5]]),
        SendInstruction(cpu1, true, data_ids[5]),
    ],
    :output,
    cpu0
)
tape1 = Tape(
    ExprAssignment[],
    AbstractInstruction[
        RecvInstruction(cpu2, false, data_ids[0], Int),
        FunctionCall(f1, (), [data_syms[0]], [data_syms[1]]),
        SendInstruction(cpu0, true, data_ids[1]),
        SendInstruction(cpu2, false, data_ids[1]),
        FunctionCall(f1, (), [data_syms[1]], [data_syms[3]]),
        RecvInstruction(cpu0, true, data_ids[2], Int),
        FunctionCall(f2, (), [data_syms[2], data_syms[3]], [data_syms[6]]),
        RecvInstruction(cpu0, true, data_ids[5], Int),
        RecvInstruction(cpu2, false, data_ids[7], Int),
        FunctionCall(f3, (), [data_syms[5], data_syms[6], data_syms[7]], [data_syms[8]]),
        SendInstruction(cpu2, false, data_ids[8]),
    ],
    :output, # unused since this is not the entry device
    cpu1
)
tape2 = Tape(
    ExprAssignment[
        ExprAssignment(Expr(:call, getindex, :input, 1), :data),
    ],
    AbstractInstruction[
        FunctionCall(f1, (), [:data], [data_syms[0]]),
        SendInstruction(cpu1, false, data_ids[0]),
        SendInstruction(cpu0, false, data_ids[0]),
        RecvInstruction(cpu1, false, data_ids[1], Int),
        FunctionCall(f1, (), [data_syms[1]], [data_syms[4]]),
        FunctionCall(f1, (), [data_syms[4]], [data_syms[7]]),
        SendInstruction(cpu1, false, data_ids[7]),
        RecvInstruction(cpu1, false, data_ids[8], Int),
        FunctionCall(identity, (), [data_syms[8]], [:output]),
    ],
    :output,
    cpu2
)

tape_rack = TapeRack(Dict{AbstractDevice, Tape}((cpu0 => tape0, cpu1 => tape1, cpu2 => tape2)))

files = tape_files(tape_rack, cluster, GenExample)

# not quite correct, would need to make sure that dev2 is the entry device
i = 0
for file in files
    open("out/dev$(i).jl", "w") do f
        if startswith(file, "entry")
            println(f, "f = include(\"$(basename(file))\")")
            println(f, "f((1,))")
        else
            println(f, "include(\"$(basename(file))\")")
        end
    end
    global i += 1
end

## Create sbatch file using VirtualClusters.jl
using VirtualClusters

c = VirtualCluster()

dir = dirname(@__FILE__)

t0 = MachineTask("apptainer exec ~/repos/cluster-utils/CUDA_apptainer.sif julia --project=$(dir) $(dir)/out/dev0.jl", 1, 1)
t1 = MachineTask("apptainer exec ~/repos/cluster-utils/CUDA_apptainer.sif julia --project=$(dir) $(dir)/out/dev1.jl", 1, 1)
t2 = MachineTask("apptainer exec ~/repos/cluster-utils/CUDA_apptainer.sif julia --project=$(dir) $(dir)/out/dev2.jl", 1, 1)

m1 = VirtualClusters.Machine(2, CPUCore(2, 4.0), [t0, t1], 2)
m2 = VirtualClusters.Machine(1, CPUCore(2, 4.0), [t2], 1)

add!(c, m1)
add!(c, m2)

conf = SlurmAllocConfig(; job_name = "gen_ex", time = "10:00")

open("out/sbatch_genexample.sh", "w") do f
    println(f, to_sbatch(c; config = conf, modules = ["apptainer/1.5.0"]))
end
