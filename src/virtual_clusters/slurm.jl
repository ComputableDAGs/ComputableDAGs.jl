"""
    to_sbatch(cdag::ComputableDAG)

Produce files containing source code for a slurm execution.
An sbatch file requests the resources as defined by the CDAG's
virtual cluster.
"""
function to_sbatch(cdag::ComputableDAG)
    # TBW
end
