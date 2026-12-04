#!/bin/bash --login
#SBATCH --job-name=GE-GPU_VectorAddition_OpenMP
#SBATCH --partition=gpu
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --gres=gpu:1
# -N is equivalent to --nodes
# -n is equivalent to --ntasks
# -c is equivalent to --cpus-per-task
#SBATCH --mem-per-cpu=4GB
# the default is 1G per cpu(core)
# HINT!
# --mem=0 is a special case and grants the job access to all the memory on each node!
#SBATCH --time=00:15:00
#SBATCH --export=NONE

# Load the NVIDIA HPC SDK environment
module load nvhpc/25.5

# leave in, it lists the environment loaded by the modules
module list

#  Note: SLURM_JOBID is a unique number for every job.
#  These are generic variables
EXECUTABLE=GPU_VectorAddition_OpenMP
SOURCE=GPU_VectorAddition_OpenMP.c
SCRATCH=$MYSCRATCH/run_GPU_VectorAddition_OpenMP/$SLURM_JOBID
RESULTS=$MYGROUP/GPU_VectorAddition_OpenMP_results/$SLURM_JOBID

###############################################
# Creates a unique directory in the SCRATCH directory for this job to run in.
if [ ! -d $SCRATCH ]; then
    mkdir -p $SCRATCH
fi
printf 'SCRATCH is %s\n' "$SCRATCH"

###############################################
# Creates a unique directory in your GROUP directory for the results of this job
if [ ! -d $RESULTS ]; then
    mkdir -p $RESULTS
fi
printf 'the results directory is %s\n' "$RESULTS"

################################################
# declare the name of the output file or log file
OUTPUT=GPU_VectorAddition_OpenMP.log

#############################################
#   Copy input files to $SCRATCH
#   then change directory to $SCRATCH

cp $SOURCE $SCRATCH

cd $SCRATCH
ls -al

#############################################
# Compile the code on the allocated GPU node.
# -gpu=ccnative detects the architecture of the available GPU.

STATUS=0
nvc -O2 -mp=gpu -gpu=ccnative $SOURCE -o $EXECUTABLE || STATUS=$?

#############################################
# Run the executable only if compilation succeeded.
# Mandatory offloading prevents execution on the CPU.

if [ $STATUS -eq 0 ]; then
    export OMP_TARGET_OFFLOAD=MANDATORY
    srun -n 1 -c $SLURM_CPUS_PER_TASK ./$EXECUTABLE >> ${OUTPUT} || STATUS=$?
fi

#############################################
# Record whether the job succeeded or failed.

if [ $STATUS -ne 0 ]; then
    cd
    OUTPUT2=kaya_results.log
    printf '%s with jobID %s Failed\n' "$EXECUTABLE" "$SLURM_JOBID" >> "$OUTPUT2"
else
    cd
    OUTPUT2=kaya_results.log
    printf '%s with jobID %s Succeeded\n' "$EXECUTABLE" "$SLURM_JOBID" >> "$OUTPUT2"
fi

cd $SCRATCH

#############################################
# $OUTPUT file to the unique results dir
# note this can be a cp (copied) or mv (moved)

if [ -f $OUTPUT ]; then
    cp $OUTPUT ${RESULTS}
fi

cd $HOME

###########################
# Clean up $SCRATCH

rm -r $SCRATCH

printf 'GPU_VectorAddition_OpenMP job finished at %s\n' "$(date)"

exit $STATUS