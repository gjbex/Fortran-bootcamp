# Teaching modern Fortran · Exercises 1–21

Use this guide before handing out each starter. Assume participants can program
and are new to Fortran. Each heading links to the exercise and the file links
open the starter code that participants change. Earlier skills carry forward.

Allow about 20 minutes to teach and 20 minutes to practise. Demonstrate the
new syntax on a small example, ask the **Check** question, then let participants
work through the TODOs. Keep optional experiments for extra time.
Start with the [plate and reference solver](heat-equation.md) and demonstrate
[building and running](building.md) once. Treat supplied modules as callable
interfaces until the exercise asks participants to change them.

| Exercises | Teaching focus |
|---|---|
| 1–5 | From an indexed grid to procedures and time stepping |
| 6–9 | Modules, command-line input and derived types |
| 10–12 | Three ways to express a stencil and measure it |
| 13–16 | Reductions, convergence, precision and generic interfaces |
| 17–21 | Restart, binary I/O, elemental functions, masks and output arguments |

## Grids and procedures

### [01 — Initialise the plate](exercise-01.md)

[`main.f90`](../source-code/exercise-01/skeleton/main.f90)

- **Teach** the declaration section, `implicit none`, `use …, only:`, `parameter`, `real(real64)` and kind suffixes. Read `acos` and `sin` as intrinsics. Declare `phi(nx,ny)`, assign a scalar to the whole grid and nest inclusive `do` loops with `i` innermost. Show `call` using the supplied writer.
- **Check** Where does Python element `[0,0]` go? At `(1,1)`. For horizontal index `i` and vertical index `j`, Python uses `[j-1,i-1]`. Subtract one when computing coordinates. Leave the outer rows and columns cold.

### [02 — Take one step](exercise-02.md)

[`main.f90`](../source-code/exercise-02/skeleton/main.f90)

- **Teach** named constant expressions for the two stencil weights, real division, `**`, line continuation with `&` and neighbour subscripts. Read only the old field and write a separate field over `2:nx-1` and `2:ny-1`, where `nx` and `ny` count all grid points along each axis.
- **Check** Why keep two fields? An in-place sweep would read some neighbours at the new time level. On the supplied 33 × 25 grid the centre at `(17,13)` should fall from 1 to about 0.99802828.

### [03 — Extract initialisation](exercise-03.md)

[`main.f90`](../source-code/exercise-03/skeleton/main.f90)

- **Teach** an internal `subroutine` after `contains`, its explicit interface, actual and dummy arguments, `intent(in)` and `intent(out)`. Use an assumed-shape `phi(:,:)` and `size(phi,dim)`. Explain host association so students recognise accidental dependence on the main program.
- **Check** Can we pass a differently sized grid? Yes, if the procedure takes its bounds from the dummy array, receives the correct spacings and defines every element including the edges.

### [04 — Repeat the update](exercise-04.md)

[`main.f90`](../source-code/exercise-04/skeleton/main.f90)

- **Teach** deferred-shape `allocatable` arrays, `allocate`, a counted loop and three `move_alloc` calls via an unallocated temporary. Trace which name owns each allocation after every move. Use the supplied step reader.
- **Check** What happens with zero steps? The initial field remains current. After each completed swap the same name again refers to the current field. The loop variable can exceed the requested count on normal termination.

### [05 — Return a field](exercise-05.md)

[`main.f90`](../source-code/exercise-05/skeleton/main.f90)

- **Teach** `pure function … result(phi)`, read-only arguments, local counters, a result shaped with `size` and assignment of a function reference. Keep the time loop and allocation exchange in the caller.
- **Check** Can the result rely on the caller's cold edges? No. The function must define its entire result on every invocation. Purity alone gives no guarantee about temporary storage.

## Organising the solver

### [06 — Share numerical procedures](exercise-06.md)

[`heat_equation.f90`](../source-code/exercise-06/skeleton/heat_equation.f90) · [`main.f90`](../source-code/exercise-06/skeleton/main.f90)

- **Teach** `module`, default `private`, explicit `public`, module `contains` and selective imports in the client. Move both numerical procedures into the module and make initialisation pure. Explain why the build compiles a module before its users.
- **Check** Where does `real64` come from after the move? The module needs its own import. The internal step reader stays with the program.

### [07 — Read the grid and time step](exercise-07.md)

