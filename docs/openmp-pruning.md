# Can we stop a losing simulation early?

In [Where is the heater?](openmp-capstone.md) each of the 63 simulations
runs for four observation intervals. Suppose we only want the location
of the best fit. As soon as one candidate cannot win, we can stop advancing
its plate. Some simulations will now be much shorter than others.
**Will explicit tasks beat dynamic loop scheduling?**

Allow 60–90 minutes for this optional second stage. The first stage remains
available through the original three-argument interface. This extension
parallelises whole candidates. Each simulation uses one thread.

## A safe stopping test

For candidate centre $c$, let $p_{si}(c)$ be the predicted temperature
at sensor $s$ and observation $i$, and $d_{si}$ the corresponding reading.
After $m$ observations the partial sum of squared errors is

$$
J_m(c)=\sum_{i=1}^{m}\sum_{s=1}^{6}
\left(p_{si}(c)-d_{si}\right)^2,\qquad 1\le m\le 4.
$$

Each new term is nonnegative, so $J_m(c)\le J_4(c)$. Let $B$ be the
smallest **completed** score published so far. If $J_m(c)>B$, this
candidate cannot win. Return immediately after that observation.
Use a strict comparison so that a tied candidate with a smaller original
index can still win. The driver applies `minloc` to complete scores in
original index order, independently of execution order.

A partial score is a lower bound on that candidate's eventual score.
Publishing it as the global upper bound could eliminate the true winner.
A thread that reads an older valid upper bound may do extra work, but
can still prune safely. Concurrent access must still be synchronised.

## Implement three experiments

Edit [the starter](../source-code/openmp-capstone/skeleton/pruning.f90). The supplied
starter runs full simulations, records interval counts and worker IDs,
and includes the scheduling code. Each new pair of sweeps returns the
field to `phi_old`. Accumulate the six squared residuals once per
observation, in the same order for all three modes.

1. **`off`** is the control. Leave all 63 candidates in the parallel
   search and verify that they take 252 intervals in total.
2. **`fixed`**. Before creating the team, run the first candidate in
   `sequence` to completion with both logical flags false. Store the
   result at its original index, set `best` to its score, and start the
   parallel loop at position two. Read this immutable bound at each of
   the first three observations. Return when the score exceeds it.
3. **`shared`**. Seed the search exactly as in `fixed`. In `simulate`,
   use `!$omp atomic read` immediately before copying `best` to `bound`.
   After the fourth observation, use `!$omp atomic update` on
   `best = min(best, result%error)`. Keep the candidate index out of
   this update. A separate write of the index could race with another
   improvement. The driver already finds the winner after the team joins.

The seed is part of the measured search and runs on thread zero before
parallel work starts. A reduction that only publishes its minimum at the
end would miss opportunities for early termination.

## Run and check

Run from the repository root. Replace `heater_search` with
`heater_search_solution` to try the [completed solution](../source-code/openmp-capstone/solution/pruning.f90).

```sh
pixi run configure
pixi run build heater_search heater_search_solution
cap=source-code/openmp-capstone
exe=./build/debug/bin/heater_search
export OMP_NUM_THREADS=4 OMP_DYNAMIC=FALSE
"$exe" static "$cap/observations.txt" build/control.txt off natural
"$exe" dynamic "$cap/observations.txt" build/fixed.txt fixed natural
"$exe" tasks "$cap/observations.txt" build/shared.txt shared natural
pixi run python "$cap/visualize.py" "$cap/observations.txt" build/shared.txt -o build/shared.png
pixi run python tests/check_heater_search.py "$exe" --pruning
pixi run ctest --preset debug -R openmp_heater_pruning
```

The Python check tests your executable. CTest tests the supplied solution.
Check the winner and every computed prediction against the exhaustive
NumPy search, including noisy observations at another location. Fixed
bounds give repeatable interval counts. For a changing bound, check that
no unfinished candidate could beat or tie the completed minimum.
Try `OMP_NUM_THREADS=1` with `static` to reproduce a sequential search.

Omit `-o build/shared.png` for an interactive plot. Grey squares in the
score map mark unfinished trials. The bottom row shows the work per
candidate, the executing thread and the work per thread. The file retains
the original candidate order. After the grid and run metadata, each row
holds the centre coordinates, accumulated score, interval count, zero-based
thread ID and 24 predictions. Skipped readings are `NaN`. The score is
complete only when the interval count is four.

## Investigate scheduling

The five-argument interface is `POLICY OBSERVATIONS RESULTS MODE ORDER`.
The driver selects a runtime schedule before the team starts. The task
version uses one producer and captures each candidate index with `firstprivate`.

| Policy | How work is assigned |
|---|---|
| `static` | Contiguous blocks of candidate indices in the chosen sequence |
| `cyclic` | `static,1` distributes single candidates round-robin |
| `dynamic` | `dynamic,1` gives one candidate to the next available thread |
| `guided` | `guided,1` assigns decreasing chunks with a minimum size of one |
| `tasks` | One explicit task per candidate, scheduled by the runtime |

Try `natural` (increasing candidate index), `centre` (move candidate 32 at
the plate centre to the front), and `random` (one reproducible shuffle
with seed 35). For a fixed order, compare policies with `fixed` first.
Changing the order also changes the seed bound. With `shared`, even the
same order can lead to different amounts of work across runs.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target heater_search
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python "$cap/benchmark_pruning.py" --cpus 0 2 4 6 --grid 129 --csv build/pruning.csv
```

Choose available CPU IDs on distinct physical cores under Linux. Use
`--grid 33 --repeats 2` for a quick check. Add `--solution` after
building the release solution to benchmark it. The script runs the full
policy matrix at the requested thread count and adds a one-thread static
control for each mode and order.

Report median time and spread, total stencil updates, completed and
pruned trials and the distribution of work. Compare `off` with `shared`
at the same thread count to assess pruning. Compare one and several
threads with the same bound and order to study parallel speedup. Explain
why a fast run may have a less even distribution of work. Then consult
the [worked example and measurements](openmp-pruning-results.md).
