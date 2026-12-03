Verifying OpenMP Functionality on Kaya with OpenMP_VV (GCC & Intel)
===================================================================

This directory contains SLURM scripts to verify that OpenMP multi-threading works on UWA's Kaya cluster using the uwa-hpc/OpenMP_VV test suite and Kaya's OpenMP examples:
  - GNU (gcc / gfortran): helloOmp_gnuC and fortran_helloOpenMP_gnu
  - Intel (icx / ifx): helloOmp_intelC and fortran_helloOpenMP_intel

Prerequisites
-------------
  - A local copy of kaya_examples (getexamples) on Kaya.

Steps
-----

1. Clone OpenMP_VV
   Clone the UWA HPC OpenMP_VV repository into your home directory ($HOME):

     cd "$HOME"
     [ -d "OpenMP_VV" ] || git clone https://github.com/uwa-hpc/OpenMP_VV.git

2. Submit the SLURM Verification Job
   Navigate to this openmp_vv_test directory and submit either the GCC or Intel SLURM script to the work partition:

   Option 1: Test with GCC (gcc / gfortran)
     sbatch run_kaya_ompvv_gcc.slurm

   Option 2: Test with Intel oneAPI (icx / ifx)
     sbatch run_kaya_ompvv_intel.slurm

3. Monitor Job Progress
   Check the SLURM queue until your job (OMPVV_kaya_GCC or OMPVV_kaya_Intel) finishes and disappears from the list:

     squeue -u $USER

4. Inspect the Verification Report
   Open the generated output file in this directory once the job completes:

   For GCC:
     cat ompvv_kaya_gcc_*.out

   For Intel:
     cat ompvv_kaya_intel_*.out

Expected Output
---------------
At the bottom of the .out file, the OPENMP VERIFICATION SUMMARY block confirms:
  - PASS status for both the C (helloOmp_*.c) and Fortran (fortran_helloOpenMP_*.F) tests.
  - 4 parallel threads (Thread 0 through 3) executing and printing output in the program runtime logs.

Troubleshooting
---------------
  - If "module load gcc/14.3.0" fails: run "module avail gcc" on kaya01 and update the GCC version in run_kaya_ompvv_gcc.slurm.
  - If "module load compiler" fails for Intel: check "module use /uwahpc/rocky9/modulefiles/intel/2023.0" and "module avail" on kaya01.
