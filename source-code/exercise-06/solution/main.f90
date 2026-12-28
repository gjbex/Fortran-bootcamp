program time_stepping
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64

    real(real64), parameter :: rx = dt / dx**2
    real(real64), parameter :: ry = dt / dy**2

    integer :: step, steps
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :)
    real(real64), allocatable :: temporary(:, :)

    steps = number_of_steps()
    allocate(temperature(nx, ny), next_temperature(nx, ny))
    call initialise_temperature(temperature, dx, dy)

    do step = 1, steps
        next_temperature(:, :) = advance(temperature, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
    end do

    call write_snapshot('final.txt', temperature, dt, steps)

contains

    ! Optional command-line argument for testing different numbers of updates.
    integer function number_of_steps() result(count)
        character(32) :: argument
        integer :: status

        count = 100
        if (command_argument_count() == 0) return
        if (command_argument_count() /= 1) error stop 'Expected one non-negative step count'
        call get_command_argument(1, argument, status=status)
        if (status /= 0 .or. len_trim(argument) == 0) error stop 'Invalid step count'
        if (verify(trim(argument), '0123456789') /= 0) error stop 'Expected a non-negative integer'
        read(argument, *, iostat=status) count
        if (status /= 0) error stop 'Step count out of range'
    end function number_of_steps

end program time_stepping
