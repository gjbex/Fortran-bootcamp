# Checking SIMD and threading

Does the compiler use several cores for the heat equation stencil? Can
each core update several grid points with one instruction? These are
separate questions. A single thread can use **SIMD** (single instruction,
multiple data), and several threads can each execute scalar instructions.

Start with the [Exercise 12 solution](../source-code/exercise-12/solution/heat_equation.f90).
Each iteration of `do concurrent` reads the old field and writes one
element of the new field. That permits both optimisations. The compiler
can also choose a serial, scalar loop.

| Question | Evidence to look for |
|---|---|
| Did the compiler generate SIMD code? | A vectorisation report for the stencil and packed arithmetic in its assembly |
| Did it generate a threaded version? | A parallelisation report for the stencil and a call to a threading runtime |
| Did this run use several threads? | A runtime team report, then samples of workers executing the stencil |
| Did it help? | Repeated timings of the same workload with matching numerical results |

## Find the loop first

Run the examples from the repository root in the same Bash session on
Linux or WSL. We tested GNU Fortran 16.2 and Intel Fortran 2026.3 on
x86-64. The Intel example uses the optional Pixi `intel` environment.
Report wording, line numbers and optimisation decisions vary with the build.

```sh
mkdir -p build/inspect
src=source-code/exercise-12/solution/heat_equation.f90
nl -ba "$src" | sed -n '28,48p'
```

In `advance`, lines 37–40 set the boundaries. Line 43 starts the
concurrent loop and lines 44–46 compute the interior temperature.
Keep that range handy. A message about line 21 concerns initialisation,
which runs only once.

The commands below compile just the numerical module. The `-S` option
stops after writing assembly. The module files, reports and assembly go
under `build/inspect`. To investigate a particular executable, match its
compiler, optimisation level, CPU target and threading flags. Link-time
optimisation can change the final code further.

## GNU Fortran

First check what ordinary release optimisation achieves.

```sh
pixi run gfortran -O3 -Jbuild/inspect \
    -fopt-info-vec-optimized-missed=build/inspect/base.log \
    -S "$src" -o build/inspect/base.s
grep ':46:' build/inspect/base.log
```

On our build the same source location appeared in both messages.

```text
missed: not vectorized: complicated access pattern.
optimized: loop vectorized using 16 byte vectors and unroll factor 2
```

How can both be true? The compiler can try different loops in a nest
or generate several versions for different array strides. One successful
transformation establishes that a vector path exists. A runtime check
may select a different path for some inputs.

Each double-precision value here occupies eight bytes, so a 16-byte
vector holds two temperatures. Unrolling repeats the loop body to do
more work per iteration. The unroll factor gives neither the vector
width nor the number of threads.

Now enable automatic parallelisation and request a broader loop report.
The option without a thread count in this example requires GCC 16 or newer.

```sh
pixi run gfortran -O3 -Jbuild/inspect -ftree-parallelize-loops \
    -fopt-info-loop-optimized=build/inspect/gnu.log \
    -S "$src" -o build/inspect/gnu.s
grep -E 'parallelizing|vectorized' build/inspect/gnu.log
```

Look for **both** `parallelizing outer loop` and `loop vectorized` at
line 46. We also saw parallel loops at lines 37–40. Finding only those
four would establish threading of the boundary assignments alone.
GNU can apply this optimisation to ordinary loops too. On this source
`-fopenmp` alone did not parallelise the stencil with our GNU compiler.

