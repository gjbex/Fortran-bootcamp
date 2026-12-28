# Exercise 18 — Text and binary checkpoint results

On the tested system, **binary stream I/O had lower median write and
read times on every grid**. Both formats recovered every stored
temperature exactly in both precisions. The timing ratios depend on
the implementation, processor, file system, caching and system load.

## Time per checkpoint operation

Each entry gives the median in milliseconds followed by the observed
minimum and maximum. Speedup is the text median divided by the binary
median for the same operation. Bits refer to one temperature value.

| Grid | Bits | Operation | Text (ms) | Binary (ms) | Speedup |
|---|---:|---|---:|---:|---:|
| 129 × 97 | 64 | write | 5.971 (5.660–6.612) | 0.353 (0.215–1.070) | 16.9× |
| 129 × 97 | 64 | read | 6.312 (6.168–6.430) | 0.112 (0.086–0.127) | 56.4× |
| 513 × 385 | 64 | write | 91.883 (88.453–102.172) | 1.442 (0.973–1.931) | 63.7× |
| 513 × 385 | 64 | read | 97.178 (94.840–130.513) | 0.777 (0.692–0.961) | 125.1× |
| 1025 × 769 | 64 | write | 394.974 (358.011–431.119) | 4.050 (3.144–10.177) | 97.5× |
| 1025 × 769 | 64 | read | 403.074 (376.733–493.443) | 4.262 (3.257–5.239) | 94.6× |
| 129 × 97 | 32 | write | 5.796 (5.674–6.033) | 0.097 (0.091–0.150) | 59.8× |
| 129 × 97 | 32 | read | 6.391 (6.166–10.462) | 0.049 (0.035–0.054) | 130.4× |
| 513 × 385 | 32 | write | 108.829 (96.849–239.021) | 0.855 (0.565–4.980) | 127.3× |
| 513 × 385 | 32 | read | 95.648 (94.102–118.516) | 0.407 (0.333–0.542) | 235.0× |
| 1025 × 769 | 32 | write | 421.436 (355.126–1080.383) | 2.319 (1.828–437.549) | 181.7× |
| 1025 × 769 | 32 | read | 395.320 (382.744–434.416) | 2.336 (1.882–2.844) | 169.2× |

A single-precision binary write on the largest grid took 437.549 ms,
compared with a median of 2.319 ms. The longest text write took over
a second. These observations show why the median alone is a poor guide
to how long a job may pause for a checkpoint. The experiment did not
identify the cause of the delays.

## File sizes and throughput

Each throughput pair gives **write / read** in MiB/s. We divide the
actual file size in bytes by 1,048,576 and by the median time in seconds.
The sizes include the headers.

| Grid | Bits | Text bytes | Binary bytes | Text MiB/s | Binary MiB/s |
|---|---:|---:|---:|---:|---:|
| 129 × 97 | 64 | 325,375 | 100,140 | 52.0 / 49.2 | 270.5 / 851.7 |
| 513 × 385 | 64 | 5,135,168 | 1,580,076 | 53.3 / 50.4 | 1045.2 / 1938.3 |
| 1025 × 769 | 64 | 20,493,889 | 6,305,836 | 49.5 / 48.5 | 1484.8 / 1410.9 |
| 129 × 97 | 32 | 325,375 | 50,088 | 53.5 / 48.6 | 491.8 / 983.5 |
| 513 × 385 | 32 | 5,135,168 | 790,056 | 45.0 / 51.2 | 881.1 / 1851.9 |
| 1025 × 769 | 32 | 20,493,889 | 3,152,936 | 46.4 / 49.4 | 1296.7 / 1287.3 |

The text writer uses the same fixed-width decimal format for both
precisions. On this system it spends 26 bytes per point including
separators and line endings. Binary uses eight or four bytes per
point plus a 36-byte header. On the largest grid the text file was
about 3.25 times the size of the double-precision binary file and
6.5 times the size of the single-precision binary file.

The timing differences are much larger than the size ratios. The
text path formats and parses decimal values, checks each row and
counts numeric columns. The binary path transfers the entire array
in one Fortran statement. Both check that temperatures are finite.
The comparison includes all these implementation differences.

## What was measured?

The serial release builds used GNU Fortran 16.2 with `-O3` on an
Intel Core i7-11800H under WSL2. The benchmark ran on logical CPU 2
and used temporary files on the project's ext4 file system.

For each grid and precision the [timer](../source-code/exercise-18/benchmark.f90)
initialised the same plate and performed one update with a time step
of `1e-7`. The [driver](../source-code/exercise-18/benchmark.py) discarded
one warm-up per format, then alternated which format ran first over
six measured rounds. Each round timed one write and an immediate
read per format.

* Both intervals include open, validation, transfer and close. The read
  also includes allocating the restored grid.
* The timer excludes process startup, initialisation, the stencil and
  the final check of dimensions, time step, completed count and field.
  The maximum absolute reconstruction error was zero in every case.
* Immediate reads can use the operating system's page cache. Closing a
  file can leave data waiting to reach storage. The reported throughput
  describes these application calls, with no cache eviction or forced
  synchronisation to persistent storage.

## Repeat the experiment

From the repository root, run

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex18_solution_timer ex18_solution_single_timer
taskset -c 2 pixi run python source-code/exercise-18/benchmark.py --solution --repeats 6
```

Choose an available CPU or omit `taskset -c 2` if pinning is unavailable.
Run on the file system of interest and record the location. See
[Exercise 18](exercise-18.md) for the binary layout and restart check.
