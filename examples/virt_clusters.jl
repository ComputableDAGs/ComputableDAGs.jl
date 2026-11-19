using VirtualClusters

# make an sbatch script for local node execution

c = VirtualCluster()

project_root = "/home/reinha57/repos/ComputableDAGs.jl"

machine = Machine(
    6,
    CPUCore(2, 4.0),
    MachineTask[
        MachineTask("apptainer exec CUDA_apptainer.sif julia --project=$(project_root) $(project_root)/testbed/ipc_communication/example.jl -n 128 -d 0 -s tcp --data 1024", 1, 1),
        MachineTask("apptainer exec CUDA_apptainer.sif julia --project=$(project_root) $(project_root)/testbed/ipc_communication/example.jl -n 128 -d 1 -s tcp --data 1024", 1, 1),
        MachineTask("apptainer exec CUDA_apptainer.sif julia --project=$(project_root) $(project_root)/testbed/ipc_communication/example.jl -n 128 -d 2 -s tcp --data 1024", 1, 1),
    ],
    3,
    "cpu-skylake"
)

add!(c, machine)

modules = String["cuda/13.2", "apptainer/1.5.0"]

slurm_config = SlurmAllocConfig(;
    job_name = "cdags_example",
    time = "0:10:00",
)

println(to_sbatch(c; modules = modules, config = slurm_config))
