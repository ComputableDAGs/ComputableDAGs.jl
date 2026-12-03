using UUIDs
using Random
using ComputableDAGs
using VirtualClusters
using ComputableDAGs: Machine, Cluster, device_manager_type, local_devices, network_devices
using ComputableDAGs: ZMQDeviceManager, CPU

RNG = Random.Xoshiro(987)

@testset "Cluster" begin
    cpu1 = CPUCore(2, 4.0)
    cpu2 = CPUCore(2, 4.0)
    m1 = Machine(ncores = 8, cores = cpu1, ntasks = 1)
    m2 = Machine(ncores = 4, cores = cpu2, ntasks = 1)
    c = VirtualCluster{ZMQDeviceManager}([m1, m2])
end
