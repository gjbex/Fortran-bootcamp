module command_line
    use iso_fortran_env, only: real64
    use simulation_config, only: simulation_parameters
    use arguments, only: next_option, integer_value, real_value, fail
    implicit none
    private
    public :: simulation_parameters, read_options

contains

    subroutine read_options(params, output, tolerance)
        type(simulation_parameters), intent(out) :: params
        character(:), allocatable, intent(out) :: output
        real(real64), optional, intent(out) :: tolerance
        character(:), allocatable :: option, value
        integer :: position
        real(real64) :: limit
        character(32) :: limit_text

        ! Only callers requesting a tolerance support early stopping.
        if (present(tolerance)) tolerance = 0.0_real64
        position = 1
        do while (position <= command_argument_count())
            call next_option(position, option, value, allow_tolerance=present(tolerance))
            select case (option)
            case ('--tolerance')
                if (.not. present(tolerance)) call fail('Unknown option: ' // option)
                tolerance = real_value(option, value)
                if (tolerance <= 0.0_real64) call fail('--tolerance must be positive')
            case ('--steps')
                params%steps = integer_value(option, value)
            case ('--nx')
                params%nx = integer_value(option, value)
            case ('--ny')
                params%ny = integer_value(option, value)
            case ('--dt')
                params%dt = real_value(option, value)
            case ('-o', '--output')
                output = value
            case default
                call fail('Unknown option: ' // option)
            end select
        end do

        if (params%steps < 0) call fail('--steps is required and must be non-negative')
        if (params%nx < 3) call fail('--nx is required and must be at least 3')
        if (params%ny < 3) call fail('--ny is required and must be at least 3')
        if (params%dt <= 0.0_real64) call fail('--dt is required and must be positive')

        ! Convert before squaring to avoid overflow in integer arithmetic.
        limit = 0.5_real64 / (real(params%nx - 1, real64)**2 + real(params%ny - 1, real64)**2)
        if (params%dt > limit) then
            write(limit_text, '(g0)') limit
            call fail('Unstable --dt for this grid. Maximum is ' // trim(limit_text))
        end if
    end subroutine read_options

end module command_line