[`main.f90`](../source-code/exercise-07/skeleton/main.f90)

- **Teach** `command_argument_count`, the supplied argument and conversion helpers, deferred-length allocatable strings, `do while`, `select case`, validation and failure paths. Convert integers to real before squaring. Allocate only after validating the dimensions.
- **Check** Which inputs are admissible? At least three points per axis, positive time step and a sum of horizontal and vertical stencil weights at most 0.5. Refining either axis lowers the maximum stable time step.

### [08 — Group the parameters](exercise-08.md)

[`main.f90`](../source-code/exercise-08/skeleton/main.f90)

- **Teach** a derived type definition, default component initialisation, `type(simulation_parameters)`, component selection with `%` and passing one object with `intent(out)`. Keep the output path separate.
- **Check** What survives on entry to the parser? Default-initialised components receive their declared defaults. Do not rely on arbitrary previous values of the actual argument.

### [09 — Bind the derived quantities](exercise-09.md)

[`simulation_config.f90`](../source-code/exercise-09/skeleton/simulation_config.f90) · [`main.f90`](../source-code/exercise-09/skeleton/main.f90)

- **Teach** the two roles of `contains`. Inside the type, `procedure` declares a binding. Inside the module, implement the pure functions with a `class(simulation_parameters), intent(in)` passed object. Call them with `params%dx()` and similar syntax.
- **Check** Why keep `nx` as data and compute `dx()`? The spacing follows the current dimension. Reuse the spacing functions in the weights to avoid stale copies.

## Expressing the stencil

For 10–12 use identical inputs, optimised builds and repeated timings. Check
the final field before interpreting timings. Show how the supplied
`system_clock` calls give elapsed ticks. Convert the difference to real
before dividing by the number of ticks per second.

### [10 — Reverse the loops](exercise-10.md)

Before editing the loops, optionally [time the same stencil
in Debug and Release](exercise-10-builds.md). Ask which conclusions are
possible when optimisation and runtime checks change together.
For a second experiment, [change the compiler](exercise-10-compilers.md)
and ask which settings the Release label leaves unspecified.

[`heat_equation.f90`](../source-code/exercise-10/skeleton/heat_equation.f90)

- **Teach** Fortran array element order. For this contiguous grid, increasing the first index advances one element. Increasing the second advances a whole column. Exchange the loops while retaining each index's bounds.
- **Check** Why test a rectangular grid? A square can hide interchanged bounds. Expect the same field and measure the cost of the new stride.

### [11 — Use array sections](exercise-11.md)

[`heat_equation.f90`](../source-code/exercise-11/skeleton/heat_equation.f90)

- **Teach** inclusive section triplets, rank, shape, conformability, scalar expansion and elementwise arithmetic. Align each shifted neighbour section with the destination interior.
- **Check** Can the sections start at different indices? Yes. Corresponding extents must agree. Keep the boundary assignments separate.

### [12 — Express independent iterations](exercise-12.md)

[`heat_equation.f90`](../source-code/exercise-12/skeleton/heat_equation.f90)

- **Teach** the two-index `do concurrent` header with colon bounds. Ask students to justify independence from the arrays each iteration reads and writes. Revisit purity for any procedure calls.
- **Check** Does this guarantee multiple threads? No. It permits independent execution. Inspect compiler evidence and timings before drawing conclusions.

## Diagnostics and precision

### [13 — Summarise a snapshot](exercise-13.md)

[`main.f90`](../source-code/exercise-13/skeleton/main.f90)

- **Teach** `minval`, `maxval`, `maxloc`, `sum`, `size` and `count(mask,kind=int64)`. Demonstrate `optional` outputs, `present` guards and keyword calls that skip earlier outputs. Use the supplied reader and compare with Python.
- **Check** What shape does `sum(phi,dim=1)` return? One total per vertical position. Divide by the first extent for the mean over the horizontal direction. Reducing dimension 2 leaves one value per horizontal position.

### [14 — Stop on a small rate of change](exercise-14.md)

[`main.f90`](../source-code/exercise-14/skeleton/main.f90)

- **Teach** logical flags, guarded evaluation, `exit` and explicit completed-step accounting. Evaluate `maxval(abs(new-old))/dt` while both fields are available, where `new` and `old` are successive grids and `dt` is the positive time step. Commit the update before exiting.
- **Check** When is there no rate to print? When the check is disabled or no update ran. A positive tolerance enables the test and equality counts as convergence.

