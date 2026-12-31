# Heat diffusion in a square plate

Imagine a thin plate, warmer on the left than on the right, with all four
edges held cold. Heat spreads through the plate and escapes through the
edges. Our goal is to compute the temperature at every grid point after a
given number of time steps. The same calculation will run first in serial,
then with OpenMP threads and finally across MPI processes.

## The physical problem

Use dimensionless quantities. The coordinates $x$ and $y$ run from 0 to 1
from left to right and bottom to top, respectively. Time $t$ starts at zero.
Let $u(x,y,t)$ be the temperature above the fixed edge temperature.
The plate has constant thermal diffusivity scaled to one and no internal
heat source. At interior points for $t>0$, the heat equation is

$$
\frac{\partial u}{\partial t}
= \frac{\partial^2 u}{\partial x^2} +
\frac{\partial^2 u}{\partial y^2}.
$$

The left side measures how fast the temperature changes. The two terms
on the right measure the curvature of the temperature profile along each
axis. A point hotter than all its neighbours will cool.

The [Exercise 30 scheduling experiment](exercise-30.md#two-workloads)
also uses a triangular active region. It keeps the same grid, time step,
stencil and stability limit. At every time, including the initial state,
points with $x \geq y$ are held at zero. The remaining points use the
original initial condition and fixed outer edges. On unequal grids this
is a staircase approximation to the diagonal.

The [Exercise 34 extension](exercise-34-triangle.md) uses the same
triangular region. The cold constraint also applies at both intermediate
time levels inside each three-step tile.

We impose **fixed temperatures** (Dirichlet boundary conditions) for all
$t\geq 0$, including at the corners.

$$
u(0,y,t)=u(1,y,t)=u(x,0,t)=u(x,1,t)=0.
$$

The **initial temperature** is

$$
u(x,y,0)=\sin(\pi y)\left[\sin(\pi x)+\tfrac14\sin(2\pi x)\right].
$$

Here $\pi$ is the circle constant and angles are in radians. The first
sine in the brackets gives a central warm region. The second warms the
left half and cools the right half relative to that profile. This makes
an accidental exchange of the two axes visible even on a square grid.

## One time step

Choose $N_x$ and $N_y$ grid **points**, including the two endpoints on
each axis. Each count must be at least three. The spacings are
$\Delta x=1/(N_x-1)$ and $\Delta y=1/(N_y-1)$. Point $(i,j)$ has coordinates
$(i\Delta x,j\Delta y)$, with integer indices $0\le i<N_x$ and $0\le j<N_y$.

Let $\Delta t>0$ be the time step and $S$ the number of updates.
Write $U^n_{i,j}$ for the computed temperature at point $(i,j)$ after
$n$ updates, at time $n\Delta t$. Initialise $U^0$ from the initial
temperature and set the edges to exactly zero.

The Fortran exercises call a single temperature array `phi`. During a
stencil update, `phi_old(i+1, j+1)` supplies $U^n_{i,j}$ and
`phi(i+1, j+1)` receives $U^{n+1}_{i,j}$. The offsets account for
Fortran's one-based arrays. To reuse storage, the driver can
[swap allocations](exercise-04.md) or [alternate the argument order](exercise-24.md).

For every interior point, approximate each curvature using the neighbours
on either side. With weights $r_x=\Delta t/\Delta x^2$ and
$r_y=\Delta t/\Delta y^2$, the explicit forward Euler update is

$$
\begin{aligned}
U^{n+1}_{i,j} = U^n_{i,j}
&+ r_x (U^n_{i-1,j}-2U^n_{i,j}+U^n_{i+1,j}) \\
&+ r_y (U^n_{i,j-1}-2U^n_{i,j}+U^n_{i,j+1}).
\end{aligned}
$$

Repeat for $n=0,\ldots,S-1$. This five-point stencil computes the new
temperature directly from the old field. No linear system is needed.
Use two arrays with zero edges. Read only from the old array, write each
new interior point once, then swap the arrays. Updating in place would
make the answer depend on the order in which points are visited.

With OpenMP, finish all writes before swapping. With MPI, obtain the
neighbouring processes' old edge values before updating points that need
them. Only the physical edges of the plate are held cold.

### Choosing a stable time step

The old centre value has weight $1-2(r_x+r_y)$. Keeping this non-negative
makes the update a weighted average, so it cannot introduce a new maximum
or minimum apart from round-off. The solver enforces

$$
r_x+r_y\leq\tfrac12
\quad\Longleftrightarrow\quad
\Delta t\leq\frac{1}{2[(N_x-1)^2+(N_y-1)^2]}.
$$

Halving both spacings means doubling the **interval** counts. To keep the
same weights and final time, divide the time step by four and take four
times as many steps. That costs roughly 16 times as many point updates.

## Run the reference calculation

From the repository root, run `pixi install --locked` once to set up Python,
NumPy and Matplotlib. The first run below uses 32 horizontal and 24 vertical
intervals.

```sh
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o coarse.txt
pixi run solve --nx 65 --ny 49 --dt 0.000025 --steps 400 -o fine.txt
```

Both runs end at $t=S\Delta t=0.01$. The coarse maximum should be about
0.870352. Use `--steps 0` to inspect the initial field. Omit `-o` to print
only the final time and maximum.

### Write the same file from Fortran

Save one final snapshot per plain text file. The first line contains
`# nx ny dt steps` with the four values in that order. For example, a
three-by-three grid after one update gives

```text
# 3 3 0.01 1
0 0 0
0 0.84 0
0 0 0
```

The centre starts at 1 and each of its four cold neighbours has weight
0.04, leaving 0.84 at the centre.

Write $N_y$ whitespace-separated rows of $N_x$ temperatures, including
the boundaries. Start at the bottom, increasing $j$ between rows and $i$
within a row. Omit MPI halo copies. Python's `field[j, i]` corresponds to
Fortran's `phi(i+1, j+1)` with the default lower bounds of one. This keeps consecutive
horizontal values adjacent in memory in both implementations.

Use double precision and retain at least 17 significant decimal digits
for the time step and temperatures. Fortran's `(*(es25.16e3,1x))` format
works for a row of real values. Use `E` exponents so NumPy can read them.

## Visualize the result

Pass one snapshot to display its
temperature or two to display their signed difference. Add `-o` and a PNG
filename to save either plot without opening a window.

```sh
pixi run visualize coarse.txt
pixi run visualize fine.txt coarse.txt
pixi run visualize coarse.txt -o temperature.png
pixi run visualize fine.txt coarse.txt -o difference.png
```

The difference is **second file minus first file**. Red means the second
result is warmer, blue means colder and near-white means close to zero.
Both plots have a colour bar. The difference scale is symmetric about zero
and adjusts to the largest absolute difference, so even round-off can
produce strong colours. Check the scale before judging the size of an error.
The plot uses the same final-time check and common grid as the comparison
below. It shows raw differences without applying a tolerance.

## Check the result

Compare a Fortran run against Python at the same resolution first.
Supply the reference file first and the result to test second.

```sh
pixi run compare coarse.txt fortran.txt
```

At each point, let $a$ be the reference and $b$ the candidate temperature.
The test requires $|b-a|\leq A+R|a|$ everywhere. The absolute tolerance
$A$ (`--atol`, default $10^{-12}$) covers values near zero. The relative
tolerance $R$ (`--rtol`, default $10^{-10}$) scales with the reference.
These are starting values for double precision. Parallel runs can agree
exactly when each point uses the same operations in the same order.
Check indexing, buffer swaps and halo exchanges before relaxing tolerances.

Different discretizations introduce additional numerical error. For the
two runs above, try

```sh
pixi run compare fine.txt coarse.txt --atol 0.00005
```

The maximum absolute difference is about $3.38\times10^{-5}$. The chosen
tolerance applies to this example. The comparison uses the smaller point
count along each axis. Here every second fine point coincides with a
coarse point. For non-aligned grids the script uses linear interpolation
along each axis, which adds interpolation error. A coarse comparison
can miss errors between samples. Final times must agree to a relative
tolerance of $10^{-12}$. Exit codes are 0 for agreement, 1 for a mismatch
and 2 for invalid input.

### An independent check

Each sine product retains its shape while its amplitude decays. The exact
solution, with $e$ the base of natural logarithms, is

$$
u(x,y,t)=\sin(\pi y)\left[
e^{-2\pi^2t}\sin(\pi x)+\tfrac14 e^{-5\pi^2t}\sin(2\pi x)
\right].
$$

Taking two derivatives of each sine explains the decay rates. The second
term fades faster, so the temperature becomes more symmetric as it cools.
At the centre the second term vanishes. At time 0.01 the exact centre
temperature is about 0.820869. The method is first order in time and
second order in space, so the refinement above should reduce the maximum
error against the exact solution by roughly a factor of four.

## Temperature-dependent diffusivity for post-processing

[Exercise 19](exercise-19.md) asks what thermal diffusivity a hypothetical
material would have at the temperatures in a saved field. Thermal
diffusivity describes how quickly temperature differences spread through
a material. Let $\alpha(u)$ be this material's thermal diffusivity at
dimensionless temperature $u$, and let $\alpha_0=\alpha(0)>0$ be its
value at the cold edge temperature. Both have units of area per time.
Their ratio $a(u)$ is dimensionless.

We choose a linear model with dimensionless sensitivity $\beta=0.1$.

$$
a(u) = \frac{\alpha(u)}{\alpha_0} = 1 + \beta u.
$$

Each unit increase in $u$ adds 10% of the reference diffusivity.
For example, $u=0.84$ gives $a=1.084$, or 8.4% above the reference.
The model is illustrative and intended for the temperature range of
this plate. Its coefficient is not a measurement of a particular material.

At each saved grid point $(i,j)$ after $n$ updates, evaluate the ratio
$a(U^n_{i,j})$ directly. No neighbours or time history are required.
The four edges have $u=0$, so the ratio there is **one**. As the plate
cools towards the edge temperature, the ratio approaches one everywhere.

### Why the solver still uses constant diffusivity

The saved field solves the original equation with diffusivity scaled
to one. Evaluating a property afterwards does not change that solution.
If we instead modelled a plate with constant volumetric heat capacity
and temperature-dependent conductivity, using the reference diffusivity
to scale time, the conservation law would give

$$
\frac{\partial u}{\partial t}
= \frac{\partial}{\partial x}\left(a(u)\frac{\partial u}{\partial x}\right) +
\frac{\partial}{\partial y}\left(a(u)\frac{\partial u}{\partial y}\right).
$$

The spatial derivatives now act on the product of the relative
diffusivity and each temperature gradient. Simply multiplying the old
stencil's temperature increment by the local ratio would miss the
spatial variation of the coefficient. Solving this different problem
would require revisiting the discretisation and the stability limit.

## Two independent material properties

[Exercise 33](exercise-33.md) considers another hypothetical material.
Let $u \geq 0$ be the dimensionless temperature in the saved field,
$k(u)$ the thermal conductivity and $C(u)$ the volumetric heat capacity
(energy stored per unit volume per unit temperature increase). Their
positive reference values at the cold edge are $k(0)$ and $C(0)$.
Define the dimensionless ratios $K$ and $H$ by

$$
K(u) = \frac{k(u)}{k(0)} = 1 + 0.2u, \qquad
H(u) = \frac{C(u)}{C(0)} = 1 + 0.1u.
$$

Thermal diffusivity is $\alpha(u)=k(u)/C(u)$. Its dimensionless ratio
to the cold reference value is therefore

$$
A(u) = \frac{\alpha(u)}{\alpha(0)} = \frac{K(u)}{H(u)}.
$$

All three ratios equal one at a cold edge. This example uses a different
diffusivity law from Exercise 19 because both material properties vary.
The coefficients are illustrative. We evaluate the properties after
the simulation, leaving the heat solver unchanged.

## A fixed-temperature region inside the plate

[Exercise 20](exercise-20.md) changes the original problem by attaching
an ideal thermostat to a rectangular patch. It supplies or removes
whatever heat is needed to maintain a prescribed temperature. A heater
delivering a fixed amount of energy per unit time would be a different
model.

Use the same dimensionless coordinates $x,y$, time $t$ and temperature
$u$ as above. Let $H$ denote the closed heater region and $u_H$ its
fixed temperature.

$$
H = [3/8,5/8]\times[1/4,3/4], \qquad u_H = 1.5.
$$

The heater includes its perimeter. For all $t\geq 0$ we impose

$$
u(x,y,t)=
\begin{cases}
0 & \text{on the four outer edges},\\
u_H & \text{for } (x,y)\in H.
\end{cases}
$$

In the rest of the plate the diffusivity remains one. For $t>0$ and
$(x,y)$ in the open unit square outside $H$,

$$
\frac{\partial u}{\partial t}
= \frac{\partial^2 u}{\partial x^2} +
\frac{\partial^2 u}{\partial y^2}.
$$

At $t=0$ the heater is already at its set point. The initial field is

$$
u(x,y,0)=
\begin{cases}
u_H & (x,y)\in H,\\
\sin(\pi y)\left[\sin(\pi x)+\tfrac14\sin(2\pi x)\right] & (x,y)\notin H.
\end{cases}
$$

This idealisation creates an initial jump at the perimeter. The heater
acts as an internal Dirichlet boundary for the surrounding plate.
The earlier sine-product solution no longer applies. At steady state,
heat continues to flow from the heater to the cold edges even though
the temperature at each point has stopped changing.

### Discrete update with a mask

Let $M_{i,j}$ be true when grid point $(i\Delta x,j\Delta y)$ belongs
to $H$, using the zero-based indices and spacings defined above.
Let $V^{n+1}_{i,j}$ denote the candidate temperature computed by the
[original stencil](#one-time-step) from the current field $U^n$,
including its fixed heater values. Keep the candidate's outer edges
at zero. The accepted field after update $n+1$ is

$$
U^{n+1}_{i,j} =
\begin{cases}
u_H & M_{i,j}\text{ is true},\\
V^{n+1}_{i,j} & \text{otherwise}.
\end{cases}
$$

Apply the mask to the initial field too. Otherwise the first update
would use incorrect neighbours next to the heater. Compute the stopping
rate from the accepted fields $U^{n+1}$ and $U^n$. The overwritten
candidate values inside the heater are irrelevant to that rate.

The [original stability limit](#choosing-a-stable-time-step) still
suffices. Each free point uses the same weighted average of its old
value and its neighbours, some of which now have prescribed values.
If no grid point falls inside $H$, refine the grid. To put the heater
perimeter exactly on grid lines, choose an x interval count divisible
by eight and a y interval count divisible by four.
