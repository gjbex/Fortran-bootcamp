program test_snapshot_io
    use iso_fortran_env, only: real32, real64
    use ieee_arithmetic, only: ieee_value, ieee_quiet_nan
    use snapshot_io, only: write_snapshot, read_snapshot
    implicit none

    real(real64) :: field(4, 3), nan
    real(real64), parameter :: dt = 0.01_real64
    character(:), allocatable :: message
    real(real64), allocatable :: restored(:, :)
    real(real32), allocatable :: single(:, :)
    real(real64) :: saved_dt
    integer :: steps

    call read_snapshot('missing/file.txt', restored, saved_dt, steps, message)
    call expect_error('open failed')
    if (allocated(restored)) error stop 'unexpected field after failed read'

    field = 0.0_real64
    field(2, 2) = 0.75_real64
    nan = ieee_value(0.0_real64, ieee_quiet_nan)

    call write_snapshot('missing/file.txt', field, dt, 0, message)
    call expect_error('open failed')
    if (index(message, 'missing/file.txt') == 0) error stop 'missing path'

    ! A successful call must clear the previous diagnostic.
    call write_snapshot('valid.txt', field, dt, 1, message)
    if (allocated(message)) error stop message
    call read_snapshot('valid.txt', restored, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (steps /= 1 .or. abs(saved_dt - dt) > epsilon(dt)) error stop 'incorrect metadata'
    if (any(shape(restored) /= shape(field))) error stop 'incorrect grid shape'
    if (any(abs(restored - field) > epsilon(dt))) error stop 'incorrect field'

    ! Invalid calls must leave valid.txt intact for the Python reader.
    call write_snapshot('valid.txt', field(:2, :), dt, 0, message)
    call expect_error('three points')
    call write_snapshot('valid.txt', field, dt, -1, message)
    call expect_error('negative step')
    call write_snapshot('valid.txt', field, 0.0_real64, 0, message)
    call expect_error('positive')
    call write_snapshot('valid.txt', field, 1.0_real64, 0, message)
    call expect_error('stability')
    call write_snapshot('valid.txt', field, nan, 0, message)
    call expect_error('non-finite time step')
    field(3, 2) = nan
    call write_snapshot('valid.txt', field, dt, 0, message)
    call expect_error('non-finite temperature')

    ! Read a double-precision snapshot into a single-precision field.
    call read_snapshot('valid.txt', single, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (any(abs(real(single, real64) - restored) > epsilon(dt))) error stop 'incorrect conversion'
    call write_snapshot('single.txt', single, dt, steps, message)
    if (allocated(message)) error stop message
    call read_snapshot('single.txt', restored, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (any(abs(real(single, real64) - restored) > epsilon(dt))) error stop 'incorrect single output'

    single(2, 2) = ieee_value(0.0_real32, ieee_quiet_nan)
    call write_snapshot('valid.txt', single, dt, steps, message)
    call expect_error('non-finite temperature')
    restored(2, 2) = 1.0e40_real64
    call write_snapshot('large.txt', restored, dt, steps)
    call read_snapshot('large.txt', single, saved_dt, steps, message)
    call expect_error('outside real32 range at row 2')
    if (allocated(single)) error stop 'unexpected single field after failed read'

contains

    subroutine expect_error(fragment)
        character(*), intent(in) :: fragment

        if (.not. allocated(message)) error stop 'expected error: ' // fragment
        if (index(message, fragment) == 0) error stop message
    end subroutine expect_error
end program test_snapshot_io
