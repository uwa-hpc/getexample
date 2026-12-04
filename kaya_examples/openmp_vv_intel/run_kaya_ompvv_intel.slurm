#!/bin/bash --login
#SBATCH --job-name=OMPVV_kaya_Intel
#SBATCH --partition=work
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --time=00:15:00
#SBATCH --output=ompvv_kaya_intel_%j.out

# Load Intel oneAPI compiler suite and set OpenMP thread count
module use /uwahpc/rocky9/modulefiles/intel/2023.0
module load compiler
module list
export OMP_NUM_THREADS=4

# Define repository paths (GE_DIR resolves to the root of getexamples)
GE_DIR="$(cd "$SLURM_SUBMIT_DIR/../.." && pwd)"
OMPVV_DIR="$HOME/OpenMP_VV"
REPORT_FILE="$SLURM_SUBMIT_DIR/ompvv_kaya_intel_${SLURM_JOB_ID}.out"

# Verify OpenMP_VV and $GE_DIR/src exist
if [ ! -d "$OMPVV_DIR" ]; then
    printf "ERROR: %s not found. Run ./README first.\n" "$OMPVV_DIR"
    exit 1
fi

if [ ! -d "$GE_DIR/src" ]; then
    printf "ERROR: %s/src not found.\n" "$GE_DIR"
    exit 1
fi

# Clean previous custom tests/logs and symlink $GE_DIR/src files
rm -rf "$OMPVV_DIR/tests/custom" "$OMPVV_DIR/logs"
mkdir -p "$OMPVV_DIR/tests/custom"

ln -sf "$GE_DIR/src/omp_hello.c" \
    "$OMPVV_DIR/tests/custom/helloOmp_intel.c"
ln -sf "$GE_DIR/src/omp_hello.f" \
    "$OMPVV_DIR/tests/custom/fortran_helloOpenMP_intel.F"

# Compile and run via OpenMP_VV (wrap lines at 80 chars for readability)
cd "$OMPVV_DIR"
make clean | fold -s -w 80
make CC=icx CXX=icpx FC=ifx \
    CFLAGS="-O2 -qopenmp" CXXFLAGS="-O2 -qopenmp" FFLAGS="-O2 -qopenmp" \
    OMP_VERSION=custom VERBOSE=1 LOG=1 all | fold -s -w 80

# Append human-readable verification summary (wrapped at 80 chars)
{
    printf "\n==========================================================\n"
    printf "         OPENMP VERIFICATION SUMMARY (INTEL)              \n"
    printf "==========================================================\n"
    printf "%-15s : %s\n" "Compiler" "$(icx --version | head -n 1)"
    printf "%-15s : %s\n" "Source Dir" "$GE_DIR/src"
    printf "%-15s : %s\n" "Threads Set" "$OMP_NUM_THREADS"
    printf -- "----------------------------------------------------------\n"
    printf "Test Results:\n"
    grep -E "PASS|FAIL|SKIPPED" logs/*.log 2>/dev/null \
        || printf "No log files found.\n"
    printf -- "----------------------------------------------------------\n"
    printf "Program Runtime Output (Proof of Parallel Execution):\n"
    for logfile in logs/*.log; do
        [ -f "$logfile" ] || continue
        printf ">>> File: %s\n" "$(basename "$logfile")"
        cat "$logfile"
        printf "\n"
    done
    printf "==========================================================\n"
} | fold -s -w 80 >> "$REPORT_FILE"

printf 'openmp_vv_intel job finished at %s\n' "$(date)"
