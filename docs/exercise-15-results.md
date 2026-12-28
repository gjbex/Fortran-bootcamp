# Exercise 15 — Single and double precision in the heat solver

On the tested system, **single precision was 1.70 to 2.51 times as fast**
as double precision for the same number of updates. It also reported
**false convergence after one update** in the small time-step experiment.
The timing advantage is specific to this machine, compiler and workload.
Other systems may give different results.

## Time spent in the time loop

Each entry gives the median in milliseconds followed by the observed
minimum and maximum over 24 rounds. Both builds ran the same explicit
loops with the first array index varying fastest. We omitted
`--tolerance` so both performed the same work. The timer includes
the stencil, boundary assignments and allocation swaps. It excludes
initialisation, the final maximum, output conversion and file I/O.

| Grid | Steps | Time step | Double precision (ms) | Single precision (ms) | Speedup |
|---|---:|---:|---:|---:|---:|
| 129 × 97 | 1,000 | 1e-5 | 7.236 (6.857–8.057) | 4.247 (4.080–4.655) | 1.70× |
| 1025 × 1025 | 20 | 1e-7 | 21.215 (15.689–29.986) | 8.437 (6.984–13.805) | 2.51× |
| 2049 × 1537 | 8 | 5e-8 | 38.417 (33.777–51.597) | 19.477 (15.708–26.849) | 1.97× |

Speedup is the double-precision median divided by the single-precision
median. The [benchmark script](../source-code/exercise-15/benchmark.py)
prints the reciprocal, the fraction of the double-precision time used
by single precision.

## Throughput and consistency

Throughput counts millions of interior point updates per second using
the median elapsed time. The last column counts rounds in which single
precision took less time than double precision.

| Grid | Double precision | Single precision | Single precision wins |
|---|---:|---:|---:|
| 129 × 97 | 1,667 | 2,841 | 24/24 |
| 1025 × 1025 | 987 | 2,481 | 24/24 |
| 2049 × 1537 | 654 | 1,291 | 24/24 |

On every grid the slowest single-precision run was faster than the
fastest double-precision run. The largest speedup occurred on the
middle grid, where the two temperature buffers together occupy about
8 MiB in single precision and 16 MiB in double precision. Halving the
storage can change how much data fits in cache. It also allows twice
as many values in a vector register of a given width. These timings
alone cannot tell us how much each effect contributed.

## When does the stopping test succeed?

On a 3 × 3 grid only the centre changes. It starts at one and all four
neighbours stay at zero. Each run stops when the maximum absolute rate
is at most the requested tolerance or after ten updates. The final
maximum temperature is the centre value in every run.

| Time step | Tolerance | Precision | Steps | Stop reason | Final rate | Final maximum |
|---:|---:|---|---:|---|---:|---:|
| 0.03125 | 4 | Both | 3 | Tolerance | 4 | 0.125 |
| 0.03125 | 1 | Both | 5 | Tolerance | 1 | 0.03125 |
| 0.03125 | 0.01 | Both | 10 | Step limit | 0.03125 | 0.0009765625 |
| 1e-9 | 4, 1 or 0.01 | Double | 10 | Step limit | 15.99999777 | 0.99999984 |
| 1e-9 | 4, 1 or 0.01 | Single | 1 | Tolerance | 0 | 1 |

Let $u$ be the current centre temperature and $\Delta t$ the time step.
In exact arithmetic the next centre temperature is $u(1-16\Delta t)$.
With $\Delta t = 0.03125$ the temperature halves on each update.
Both precisions represent these powers of two exactly.

With $\Delta t = 10^{-9}$ the first decrease is only $1.6\times10^{-8}$.
The gap from one to the next **smaller** single-precision value on this
system is about $5.96\times10^{-8}$. The decrease is less than half
that gap, so the new centre temperature rounds back to one. The solver
subtracts two identical stored values and measures a rate of zero.

Tightening the tolerance cannot recover a change already lost to
rounding. The double-precision run still measures a rate near 16.
The two runs end at different simulated times, which is why the
performance experiment above uses fixed step counts.

## Repeat the experiments

We used GNU Fortran 16.2 with the release preset (`-O3`) under WSL2
on an Intel Core i7-11800H with eight cores and 16 logical CPUs.
The serial timing runs were pinned to logical CPU 2. After one warm-up
per executable and grid, the benchmark alternated the running order
over 24 rounds, with each precision going first 12 times.

Both builds passed a full-field comparison with Python on a 17 × 41
grid before timing. The final maxima agreed within an absolute
tolerance of `1e-5` in every timed round. The maximum alone cannot
establish agreement across the field.

Run from the repository root. Choose an available logical CPU or omit
`taskset -c 2` if pinning is unavailable.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex15_solution ex15_solution_single
taskset -c 2 pixi run python source-code/exercise-15/benchmark.py --solution --repeats 24
```

Use the same release executables for the stopping tests.

```sh
for dt in 0.03125 1e-9; do
    for tol in 4 1 0.01; do
        for solver in ex15_solution ex15_solution_single; do
            echo "$solver dt=$dt tolerance=$tol"
            ./build/release/bin/$solver --nx 3 --ny 3 --dt "$dt" --steps 10 --tolerance "$tol"
        done
    done
done
```

See [Exercise 15](exercise-15.md) for the working precision modules and
the full-field accuracy comparison.
