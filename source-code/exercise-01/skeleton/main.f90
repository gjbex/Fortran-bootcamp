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
    ! TODO: Declare temperature as a two-dimensional real(real64) array.
    ! Use the default lower bounds of one. Include the edges in the array.

    temperature = 0.0_real64
    ! TODO: Use nested do loops to visit only the interior points.
    ! The point (1, 1) is at x = y = 0. Assign temperature(i, j).

    call write_snapshot('initial.txt', temperature, dt, 0)
end program initial_state
