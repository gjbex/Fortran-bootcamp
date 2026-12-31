module heat_equation
    use iso_fortran_env, only: real64
    implicit none (type, external)
    private
    public :: initialise_temperature, integrate
    integer, parameter :: tile_x = 128, tile_y = 32

contains

    pure subroutine initialise_temperature(field, dx, dy)
        real(real64), intent(out) :: field(:, :)
        real(real64), intent(in) :: dx, dy

        real(real64), parameter :: pi = acos(-1.0_real64)
        integer :: i, j
        real(real64) :: x, y

        ! Define the edges as well as the interior on every call.
        field = 0.0_real64
        do j = 2, size(field, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(field, 1) - 1
                x = (i - 1) * dx
                field(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

    subroutine integrate(even, odd, weight_x, weight_y, steps, dt, tolerance, completed_steps, max_rate)
        real(real64), contiguous, intent(inout) :: even(:, :), odd(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        real(real64), intent(in) :: dt, tolerance
        integer, intent(out) :: completed_steps
        real(real64), intent(out) :: max_rate
        real(real64) :: max_change
        integer :: completed

        completed_steps = steps
        max_rate = 0.0_real64
        max_change = 0.0_real64
        !$omp parallel default(none) private(completed) &
        !$omp& shared(even, odd, weight_x, weight_y, steps, dt, tolerance, completed_steps, max_rate, max_change)
        completed = 0
        if (tolerance <= 0.0_real64) then
            ! One thread generates the tiles for every full group of three steps.
            !$omp single
            do while (steps - completed >= 3)
                if (mod(completed, 2) == 0) then
                    call advance_three(even, odd, weight_x, weight_y)
                else
                    call advance_three(odd, even, weight_x, weight_y)
                end if
                completed = completed + 3
            end do
            ! All threads need the same starting point for the remaining steps.
            !$omp end single copyprivate(completed)
        end if

        ! Finish any remainder, or check every step when stopping early.
        do while (completed < steps)
            completed = completed + 1
            if (tolerance <= 0.0_real64) then
                if (mod(completed, 2) == 1) then
                    call advance_interior(even, odd, weight_x, weight_y)
                else
                    call advance_interior(odd, even, weight_x, weight_y)
                end if
                cycle
            end if

            if (mod(completed, 2) == 1) then
                call advance_checked(even, odd, weight_x, weight_y, max_change)
            else
                call advance_checked(odd, even, weight_x, weight_y, max_change)
            end if

            !$omp single
            max_rate = max_change / dt
            max_change = 0.0_real64
            completed_steps = completed
            !$omp end single

            ! Every thread must leave the time loop on the same step.
            if (max_rate <= tolerance) exit
        end do
        !$omp end parallel
    end subroutine integrate

    subroutine advance_three(field, updated, rx, ry)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: rx, ry
        integer :: x, y

        do y = 2, size(field, 2) - 1, tile_y
            do x = 2, size(field, 1) - 1, tile_x
                ! TODO 1: Create a task with its own tile origin and weights.
                ! Keep the two grids shared. Classify every argument explicitly.
                call advance_tile(field, updated, rx, ry, x, y)
                ! TODO 2: End the task here.
            end do
        end do
        ! Finish every tile before the caller reverses the two grids.
        ! TODO 3: Wait once for all the tile tasks created by this call.
    end subroutine advance_three

    subroutine advance_tile(field, updated, rx, ry, x, y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: x, y
        ! Private scratch arrays use global indices. Only the origin varies.
        real(real64) :: first(x-2:x+tile_x+1, y-2:y+tile_y+1)
        real(real64) :: second(x-1:x+tile_x, y-1:y+tile_y)
        integer :: i, j, nx, ny, last_x, last_y

        nx = size(field, 1)
        ny = size(field, 2)
        last_x = min(x + tile_x - 1, nx - 1)
        last_y = min(y + tile_y - 1, ny - 1)

        ! Interior tiles overwrite every scratch value they need. At the plate
        ! edges, also supply zero neighbours outside the clipped sweeps.
        if (x <= 3 .or. y <= 3 .or. last_x >= nx-2 .or. last_y >= ny-2) then
            first = 0.0_real64
            second = 0.0_real64
        end if

        ! Step 1: include two layers around the output tile.
        do j = max(2, y-2), min(ny-1, last_y+2)
            !$omp simd
            do i = max(2, x-2), min(nx-1, last_x+2)
                first(i, j) = field(i, j) &
                    + rx * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + ry * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
            !$omp end simd
        end do

        ! Step 2: one layer remains.
        do j = max(2, y-1), min(ny-1, last_y+1)
            !$omp simd
            do i = max(2, x-1), min(nx-1, last_x+1)
                second(i, j) = first(i, j) &
                    + rx * (first(i-1, j) - 2 * first(i, j) + first(i+1, j)) &
                    + ry * (first(i, j-1) - 2 * first(i, j) + first(i, j+1))
            end do
            !$omp end simd
        end do

        ! Step 3: write just the owned interior points.
        do j = y, last_y
            !$omp simd
            do i = x, last_x
                updated(i, j) = second(i, j) &
                    + rx * (second(i-1, j) - 2 * second(i, j) + second(i+1, j)) &
                    + ry * (second(i, j-1) - 2 * second(i, j) + second(i, j+1))
            end do
            !$omp end simd
        end do
    end subroutine advance_tile

    subroutine advance_interior(field, updated, weight_x, weight_y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer :: i, j

        ! Both grids already have cold edges. Only write the interior.
        !$omp do schedule(static)
        do j = 2, size(field, 2) - 1
            !$omp simd
            do i = 2, size(field, 1) - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
            !$omp end simd
        end do
        !$omp end do
    end subroutine advance_interior

    subroutine advance_checked(field, updated, weight_x, weight_y, max_change)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        real(real64), intent(inout) :: max_change
        integer :: i, j

        ! Accumulate the change from the value just stored at this point.
        !$omp do schedule(static) reduction(max:max_change)
        do j = 2, size(field, 2) - 1
            !$omp simd reduction(max:max_change)
            do i = 2, size(field, 1) - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
                max_change = max(max_change, abs(updated(i, j) - field(i, j)))
            end do
            !$omp end simd
        end do
        !$omp end do
    end subroutine advance_checked

end module heat_equation
