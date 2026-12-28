program initial_state
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64
    real(real64), parameter :: pi = acos(-1.0_real64)

    integer :: i, j
    real(real64) :: x, y
    real(real64) :: temperature(nx, ny)

    ! Leave the four edges at exactly zero.
    temperature = 0.0_real64
    do j = 2, ny - 1
        y = (j - 1) * dy
        do i = 2, nx - 1
            x = (i - 1) * dx
            temperature(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
        end do
    end do

    call write_snapshot('initial.txt', temperature, dt, 0)
end program initial_state
