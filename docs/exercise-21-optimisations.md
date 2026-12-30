# Exercise 21 — Can compiler optimisation remove the extra copy?

**Interprocedural optimisation left the copy in the Intel function build.**
On the largest plate the Intel function took 73.23 ms with ordinary Release
flags and 72.41 ms with interprocedural optimisation alone. Switching to
the subroutine with ordinary Release flags brought the median to 32.16 ms.

Targeting the host CPU had its biggest effect on the smallest grid. It
made the Intel subroutine 2.35 times as fast there, yet the same option
increased its median time on both larger grids.

> **These results apply only to this machine, compiler versions and workload.**
> The measurements have substantial spread, especially on the largest grid.
> Treat small differences as inconclusive. Repeat on the intended hardware
> before changing production flags or choosing an interface.

## What changed?

The [first compiler comparison](exercise-21-compilers.md) found an extra
copy in the Intel caller of the array-valued function. Could the compiler
avoid it if it could optimise the caller and procedure together? To separate
that question from instruction selection, we tested four configurations
for each compiler and each [Exercise 21](exercise-21.md) interface.

| Mode | GNU Fortran 16.2.0 | Intel Fortran 2026.3.0 | Purpose |
|---|---|---|---|
| Plain | `-O3` | `-O3` | Fresh Release baseline |
| Host | `-O3 -march=native` | `-O3 -xHost` | Use instructions available on the build CPU |
| IPO | `-O3 -flto` | `-O3 -ipo` | Optimise across the separately compiled driver and stencil |
| Both | `-O3 -march=native -flto` | `-O3 -xHost -ipo` | Combine both changes |

IPO means interprocedural optimisation. GNU's link-time optimisation (LTO)
makes code from separate compilation units available to the optimiser at
link time. Both compilers received the extra flags at compilation and
linking. The shared argument and snapshot libraries kept their usual
Release settings. We added no fast-math options. The compilers retain
their own defaults.

## Measured times

Times are medians in **milliseconds for the complete time loop** over
32 measured runs per cell. Lower is faster. Compare across a row to
isolate the flags, or compare the two interfaces in the same column.
Use the fresh Plain measurements here when calculating speedups.

| Grid | Compiler | Interface | Plain | Host | IPO | Both |
|---|---|---|---:|---:|---:|---:|
| 33 × 25 | gfortran | Function | 13.611 | 8.315 | 14.875 | 7.552 |
| 33 × 25 | gfortran | Subroutine | 13.847 | 8.024 | 13.671 | 7.937 |
| 33 × 25 | ifx | Function | 20.646 | 10.824 | 21.105 | 11.238 |
| 33 × 25 | ifx | Subroutine | 16.245 | 6.905 | 17.898 | 6.915 |
| 1025 × 1025 | gfortran | Function | 17.971 | 14.707 | 18.464 | 15.467 |
| 1025 × 1025 | gfortran | Subroutine | 19.299 | 15.646 | 20.907 | 15.442 |
| 1025 × 1025 | ifx | Function | 45.823 | 40.468 | 50.243 | 41.475 |
| 1025 × 1025 | ifx | Subroutine | 20.385 | 22.724 | 20.442 | 22.698 |
| 2049 × 1537 | gfortran | Function | 34.704 | 31.231 | 34.123 | 33.907 |
| 2049 × 1537 | gfortran | Subroutine | 32.742 | 31.992 | 31.980 | 29.873 |
| 2049 × 1537 | ifx | Function | 73.227 | 67.701 | 72.406 | 71.100 |
| 2049 × 1537 | ifx | Subroutine | 32.157 | 36.606 | 34.306 | 38.133 |

### Which effects repeated?

* **Host targeting.** On the smallest grid, Host beat Plain in both
  cycles for all four compiler/interface combinations. The combined
  medians give speedups from 1.64× to 2.35×. On both larger grids the
  Intel subroutine was slower with Host in each cycle.
* **IPO alone.** No consistent speedup emerged. On the largest grid,
  the Intel function's IPO and Plain ranges overlapped substantially
  (65.32–149.84 ms and 63.80–158.10 ms respectively).
* **Changing the interface.** On both larger grids the Intel subroutine
  had a lower median than the Intel function in every mode in both cycles.
  On the largest grid with Both, the Intel function took 1.86 times the
  subroutine time. For GNU the corresponding ratio was 1.14.

The [raw timings](exercise-21-optimisations.csv) contain all 1,536 measured
intervals in seconds, including cycle, round and position. For a useful
check on variability, compare the two cycle medians for the largest
Intel function with Both. They were 66.14 and 79.56 ms.

## Did IPO change the generated code?

In both compilers' IPO builds the separate call to `advance` disappeared
from the timed loop, consistent with inlining. The Intel function builds
still contained a call to `_intel_fast_memcpy` or `__intel_avx_rep_memcpy`
between the clock readings in **all four modes**. The Intel subroutine
builds contained neither call there. This supports the extra-copy
explanation. The disassembly alone cannot establish how often a particular
path ran or how much time it consumed.

Inspect the same call sites on Linux with GNU binutils after building.

```sh
for dir in build/release build/ifx-release; do
    for target in ex21_baseline ex21_solution; do
        for suffix in '' _host _ipo _both; do
            exe="$dir/bin/$target$suffix"
            echo "$exe"
            objdump -d --no-show-raw-insn --disassemble=MAIN__ "$exe" |
                grep -Ei 'call.*(system_clock|advance|memcpy)'
        done
    done
done
```

## Reproduce the benchmark

Run on Linux x86-64 from the repository root. The optional
[build target](../source-code/exercise-21/CMakeLists.txt) leaves normal
builds unchanged. Host-targeted executables can require instructions that
another machine lacks. Build on the processor you intend to use.

```sh
pixi install --locked
pixi install --locked -e intel
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_optimisations -j4
pixi run -e intel cmake -S . -B build/ifx-release -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_Fortran_COMPILER=ifx \
    -DCMAKE_DISABLE_FIND_PACKAGE_MPI=ON -DBUILD_TESTING=OFF
pixi run -e intel cmake --build build/ifx-release --target ex21_optimisations -j4
pixi run taskset -c 2 python source-code/exercise-21/optimisations.py
```

The measured system was an Intel Core i7-11800H under WSL2. All runs used
one serial process at a time pinned to logical CPU 2. Select an available
CPU or omit `taskset -c 2`. The [script](../source-code/exercise-21/optimisations.py)
raises the soft stack limit to at least 128 MiB for all builds, checks
the compiler names and writes `build/ex21-optimisations.csv` by default.
Use `--csv PATH` for a different file or `--cycles 1` for a shorter run.

All 16 builds passed the full-field comparison with Python after seven
steps on a 17 × 41 grid. The timed runs also agreed on the final maximum
within tolerance. The timer includes the serial five-point stencil,
boundary writes and buffer swaps. It excludes setup and file output.

| Grid | Steps | Time step |
|---|---:|---:|
| 33 × 25 | 30,000 | 1e-6 |
| 1025 × 1025 | 20 | 1e-7 |
| 2049 × 1537 | 8 | 5e-8 |

For each grid, one warm-up per executable preceded two cycles of 16
rounds. Each round ran all 16 executables. Within each cycle, every build
occupied every position once and followed every other build once within
a round. This balances order effects without trying all possible orders.
