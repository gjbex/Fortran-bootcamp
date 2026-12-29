# Exercise 31 — How many grid points are above the threshold?

**20 minutes of teaching and 20 minutes of practice.** Observe a data
race, implement three correct counters and measure how their costs
change with the number of matching points.

## Predict the count

Use the [snapshot from Exercise 13](../source-code/exercise-13/example.txt).
Count every grid point, including the edges, whose temperature is
**strictly greater** than the threshold. How many points qualify at
0.5? At 1.0? At −1?

The program reads one file and computes a serial reference before
timing any parallel scans.

```fortran
expected = count(field > threshold, kind=int64)
```

The answers are 2, 0 and 20. The value 0.5 itself does not qualify at
the default threshold. Every method reads exactly the same stored values
and adds integers, so we require an **exact** match with the reference.

## Where is the race?

In [Exercise 30](exercise-30.md), each thread wrote the owner of its
own row. Here the threads read different rows but update one shared
variable. Consider this statement in `count_unsafe`.

```fortran
if (field(i, j) > threshold) above = above + 1_int64
```

One possible interleaving loses an increment.

| Action | Thread 0 | Thread 1 | Shared count |
|---|---|---|---:|
| Read | Reads 41 | | 41 |
| Read | | Reads 41 | 41 |
| Write | Stores 42 | | 42 |
| Write | | Stores 42 | 42 |

Two matches should have raised the count to 43. The example illustrates
one failure mode. A program with a data race has no reliable result.
Neither `shared` nor the implicit barrier at the end of the loop protects
the read, addition and write. Waiting for everyone to finish cannot
recover lost increments.

## Build and check

From the repository root, build the starter and generate a field large
enough to give multiple threads plenty of matches.

```sh
pixi run configure
pixi run build ex31 ex31_solution
pixi run solve --nx 1025 --ny 1025 --dt 1e-7 --steps 10 -o build/ex31.txt
export OMP_DYNAMIC=false
OMP_NUM_THREADS=1 ./build/debug/bin/ex31 build/ex31.txt --method race
OMP_NUM_THREADS=4 ./build/debug/bin/ex31 build/ex31.txt --method race --repeats 5
```

Compare each `above` value with `reference`. The deliberately unsafe
method requires explicit selection and prints a warning. A correct
count on one or even every run does not establish that the code is
race-free. What happens if you add `--threshold 2`? Explain why that
input cannot expose competing increments on this field.

## Your task

Edit [skeleton/main.f90](../source-code/exercise-31/skeleton/main.f90).
Leave `count_unsafe` in place for comparison. Each unfinished procedure
has an `error stop` guard. Remove that guard as you complete the procedure.
Keep static row scheduling and the first index innermost. The thread
assigned row 1 is the only writer of `team`.

1. **Atomic update.** In `count_atomic`, place `!$omp atomic update`
   immediately before the increment inside the `if`. It protects the
   update of this one memory location. There is no closing directive
   needed for this statement.
2. **Critical region.** In `count_critical`, surround the increment with
   `!$omp critical (increment)` and `!$omp end critical (increment)`.
   Only one thread at a time can execute a region with this name.
   Such a region can protect several statements that must stay together.
   Keep the temperature comparison outside it. Why would enclosing the
   inner loop be expensive?
3. **Reduction.** In `count_reduction`, remove `above` from the
   `shared` list and add `reduction(+:above)` to `parallel do`.
   Each thread can increment a private counter. OpenMP combines the
   partial sums with the original value at the end. Why would simply
   adding `private(above)` be insufficient?

The driver resets the counter before each call. Test each completed
method separately, then run all three. The default method is
`reduction`. The `all` option excludes the race.

```sh
pixi run build ex31
export OMP_NUM_THREADS=4
./build/debug/bin/ex31 source-code/exercise-13/example.txt --method atomic
./build/debug/bin/ex31 build/ex31.txt --method all --threshold 0.5
pixi run python tests/check_counts.py ./build/debug/bin/ex31
pixi run test -R ex31
```

The Python check tests your counters, including equality, no matches,
all matches and repeated calls. CTest checks the [solution](../source-code/exercise-31/solution/main.f90)
with one, two and four threads.

## Benchmark

Predict which method will be most sensitive to the number of matches.
On Linux with `taskset`, choose one available logical CPU per physical
core, replacing the example IDs below.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex31 ex31_solution
pixi run python source-code/exercise-31/benchmark.py --cpus 0 2 4 6 8 10 12 14
```

The [benchmark](../source-code/exercise-31/benchmark.py) times your
`ex31`. Add `--solution` for the supplied version. It generates a
snapshot, checks every count against NumPy and measures the three
protected methods on the same field at thresholds 0.5 and 1.09.
`Time/reduction` divides each median by the reduction median at the
same threshold and thread count. A value of 5 means five times as long.

Which methods become slower as threads are added? Why might that
change with the threshold? Compare your observations with the
[measured results](exercise-31-results.md).

In [Exercise 32](exercise-32.md), replace the single counter with a
histogram and investigate why a race-free mean can vary between runs.
