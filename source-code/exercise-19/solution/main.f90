program material_properties
    use iso_fortran_env, only: wp => real64
    use arguments, only: argument, fail
    use snapshot_io, only: read_snapshot, write_snapshot
    implicit none

    real(wp), parameter :: beta = 0.1_wp
    real(wp), allocatable :: temperature(:, :), diffusivity_ratio(:, :)
    real(wp) :: dt, at_peak
    integer :: steps, status
    character(:), allocatable :: input, output
    character(256) :: detail

    if (command_argument_count() /= 2) call fail('Usage: ex19 TEMPERATURE_FILE DIFFUSIVITY_FILE')
    input = argument(1)
    output = argument(2)
    if (input == output) call fail('Use different input and output files')

    call read_snapshot(input, temperature, dt, steps)
    allocate(diffusivity_ratio, mold=temperature, stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate diffusivity grid: ' // trim(detail)

    at_peak = relative_diffusivity(maxval(temperature), beta)
    diffusivity_ratio(:, :) = relative_diffusivity(temperature, beta)

    print '(a,g0)', 'at hottest point = ', at_peak
    print '(a,g0)', 'minimum = ', minval(diffusivity_ratio)
    print '(a,g0)', 'maximum = ', maxval(diffusivity_ratio)
    call write_snapshot(output, diffusivity_ratio, dt, steps)

contains

    pure elemental function relative_diffusivity(temperature, sensitivity) result(value)
        real(wp), intent(in) :: temperature, sensitivity
        real(wp) :: value

        value = 1.0_wp + sensitivity * temperature
    end function relative_diffusivity
end program material_properties
