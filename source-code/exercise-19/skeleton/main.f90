program material_properties
    use iso_fortran_env, only: wp => real64
    use arguments, only: argument, fail
    use snapshot_io, only: read_snapshot, write_snapshot
    implicit none

    ! TODO: Declare the dimensionless sensitivity beta as a named real(wp) constant.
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

    ! TODO: Evaluate the function at the highest temperature (a scalar).
    at_peak = 1.0_wp
    ! TODO: Use the same function on the whole field, including the edges.
    diffusivity_ratio(:, :) = 1.0_wp

    print '(a,g0)', 'at hottest point = ', at_peak
    print '(a,g0)', 'minimum = ', minval(diffusivity_ratio)
    print '(a,g0)', 'maximum = ', maxval(diffusivity_ratio)
    call write_snapshot(output, diffusivity_ratio, dt, steps)

contains

    ! TODO: Define an elemental function relative_diffusivity(temperature, sensitivity).
    ! Both arguments and the result are scalar real(wp) values.
end program material_properties
