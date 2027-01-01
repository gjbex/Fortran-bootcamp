# Where is the heater? Worked example and timings

These are exhaustive searches. See also the [early termination experiment](openmp-pruning-results.md).

Try the [OpenMP capstone](openmp-capstone.md) before reading the answer.

## Reconstructing the heater

The supplied 65 × 65 observations select **candidate 40**, centred at
(7/16, 9/16). For the serial debug run, the sum of squared errors was
about $4.77 \times 10^{-29}$. NumPy obtained zero using the same operations
as the observation generator. The algebraically equivalent Fortran stencil
rounds differently. The next best centre, (7/16, 8/16), scored 0.332.
The gap is much larger than the rounding discrepancy.

Here is a second experiment with independent Gaussian measurement errors
of standard deviation 0.02 and seed 35. The best centre stayed the same
and its score rose to 0.00939. The orange estimate overlaps the dashed
true rectangle. Sensor 1 illustrates how the sign of the residual changes
between readings. A single noise realisation cannot establish reliability.

![Estimated and actual heaters coincide. The cross marks the best of 63 fits and red and blue show signed sensor residuals.](openmp-capstone.png)

```sh
cap=source-code/openmp-capstone
pixi run cmake --preset release
pixi run cmake --build --preset release --target heater_search_solution
pixi run python "$cap/reference.py" generate build/noisy.txt --noise 0.02 --seed 35
OMP_NUM_THREADS=4 ./build/release/bin/heater_search_solution cases \
    build/noisy.txt build/noisy-results.txt
pixi run python "$cap/visualize.py" build/noisy.txt build/noisy-results.txt \
    --truth 7 9 -o build/noisy.png
```

Only the plot receives the true position as an annotation. The solver
receives the grid size and the readings.

## Where did the threads help?

**These measurements apply only to the system and runs below.** Compiler,
runtime, CPU placement, system load, cache sizes and virtualisation can
change both the speedups and the ranking. Repeat on your own machine.

* **33 × 33** — Static candidate scheduling with two threads had the
  lowest median, 1.423 ms (1.31× serial). All eight-thread configurations
  took longer than serial. Each candidate has just 16 steps of 31 short
  interior rows. Team and scheduling costs can easily outweigh the work saved.
* **65 × 65** — Eight threads running tasks took 6.577 ms (3.07× serial).
  Eight threads distributing rows took 17.350 ms, slower than four row
  threads. There are now 64 steps per candidate.
* **129 × 129** — Eight threads running tasks took 70.422 ms (3.84× serial),
  close to half the 140.357 ms for eight row threads. Static candidate
  scheduling took 73.906 ms (3.66× serial). Its range overlaps that of
  tasks. I would start with the simpler static candidate loop for this
  uniform workload and retest tasks if the work per candidate varies.

The largest search performs 256 sweeps per candidate. Sharing rows requires
synchronisation after every sweep. Running whole simulations independently
avoids those team barriers at the cost of more live arrays. Eight concurrent
129 × 129 simulations use about 2 MiB for their grid pairs. Four two-thread
teams halve that storage but bring back the sweep barriers. This split
beat row sharing alone at eight threads on the largest grid, yet both
ways of distributing whole candidates were faster. The measurements do
not isolate any one source of overhead.

## Timings

Each cell gives the **median (minimum–maximum) in milliseconds** for a
complete 63-candidate search. Teams are candidate threads × row threads.
Speedup divides the serial median by the method median on the same grid.
The [raw CSV](openmp-capstone-results.csv) contains all 270 measured times
in seconds.

| Method | Teams | 33 × 33 | 65 × 65 | 129 × 129 |
|---|---:|---:|---:|---:|
| serial | 1 × 1 | 1.866 (1.658–2.197) | 20.220 (17.988–22.704) | 270.129 (252.069–280.788) |
| rows | 1 × 1 | 2.170 (1.943–2.647) | 21.555 (18.723–26.875) | 272.538 (250.535–279.435) |
| cases | 1 × 1 | 1.811 (1.650–2.045) | 19.328 (18.591–22.688) | 273.419 (253.476–315.776) |
| tasks | 1 × 1 | 1.924 (1.772–2.443) | 19.875 (18.939–22.489) | 271.855 (244.134–317.969) |
| rows | 1 × 2 | 2.558 (2.146–2.932) | 16.787 (13.710–19.694) | 189.533 (176.755–263.928) |
| cases | 2 × 1 | 1.423 (1.179–1.887) | 10.672 (10.609–20.027) | 156.833 (148.856–163.741) |
| tasks | 2 × 1 | 1.607 (1.235–2.321) | 11.769 (10.315–17.412) | 164.249 (138.293–177.393) |
| rows | 1 × 4 | 3.672 (2.793–4.397) | 14.291 (13.275–16.470) | 140.625 (136.380–148.120) |
| cases | 4 × 1 | 1.970 (1.613–2.638) | 8.168 (6.820–10.978) | 105.494 (88.813–111.968) |
| tasks | 4 × 1 | 1.570 (1.206–1.753) | 7.546 (6.756–8.592) | 102.023 (88.645–143.668) |
| nested | 2 × 2 | 9.316 (6.395–13.609) | 16.577 (13.630–21.133) | 122.965 (109.260–136.830) |
| rows | 1 × 8 | 4.914 (4.401–6.370) | 17.350 (16.160–26.406) | 140.357 (136.238–150.273) |
| cases | 8 × 1 | 2.282 (1.904–3.498) | 9.046 (6.404–11.678) | 73.906 (69.875–77.568) |
| tasks | 8 × 1 | 2.195 (1.588–3.071) | 6.577 (5.878–7.762) | 70.422 (67.654–75.886) |
| nested | 4 × 2 | 6.412 (3.924–10.170) | 10.997 (8.612–16.023) | 85.398 (79.697–93.331) |

## Reproducing the benchmark

The run used Linux under WSL2 on an Intel Core i7-11800H, GNU Fortran
16.2.0 from Pixi, release optimisation (`-O3`) and `-fopenmp`. The guest
reported eight cores with two logical CPUs each. After the release build
above, the command was

```sh
pixi run python "$cap/benchmark.py" --solution --cpus 0 2 4 6 8 10 12 14 \
    --csv build/heater-benchmark.csv
```

Choose CPU IDs for your machine. The script restricts each process to
the first CPUs in the list up to its thread budget. It uses
`OMP_PLACES=threads`, `OMP_DYNAMIC=FALSE`, a matching `OMP_THREAD_LIMIT`
and `OMP_PROC_BIND=close` for one active level. Nested runs use two active
levels, `spread,close` binding and two threads per inner team. The driver
checks that team sizes agree across candidates and the benchmark checks
them against the requested sizes. Guest affinity cannot guarantee host
placement.

For each grid, regenerate noiseless observations at the same physical
times and location. Run a discarded round followed by six measured rounds
with the configurations shuffled each round (seed 34). Each invocation
starts a fresh process. The `omp_get_wtime` interval covers allocation,
initialisation, team creation, all sweeps and heater updates, sampling,
scoring and the final minimum search. It excludes process startup, file
I/O and validation. No candidate stops early.

For every run, compare the complete result with an independent NumPy
search using relative tolerance $10^{-10}$ and absolute tolerance
$10^{-12}$. All five methods recovered the same unique minimum on each
grid. Only one reference score per grid fell below $10^{-12}$.
