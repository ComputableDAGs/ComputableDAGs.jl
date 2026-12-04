using UUIDs
using Random
using ComputableDAGs
using VirtualClusters
using ComputableDAGs: Machine, CDAGCluster, device_manager_type, local_devices, network_devices
using ComputableDAGs: ZMQDeviceManager

RNG = Random.Xoshiro(987)

@testset "Cluster" begin
    cpu1 = CPUCore(2, 4.0)
    cpu2 = CPUCore(2, 4.0)
    eg1 = ExecGroup(8, cpu1)
    eg2 = ExecGroup(4, cpu2)
    m1 = Machine(; exec_groups = [eg1], ntasks = 1)
    m2 = Machine(; exec_groups = [eg2], ntasks = 1)
    vc = VirtualCluster()
    add!(vc, m1)
    add!(vc, m2)
    c = CDAGCluster{ZMQDeviceManager}(vc, eg1.id)
end
