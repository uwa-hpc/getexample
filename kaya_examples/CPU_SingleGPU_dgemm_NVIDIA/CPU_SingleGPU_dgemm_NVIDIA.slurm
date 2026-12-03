#!/bin/bash --login

#SBATCH --job-name=CPU_SingleGPU_dgemm_NVIDIA
#SBATCH --partition=gpu
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=24
#SBATCH --gres=gpu:1
#SBATCH --time=00:15:00
#SBATCH --export=ALL

# ----------------------------------------------------------
# Load compiler and CUDA modules
# ----------------------------------------------------------

module load gcc/14.3.0
module load cuda/12.9.2

module list

# ----------------------------------------------------------
# Define executable and directories
# ----------------------------------------------------------

EXECUTABLE=CPU_SingleGPU_dgemm_NVIDIA

SCRATCH="$MYSCRATCH/run_CPU_SingleGPU_dgemm_NVIDIA/$SLURM_JOB_ID"

RESULTS="$MYGROUP/CPU_SingleGPU_dgemm_NVIDIA_results/$SLURM_JOB_ID"

OUTPUT=CPU_SingleGPU_dgemm_NVIDIA.log

# ----------------------------------------------------------
# Create directories
# ----------------------------------------------------------

mkdir -p "$SCRATCH"
mkdir -p "$RESULTS"

printf 'Scratch directory: %s\n' "$SCRATCH"
printf 'Results directory: %s\n' "$RESULTS"

# ----------------------------------------------------------
# Copy executable to scratch
# ----------------------------------------------------------

cd "$SLURM_SUBMIT_DIR"

cp "$EXECUTABLE" "$SCRATCH/"

cd "$SCRATCH"

# ----------------------------------------------------------
# Run DGEMM
# ----------------------------------------------------------

./"$EXECUTABLE" > "$OUTPUT" 2>&1
EXIT_CODE=$?

# ----------------------------------------------------------
# Save results
# ----------------------------------------------------------

cp "$OUTPUT" "$RESULTS/"

if [ "$EXIT_CODE" -eq 0 ]; then
    printf '%s with job ID %s succeeded\n' \
        "$EXECUTABLE" "$SLURM_JOB_ID" >> "$HOME/kaya_results.log"
else
    printf '%s with job ID %s failed (exit code %s)\n' \
        "$EXECUTABLE" "$SLURM_JOB_ID" "$EXIT_CODE" \
        >> "$HOME/kaya_results.log"
fi

# ----------------------------------------------------------
# Clean up
# ----------------------------------------------------------

rm -rf "$SCRATCH"

printf 'Job finished at %s\n' "$(date)"

exit "$EXIT_CODE"
