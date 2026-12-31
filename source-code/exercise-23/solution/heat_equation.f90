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

    subroutine integrate(phi_old, phi, weight_x, weight_y, steps)
        real(real64), allocatable, intent(inout) :: phi_old(:, :), phi(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        real(real64), allocatable :: temporary(:, :)
        integer :: step, i, j, nx, ny

        nx = size(phi_old, 1)
        ny = size(phi_old, 2)

        !$omp parallel default(none) private(step, i, j) &
        !$omp& shared(phi_old, phi, temporary, weight_x, weight_y, nx, ny, steps)
        do step = 0, steps - 1
            !$omp do schedule(static)
            do j = 2, ny - 1
                do i = 2, nx - 1
                    phi(i, j) = phi_old(i, j) &
                        + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                        + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
                end do
            end do
            !$omp end do

            ! Only one thread may change the shared allocations.
            !$omp single
            phi(:, 1) = 0.0_real64
            phi(:, ny) = 0.0_real64
            phi(1, :) = 0.0_real64
            phi(nx, :) = 0.0_real64
            call move_alloc(phi_old, temporary)
            call move_alloc(phi, phi_old)
            call move_alloc(temporary, phi)
            !$omp end single
        end do
        !$omp end parallel
    end subroutine integrate

end module heat_equation
