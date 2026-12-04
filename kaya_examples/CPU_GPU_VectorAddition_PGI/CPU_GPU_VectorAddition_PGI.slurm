#!/bin/bash --login

#SBATCH --job-name=CPU_GPU_VectorAddition_PGI
#SBATCH --partition=gpu
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1
#SBATCH --time=00:15:00
#SBATCH --export=ALL

# ----------------------------------------------------------
# Load compiler module
# ----------------------------------------------------------

module load nvhpc/25.5

module list

# ----------------------------------------------------------
# Define executable and directories
# ----------------------------------------------------------

EXECUTABLE=CPU_GPU_VectorAddition_PGI

SCRATCH="$MYSCRATCH/run_CPU_GPU_VectorAddition_PGI/$SLURM_JOB_ID"

RESULTS="$MYGROUP/CPU_GPU_VectorAddition_PGI_results/$SLURM_JOB_ID"

OUTPUT=CPU_GPU_VectorAddition_PGI.log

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
# Run OpenACC vector addition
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
