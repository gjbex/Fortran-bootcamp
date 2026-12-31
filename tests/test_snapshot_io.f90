program test_snapshot_io
    use iso_fortran_env, only: real32, real64
    use ieee_arithmetic, only: ieee_value, ieee_quiet_nan
    use snapshot_io, only: write_snapshot, read_snapshot
    implicit none

    real(real64) :: phi(4, 3), nan
    real(real64), parameter :: dt = 0.01_real64
    character(:), allocatable :: message
    real(real64), allocatable :: phi_restored(:, :)
    real(real32), allocatable :: phi32(:, :)
    real(real64) :: saved_dt
    integer :: steps

    call read_snapshot('missing/file.txt', phi_restored, saved_dt, steps, message)
    call expect_error('open failed')
    if (allocated(phi_restored)) error stop 'unexpected field after failed read'

    phi = 0.0_real64
    phi(2, 2) = 0.75_real64
    nan = ieee_value(0.0_real64, ieee_quiet_nan)

    call write_snapshot('missing/file.txt', phi, dt, 0, message)
    call expect_error('open failed')
    if (index(message, 'missing/file.txt') == 0) error stop 'missing path'

    ! A successful call must clear the previous diagnostic.
    call write_snapshot('valid.txt', phi, dt, 1, message)
    if (allocated(message)) error stop message
    call read_snapshot('valid.txt', phi_restored, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (steps /= 1 .or. abs(saved_dt - dt) > epsilon(dt)) error stop 'incorrect metadata'
    if (any(shape(phi_restored) /= shape(phi))) error stop 'incorrect grid shape'
    if (any(abs(phi_restored - phi) > epsilon(dt))) error stop 'incorrect field'

    ! Invalid calls must leave valid.txt intact for the Python reader.
    call write_snapshot('valid.txt', phi(:2, :), dt, 0, message)
    call expect_error('three points')
    call write_snapshot('valid.txt', phi, dt, -1, message)
    call expect_error('negative step')
    call write_snapshot('valid.txt', phi, 0.0_real64, 0, message)
    call expect_error('positive')
    call write_snapshot('valid.txt', phi, 1.0_real64, 0, message)
    call expect_error('stability')
    call write_snapshot('valid.txt', phi, nan, 0, message)
    call expect_error('non-finite time step')
    phi(3, 2) = nan
    call write_snapshot('valid.txt', phi, dt, 0, message)
    call expect_error('non-finite temperature')

    ! Read a double-precision snapshot into a single-precision field.
    call read_snapshot('valid.txt', phi32, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (any(abs(real(phi32, real64) - phi_restored) > epsilon(dt))) error stop 'incorrect conversion'
    call write_snapshot('single.txt', phi32, dt, steps, message)
    if (allocated(message)) error stop message
    call read_snapshot('single.txt', phi_restored, saved_dt, steps, message)
    if (allocated(message)) error stop message
    if (any(abs(real(phi32, real64) - phi_restored) > epsilon(dt))) error stop 'incorrect single output'

    phi32(2, 2) = ieee_value(0.0_real32, ieee_quiet_nan)
    call write_snapshot('valid.txt', phi32, dt, steps, message)
    call expect_error('non-finite temperature')
    phi_restored(2, 2) = 1.0e40_real64
    call write_snapshot('large.txt', phi_restored, dt, steps)
    call read_snapshot('large.txt', phi32, saved_dt, steps, message)
    call expect_error('outside real32 range at row 2')
    if (allocated(phi32)) error stop 'unexpected single field after failed read'

contains

    subroutine expect_error(fragment)
        character(*), intent(in) :: fragment

        if (.not. allocated(message)) error stop 'expected error: ' // fragment
        if (index(message, fragment) == 0) error stop message
    end subroutine expect_error
end program test_snapshot_io
