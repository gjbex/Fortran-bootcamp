# OpenMP capstone — Where is the heater?

Six sensors record the temperature of a plate at four instants. Can you locate
a rectangular heater from those 24 numbers? Once you have a working search,
decide where to spend eight threads. Should they cooperate on each simulation,
run different simulations, or do some of each?

Allow **2–3 hours of independent study after Exercise 34**. This optional project
is outside the five-day programme. It needs neither MPI nor the spatial
blocking capstone. All source paths below are relative to
`source-code/openmp-capstone`. Run shell commands from the repository root.

## From measurements to a location

Use the [heat equation](heat-equation.md) on the unit square with unit
diffusivity. The temperature $\phi$ depends on horizontal position $x$,
vertical position $y$ and time $t$. All four outer edges stay at zero.
Away from the heater the initial condition from Exercise 21 is

$$
\phi(x,y,0)=\sin(\pi y)\left[\sin(\pi x)+\tfrac14\sin(2\pi x)\right].
$$

Move the fixed-temperature region from Exercise 20. A candidate centre
$c=(a/16,b/16)$ has integer coordinates $a=4,\ldots,12$ and $b=5,\ldots,11$.
At initialisation and after every step set $\phi=1.5$ wherever
$|x-a/16|\le 2/16$ **and** $|y-b/16|\le 4/16$. Include the rectangle edges.
Enumerate the 63 centres with $a$ changing fastest.

Use $N=32q+1$ points per axis including the edges, with integer $q$ from 1
to 16. The grid spacing is $h=1/(N-1)$ and the time step is
$\Delta t=0.2h^2$. The new interior value before clamping is the average
of the old value and its four nearest neighbours. The supplied Fortran
kernel writes this as two second differences added to the old value.

The sensor positions, in order, are $(4,6)$, $(4,12)$, $(9,14)$, $(11,11)$,
$(11,5)$ and $(7,3)$, each divided by 16. An integer coordinate $u$ in
sixteenths maps to Fortran index $1+u(N-1)/16$. Sample every
$((N-1)/16)^2$ steps. The first reading comes after one such interval.
This keeps the four observation times $t_m=m/1280$, for $m=1,\ldots,4$,
fixed when refining the grid.

For sensor $s$ at observation $m$, let $d_{sm}$ be the measurement and
$p_{sm}(c)$ the prediction for centre $c$. Minimise the sum of squared errors

$$
J(c)=\sum_{m=1}^{4}\sum_{s=1}^{6}\left(p_{sm}(c)-d_{sm}\right)^2.
$$

This is a discrete inverse problem. A minimum identifies the best fit among
the tested centres. Several centres could fit equally well. The driver
chooses the first minimum in enumeration order. Compare its score with the
runner-up before deciding how convincing the answer is.

## 1. Solve the mystery in serial

```sh
pixi run configure
pixi run build heater_search heater_search_solution
cap=source-code/openmp-capstone
exe=./build/debug/bin/heater_search
"$exe" serial "$cap/observations.txt" build/search.txt
pixi run python "$cap/reference.py" solve "$cap/observations.txt" build/reference.txt
pixi run python "$cap/visualize.py" "$cap/observations.txt" build/search.txt -o build/search.png
```

Omit `-o build/search.png` for an interactive window. Locate the sensors that
constrain the estimate. The middle panel shows the score at every centre.
In the last panel red means the prediction is too warm and blue too cold.
Check the colour bar before interpreting round-off as a physical discrepancy.

`observations.txt` starts with the grid size followed by four rows of six
temperatures. The true centre is withheld. The result starts with a grid
comment, then one data row per centre containing physical $x$, $y$, score
and 24 predictions in observation order, six sensors per observation.
The same visualiser accepts the NumPy reference output.

## 2. Choose who owns the work

Edit **`skeleton/search.f90`**. All methods initially execute serially.
`main.f90` handles I/O, timing and the final `minloc`. `model.f90` provides
the heater geometry, setup, row kernel and sensor sampling. Keep the serial
path as a control. Use `default(none)` and explain each sharing choice.

1. **`cases`**. Use static loop worksharing over centres. Each invocation of
   `evaluate` owns two allocatable grids and writes one distinct `results(k)`,
   where `k` is the candidate index. Share the observations. Why is there no
   critical section around an update to a global best?
2. **`rows`**. Inside `evaluate`, give one candidate a persistent parallel
   region. Record the team size once. Keep the measurement and step counters
   private. Share both grids within the team and distribute each row loop
   statically. Each sweep reads the previous sweep's output, so retain both
   barriers. After each set of pairs, one thread samples `phi_old`. Make
   sure the team finishes sampling before the grids can be reused.
3. **`tasks`**. Have a single thread generate one task per centre. Capture
   `k` with `firstprivate` and share the observations and results. Complete
   the tasks before the driver scans the scores. Predict how much load
   imbalance tasks can remove when every candidate takes the same steps.
4. **`nested`**. Reuse the outer worksharing loop and inner row team.
   Enable two active levels. Keep the product of team sizes equal to the
   thread budget. Check the reported team sizes, since runtimes can
   serialise an inner region.

```sh
pixi run build heater_search
export OMP_DYNAMIC=FALSE OMP_THREAD_LIMIT=4 OMP_NUM_THREADS=4
for method in rows cases tasks; do
    "$exe" "$method" "$cap/observations.txt" "build/$method.txt"
done
OMP_MAX_ACTIVE_LEVELS=2 OMP_NUM_THREADS=2,2 \
    "$exe" nested "$cap/observations.txt" build/nested.txt
```

Expect candidate × row team sizes of `1 x 4`, `4 x 1`, `4 x 1` and `2 x 2`.
Each active simulation needs two double precision grids, about $16N^2$
bytes. Estimate the memory cost before increasing the number of cases
in flight.

## 3. Check all predictions and measure

```sh
pixi run python tests/check_heater_search.py "$exe"
pixi run ctest --preset debug -R openmp_heater_search
```

The first command checks your completed starter. CTest checks the supplied
solution in `solution/search.f90`. Both compare all 63 centres, scores and
predictions against NumPy, including a second, noisy data set with a
different heater. A correct winner alone can hide a race elsewhere.

On Linux, choose one available logical CPU per physical core. Replace the
example IDs below with yours. The benchmark uses `taskset`.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target heater_search
pixi run python "$cap/benchmark.py" --cpus 0 2 4 6 --csv build/my-search.csv
```

Start with `--grids 33 --repeats 2` for a quick check. For the full run,
compare the medians on each grid with the serial median on that grid.
Which strategy wins at a fixed budget? Does the answer change with grid
size? Include the timing spread and the actual teams in your report.
Compare your explanation with the [worked example and measurements](openmp-capstone-results.md).

## Further experiments

* Generate observations with `reference.py generate build/new.txt --grid 65
  --centre 8 8 --noise 0.02 --seed 41`. Repeat with other seeds and noise
  levels. How often do you recover the centre? The synthetic observations
  use the same discretisation as the search, which makes this easier than
  recovering a real heater with uncertain shape or material properties.
* For a search that only needs the winner, stop a simulation when its
  partial sum of squares already exceeds a known complete score. Start
  with a fixed bound from one serial trial. How does that change the case
  for tasks? A pruned score is only a lower bound. Keep this experiment
  separate from the complete score map and benchmark.
