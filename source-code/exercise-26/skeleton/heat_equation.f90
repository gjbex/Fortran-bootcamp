module heat_equation
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: initialise_temperature, integrate

contains

    pure subroutine initialise_temperature(phi, dx, dy)
        real(real64), intent(out) :: phi(:, :)
        real(real64), intent(in) :: dx, dy

        real(real64), parameter :: pi = acos(-1.0_real64)
        integer :: i, j
        real(real64) :: x, y

        ! Define the edges as well as the interior on every call.
        phi = 0.0_real64
        do j = 2, size(phi, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(phi, 1) - 1
                x = (i - 1) * dx
                phi(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

    subroutine integrate(phi_old, phi, weight_x, weight_y, steps, dt, tolerance, completed_steps, max_rate)
        real(real64), contiguous, intent(inout) :: phi_old(:, :), phi(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        real(real64), intent(in) :: dt, tolerance
        integer, intent(out) :: completed_steps
        real(real64), intent(out) :: max_rate
        real(real64) :: max_change
        integer :: completed, i, j

        completed_steps = steps
        max_rate = 0.0_real64
        max_change = 0.0_real64
        !$omp parallel default(none) private(completed, i, j) &
        !$omp& shared(phi_old, phi, weight_x, weight_y, steps, dt, tolerance, completed_steps, max_rate, max_change)
        do completed = 0, steps - 1
            ! TODO 1: Keep these calls for fixed steps. With a tolerance, pass
            ! max_change to a new advance_checked routine in both grid orders.
            if (mod(completed, 2) == 0) then
                call advance_interior(phi_old, phi, weight_x, weight_y)
            else
                call advance_interior(phi, phi_old, weight_x, weight_y)
            end if

            if (tolerance > 0.0_real64) then
                ! TODO 3: Remove this second pass and its unused indices after
                ! moving the reduction. Keep single, the reset and the exit test.
                !$omp do schedule(static) reduction(max:max_change)
                do j = 2, size(phi_old, 2) - 1
                    do i = 2, size(phi_old, 1) - 1
                        max_change = max(max_change, abs(phi_old(i, j) - phi(i, j)))
                    end do
                end do
                !$omp end do

                !$omp single
                max_rate = max_change / dt
                max_change = 0.0_real64
                completed_steps = completed + 1
                !$omp end single

                ! Every thread must leave the time loop on the same step.
                if (max_rate <= tolerance) exit
            end if
        end do
        !$omp end parallel
    end subroutine integrate

    subroutine advance_interior(phi_old, phi, weight_x, weight_y)
        real(real64), contiguous, intent(in) :: phi_old(:, :)
        real(real64), contiguous, intent(inout) :: phi(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer :: i, j

        ! Both grids already have cold edges. Only write the interior.
        !$omp do schedule(static)
        do j = 2, size(phi_old, 2) - 1
            do i = 2, size(phi_old, 1) - 1
                phi(i, j) = phi_old(i, j) &
                    + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
        end do
        !$omp end do
    end subroutine advance_interior

    ! TODO 2: Start advance_checked from advance_interior. Reduce the shared
    ! maximum on the row loop using each newly stored temperature.

end module heat_equation
