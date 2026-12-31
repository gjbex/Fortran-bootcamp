program one_step
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64
    real(real64), parameter :: pi = acos(-1.0_real64)

    real(real64), parameter :: rx = dt / dx**2
    real(real64), parameter :: ry = dt / dy**2

    integer :: i, j
    real(real64) :: x, y
    real(real64) :: phi_old(nx, ny), phi(nx, ny)

    ! TODO: Replace the initialisation below with a call to initialise_temperature.
    ! Move pi, x and y into the subroutine. The update still needs i and j.
    ! Leave the four edges at exactly zero.
    phi_old = 0.0_real64
    do j = 2, ny - 1
        y = (j - 1) * dy
        do i = 2, nx - 1
            x = (i - 1) * dx
            phi_old(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
        end do
    end do

    phi = 0.0_real64
    do j = 2, ny - 1
        do i = 2, nx - 1
            phi(i, j) = phi_old(i, j) &
                + rx * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                + ry * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
        end do
    end do

    call write_snapshot('step-01.txt', phi, dt, 1)

contains

    ! TODO: Define initialise_temperature(phi, dx, dy) here.
    ! Use the shape of phi for the loop bounds and the supplied spacings.

end program one_step