See GCC's [optimisation reports](https://gcc.gnu.org/onlinedocs/gcc/Developer-Options.html#index-fopt-info)
and [automatic loop parallelisation](https://gcc.gnu.org/onlinedocs/gcc-16.1.0/gcc/Optimize-Options.html#index-ftree-parallelize-loops).

## Intel Fortran

With the tested `ifx`, enable OpenMP processing for CPU threading of
`do concurrent`. Request a detailed report so that it includes reasons
for missed optimisations.

```sh
pixi run -e intel ifx -O3 -fiopenmp -module build/inspect \
    -qopt-report=3 -qopt-report-file=build/inspect/intel.log \
    -S "$src" -o build/inspect/intel.s
grep -Ei 'LOOP BEGIN|parallel do|vectorized' build/inspect/intel.log
```

Read each remark with its enclosing `LOOP BEGIN` in the full report.
The pair `(43, 9)` means line 43, column 9. On our build we found
the following results.

| Location | Report | Interpretation |
|---|---|---|
| Line 21 | `LOOP WAS VECTORIZED` | SIMD for initialisation |
| Line 43 | `loop construct was transformed into parallel do` | Threaded stencil generated |
| Within that parallel loop | `vectorization possible but seems inefficient` | The compiler estimated that SIMD would cost too much and skipped it |

Searching the whole file for a successful vectorisation message would
have given the wrong answer for the stencil. The cost estimate is a
prediction. You can test it by changing the loop structure and timing
the result. See Intel's [optimisation report options](https://www.intel.com/content/www/us/en/docs/fortran-compiler/developer-guide-reference/2026-2/optimization-report-options.html).

## Check the assembly

This optional check helps when several messages refer to the same line.
Find the procedure and any compiler-generated worker routines in the
assembly, then inspect the arithmetic around the matching lines.

```sh
grep -nEi 'advance|GOMP_parallel|__kmpc_fork_call|addpd|mulpd|addsd|mulsd' build/inspect/gnu.s
```

Repeat with `base.s` and, if available, `intel.s`. On x86-64, `addpd`
and `mulpd` operate on packed doubles, while `addsd` and `mulsd` operate
on one double. You may see a leading `v` or fused instructions such as
`vfmadd231pd`. A register name such as `xmm0` alone cannot distinguish
scalar from packed operations. Scalar instructions can also handle the
last few points of a vectorised row.

Our GNU build called `GOMP_parallel` and our Intel build called
`__kmpc_fork_call`. Both indicate paths that request a team. Check the
surrounding procedure and the source report to identify the work.

## Check a running program

For the [automatic benchmark](do-concurrent-openmp.md), both GNU
executables use the [subroutine version](../source-code/exercise-12/concurrent_subroutine.f90)
of the same loop. To inspect that version, repeat the GNU report
commands above with `src=source-code/exercise-12/concurrent_subroutine.f90`.
Compare the two builds with identical inputs.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_concurrent_serial ex12_auto
for exe in ex12_concurrent_serial ex12_auto; do
    echo "$exe"
    OMP_NUM_THREADS=4 OMP_DYNAMIC=FALSE OMP_DISPLAY_AFFINITY=TRUE \
        build/release/bin/"$exe" --nx 1025 --ny 1025 --dt 1e-7 --steps 60
done
```

We saw four thread records for `ex12_auto`. An affinity range such as
`0-15` lists the logical CPUs a thread may run on. Four identical ranges
do not establish that four distinct cores were busy. A silent run alone
is also inconclusive if the runtime lacks affinity reporting.

For stronger evidence, increase the step count and sample the program
with a profiler. Look for multiple threads spending time in the worker
routine for `advance`. Threads waiting at a barrier can consume CPU time
too. If several versions of a loop exist, inspect the sampled instructions
to see which version did the work.

For timing, turn off diagnostic output. Follow the
[repeated benchmark and numerical checks](do-concurrent-openmp.md#repeat-the-experiment).
Compare one and several threads of the same executable, then compare
against the ordinary release build. A vectorised, threaded stencil can
still be limited by [memory bandwidth](exercise-28.md).

## Compare Exercises 26 and 27

Does adding `!$omp simd` change the generated code? Keep OpenMP enabled
in both builds and inspect the inner loop of `advance_checked`, which
updates the field and reduces the maximum change.

```sh
for n in 26 27; do
    file=source-code/exercise-$n/solution/heat_equation.f90
    pixi run gfortran -O3 -fopenmp -Jbuild/inspect \
        -fopt-info-vec-optimized-missed=build/inspect/ex$n.log \
        -S "$file" -o build/inspect/ex$n.s
    nl -ba "$file" | sed -n '/subroutine advance_checked/,$p'
    grep 'loop vectorized' build/inspect/ex$n.log
done
```

GNU Fortran reported vectorisation in **both** checked loops on our
system. Check the full reports for missed attempts and compare the
assembly before attributing any speed difference to SIMD. Run the
[Exercise 27 benchmark](exercise-27.md) with the stopping check enabled
so the solver actually calls the procedure you inspected.
