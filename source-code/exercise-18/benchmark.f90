program benchmark_checkpoint
    use iso_fortran_env, only: real64, int64
    use working_precision, only: wp
    use heat_equation, only: initialise_temperature, advance
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: read_snapshot, write_snapshot
    use checkpoint_io, only: read_checkpoint, write_checkpoint
    implicit none

    type(simulation_parameters) :: params
    character(:), allocatable :: path
    real(wp), allocatable :: phi(:, :), phi_restored(:, :)
    integer(int64) :: start, middle, finish, rate
    integer :: steps, i
    real(real64) :: dt
    logical :: binary

    call read_options(params, path)
    if (.not. allocated(path)) error stop 'Supply -o FILE (.bin for binary)'
    binary = index(path, '.bin', back=.true.) == len(path) - 3 .and. len(path) >= 4
    allocate(phi(params%nx, params%ny))
    call initialise_temperature(phi, real(params%dx(), wp), real(params%dy(), wp))
    do i = 1, params%steps
        phi(:, :) = advance(phi, real(params%rx(), wp), real(params%ry(), wp))
    end do

    ! Include open, validation, transfer and close. The reader also allocates the field.
    call system_clock(start, rate)
    if (binary) then
        call write_checkpoint(path, phi, params%dt, params%steps)
    else
        call write_snapshot(path, phi, params%dt, params%steps)
    end if
    call system_clock(middle)
    if (binary) then
        call read_checkpoint(path, phi_restored, dt, steps)
    else
        call read_snapshot(path, phi_restored, dt, steps)
    end if
    call system_clock(finish)

    if (rate <= 0 .or. middle <= start .or. finish <= middle) error stop 'Invalid clock interval'
    if (any(shape(phi_restored) /= shape(phi))) error stop 'Incorrect dimensions'
    if (steps /= params%steps .or. abs(dt - params%dt) > 0.0_real64) error stop 'Incorrect metadata'
    if (maxval(abs(phi_restored - phi)) > 0.0_wp) error stop 'Inexact round trip'
    print '(i0,2(1x,es24.16))', storage_size(phi), real(middle-start, real64)/rate, real(finish-middle, real64)/rate
end program benchmark_checkpoint