### [15 — Change working precision](exercise-15.md)

[`heat_equation.f90`](../source-code/exercise-15/skeleton/heat_equation.f90) · [`main.f90`](../source-code/exercise-15/skeleton/main.f90)

- **Teach** `real32`, `real64`, a shared kind parameter `wp`, literals such as `0.0_wp` and explicit `real(value,wp)` conversions. Trace the kinds of spacings, weights, buffers, expressions and arguments. Widen the scalar maximum before division and the final grid for the supplied writer.
- **Check** Can widening recover a difference already rounded to zero? No. Use this to motivate the optional convergence and performance experiments.

### [16 — Overload snapshot I/O](exercise-16.md)

[`snapshot_io.f90`](../source-code/exercise-16/skeleton/snapshot_io.f90) · [`main.f90`](../source-code/exercise-16/skeleton/main.f90)

- **Teach** generic `interface` blocks and `module procedure` lists. Distinguish specifics by the field kind, keep the generic names public and forward the appropriate `phi32` or `phi64` keyword to the supplied record routines. Revisit allocatable output arguments.
- **Check** How does the compiler choose a reader before allocation? The declared kind of the actual field is already known. The file contents do not select the procedure.

## State, storage and array operations

### [17 — Restart from text](exercise-17.md)

[`main.f90`](../source-code/exercise-17/skeleton/main.f90)

- **Teach** `allocated` for an optional restart path, restoring an allocatable field and metadata, recovering extents with `size` and periodic writes with `mod`. Guard the positive interval in a separate `if` because Fortran need not short-circuit `.and.`.
- **Check** Restarting at step 40 with target 100, how many updates remain? 60. Save the current field after the swap. The other buffer can be reconstructed.

### [18 — Stream binary checkpoints](exercise-18.md)

[`checkpoint_io.f90`](../source-code/exercise-18/skeleton/checkpoint_io.f90) · [`main.f90`](../source-code/exercise-18/skeleton/main.f90)

- **Teach** `open(newunit=…)`, `access='stream'`, `form='unformatted'`, file status and action, ordered `read` and `write`, `close`, `iostat` and `iomsg`. Trace the supplied error paths. Match header order and kinds, validate dimensions and precision before reading the whole array in Fortran element order.
- **Check** Why retain the text snapshot? The comparison tools read it. Raw binary data depend on representation and byte order. Compare equivalent restart workloads.

### [19 — Apply a scalar material law](exercise-19.md)

[`main.f90`](../source-code/exercise-19/skeleton/main.f90)

- **Teach** `elemental` functions with scalar inputs and result, default purity, scalar expansion and conformable array arguments. Evaluate the same law at the maximum and on the whole field. This is post-processing.
- **Check** What ratio belongs on the cold boundary? One. Applying the function to the interior alone would leave incorrect edge values.

### [20 — Hold a heater at fixed temperature](exercise-20.md)

[`main.f90`](../source-code/exercise-20/skeleton/main.f90)

- **Teach** logical arrays, inclusive coordinate tests joined by `.and.`, `any`, `merge`, `where` and `maxval` with a `mask=` argument. Reject an empty heater and restore the fixed temperature after each update.
- **Check** Which maximum needs a mask? Use `mask=.not. heater_mask` to report the hottest point outside the heater. The stopping test can use the whole grid because restored heater points have zero change.

### [21 — Write into the caller's buffer](exercise-21.md)

[`heat_equation.f90`](../source-code/exercise-21/skeleton/heat_equation.f90) · [`main.f90`](../source-code/exercise-21/skeleton/main.f90)

- **Teach** conversion from an array-valued function to a `pure subroutine` with an explicit-shape `intent(out)` second argument. Replace the assignment with `call` and retain separate input and output storage.
- **Check** Is a speedup guaranteed? No. The compiler may already avoid a function-result copy. Check both fields and compare timings under the same build settings.

The [spatial blocking capstone](modern-fortran-capstone.md) is independent
study outside the teaching schedule. Ask trainees to predict which grid
will benefit from short row segments, then explain one result that challenged
their prediction. Both parallel tracks still start from Exercise 21.

Continue with the [OpenMP teaching guide](teaching-openmp.md).
