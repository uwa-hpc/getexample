#!/bin/bash -l
#SBATCH --job-name=OMPVV_kaya_Intel
#SBATCH --partition=work
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --time=00:15:00
#SBATCH --output=ompvv_kaya_intel_%j.out

# 1. Load Intel oneAPI compiler suite and set thread count
module use /uwahpc/rocky9/modulefiles/intel/2023.0
module load compiler
export OMP_NUM_THREADS=4

# 2. Define repository paths (GE_DIR resolves to the root of getexamples)
GE_DIR="$(cd "$SLURM_SUBMIT_DIR/../.." && pwd)"
OMPVV_DIR="$HOME/OpenMP_VV"
REPORT_FILE="$SLURM_SUBMIT_DIR/ompvv_kaya_intel_${SLURM_JOB_ID}.out"

# 3. Verify OpenMP_VV and $GE_DIR/src exist
if [ ! -d "$OMPVV_DIR" ]; then
    printf "ERROR: %s not found.\n" "$OMPVV_DIR"
    printf "Please clone it first\n"
    exit 1
fi

if [ ! -d "$GE_DIR/src" ]; then
    printf "ERROR: %s/src not found.\n" "$GE_DIR"
    exit 1
fi

# 4. Clean previous custom tests and logs, then use symbolic link $GE_DIR/src files
rm -rf "$OMPVV_DIR/tests/custom" "$OMPVV_DIR/logs"
mkdir -p "$OMPVV_DIR/tests/custom"

ln -sf "$GE_DIR/src/omp_hello.c" "$OMPVV_DIR/tests/custom/helloOmp_intel.c"
# Rename lowercase .f to uppercase .F so OpenMP_VV detects fixed-form Fortran
ln -sf "$GE_DIR/src/omp_hello.f" "$OMPVV_DIR/tests/custom/fortran_helloOpenMP_intel.F"

# 5. Compile and run via OpenMP_VV using Intel oneAPI compilers
cd "$OMPVV_DIR"
make clean
make CC=icx CXX=icpx FC=ifx CFLAGS="-O2 -qopenmp" CXXFLAGS="-O2 -qopenmp" FFLAGS="-O2 -qopenmp" OMP_VERSION=custom VERBOSE=1 LOG=1 all

# 6. Append verification summary using printf
{
    printf "\n==========================================================\n"
    printf "         OPENMP VERIFICATION SUMMARY (INTEL)              \n"
    printf "==========================================================\n"
    printf "%-15s : %s\n" "Compiler" "$(icx --version | head -n 1)"
    printf "%-15s : %s\n" "Source Dir" "$GE_DIR/src"
    printf "%-15s : %s\n" "Threads Set" "$OMP_NUM_THREADS"
    printf -- "----------------------------------------------------------\n"
    printf "Test Results:\n"
    grep -E "PASS|FAIL|SKIPPED" logs/*.log 2>/dev/null || printf "No log files found.\n"
    printf -- "----------------------------------------------------------\n"
    printf "Program Runtime Output:\n"
    for logfile in logs/*.log; do
        [ -f "$logfile" ] || continue
        printf ">>> File: %s\n" "$(basename "$logfile")"
        cat "$logfile"
        printf "\n"
    done
    printf "==========================================================\n"
} >> "$REPORT_FILE"
