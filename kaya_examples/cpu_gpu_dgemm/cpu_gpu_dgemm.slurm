#!/bin/bash --login
#SBATCH --job-name=GE-cpu_gpu_dgemm
#SBATCH --partition=gpu
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=24
#SBATCH --gres=gpu:1
#SBATCH --time=00:15:00
#SBATCH --export=ALL

# Load the GNU compiler and CUDA modules
module load gcc/14.3.0
module load cuda/12.9.2

# Leave in, it lists the environment loaded by the modules
module list

# Note: SLURM_JOBID is a unique number for every job.
# These are generic variables
EXECUTABLE=cpu_gpu_dgemm
SCRATCH=$MYSCRATCH/run_cpu_gpu_dgemm/$SLURM_JOBID
RESULTS=$MYGROUP/cpu_gpu_dgemm_results/$SLURM_JOBID

###############################################
# Creates a unique directory in the SCRATCH directory for this job to run in.
if [ ! -d "$SCRATCH" ]; then
    mkdir -p "$SCRATCH"
fi
printf 'SCRATCH is %s\n' "$SCRATCH"

###############################################
# Creates a unique directory in your GROUP directory for the results of this job
if [ ! -d "$RESULTS" ]; then
    mkdir -p "$RESULTS"
fi
printf 'The results directory is %s\n' "$RESULTS"

################################################
# Declare the name of the output file or log file
OUTPUT=cpu_gpu_dgemm.log

#############################################
# Copy executable to SCRATCH
# Then change directory to SCRATCH
cd "$SLURM_SUBMIT_DIR"
cp "$EXECUTABLE" "$SCRATCH"

cd "$SCRATCH"

#############################################
# Run the CPU-GPU DGEMM executable
./"$EXECUTABLE" >> "$OUTPUT"

if [ $? -ne 0 ]; then
    cd "$HOME"
    OUTPUT2=kaya_results.log
    printf '%s with jobID %s Failed\n' "$EXECUTABLE" "$SLURM_JOBID" >> "$OUTPUT2"
else
    cd "$HOME"
    OUTPUT2=kaya_results.log
    printf '%s with jobID %s Succeeded\n' "$EXECUTABLE" "$SLURM_JOBID" >> "$OUTPUT2"
fi

cd "$SCRATCH"

#############################################
# Move output file to the unique results directory
mv "$OUTPUT" "$RESULTS"

cd "$HOME"

###########################
# Clean up SCRATCH
rm -r "$SCRATCH"

printf 'cpu_gpu_dgemm job finished at %s\n' "$(date)"
