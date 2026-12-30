module command_line
    use iso_fortran_env, only: real64
    use simulation_config, only: simulation_parameters
    use arguments, only: next_option, integer_value, real_value, fail, options_ok, options_help, options_error
    implicit none
    private
    public :: simulation_parameters, read_options, checkpoint_options

    public :: options_ok, options_help, options_error

    type :: checkpoint_options
        character(:), allocatable :: restart, filename
        integer :: interval = 0
    end type checkpoint_options

contains

    subroutine read_options(params, output, tolerance, checkpoint, status)
        type(simulation_parameters), intent(out) :: params
        character(:), allocatable, optional, intent(out) :: output
        real(real64), optional, intent(out) :: tolerance
        type(checkpoint_options), optional, intent(out) :: checkpoint
        integer, optional, intent(out) :: status
        integer :: outcome

        call parse_options(params, output, tolerance, checkpoint, outcome)
        if (present(status)) then
            status = outcome
        else if (outcome == options_help) then
            stop, quiet=.true.
        else if (outcome == options_error) then
            stop 2, quiet=.true.
        end if
    end subroutine read_options

    subroutine parse_options(params, output, tolerance, checkpoint, outcome)
        type(simulation_parameters), intent(out) :: params
        character(:), allocatable, optional, intent(out) :: output
        real(real64), optional, intent(out) :: tolerance
        type(checkpoint_options), optional, intent(out) :: checkpoint
        integer, intent(out) :: outcome
        logical :: grid_supplied
        character(:), allocatable :: option, value
        integer :: position
        real(real64) :: limit
        character(32) :: limit_text

        ! Only callers requesting a tolerance support early stopping.
        if (present(tolerance)) tolerance = 0.0_real64
        outcome = options_ok
        grid_supplied = .false.
        position = 1
        do while (position <= command_argument_count())
            call next_option(position, option, value, allow_tolerance=present(tolerance), &
                             allow_checkpoint=present(checkpoint), outcome=outcome, allow_output=present(output))
            if (outcome /= options_ok) return
            select case (option)
            case ('--restart', '--checkpoint', '--checkpoint-interval')
                if (.not. present(checkpoint)) then
                    call fail('Unknown option: ' // option, outcome)
                    return
                end if
                select case (option)
                case ('--restart')
                    checkpoint%restart = value
                case ('--checkpoint')
                    checkpoint%filename = value
                case ('--checkpoint-interval')
                    checkpoint%interval = integer_value(option, value, outcome)
                    if (outcome /= options_ok) return
                    if (checkpoint%interval <= 0) then
                        call fail('--checkpoint-interval must be positive', outcome)
                        return
                    end if
                end select
            case ('--tolerance')
                if (.not. present(tolerance)) then
                    call fail('Unknown option: ' // option, outcome)
                    return
                end if
                tolerance = real_value(option, value, outcome)
                if (outcome /= options_ok) return
                if (tolerance <= 0.0_real64) then
                    call fail('--tolerance must be positive', outcome)
                    return
                end if
            case ('--steps')
                params%steps = integer_value(option, value, outcome)
                if (outcome /= options_ok) return
            case ('--nx')
                grid_supplied = .true.
                params%nx = integer_value(option, value, outcome)
                if (outcome /= options_ok) return
            case ('--ny')
                grid_supplied = .true.
                params%ny = integer_value(option, value, outcome)
                if (outcome /= options_ok) return
            case ('--dt')
                grid_supplied = .true.
                params%dt = real_value(option, value, outcome)
                if (outcome /= options_ok) return
            case ('-o', '--output')
                if (.not. present(output)) then
                    call fail('Unknown option: ' // option, outcome)
                    return
                end if
                output = value
            case default
                call fail('Unknown option: ' // option, outcome)
                return
            end select
        end do

        if (params%steps < 0) then
            call fail('--steps is required and must be non-negative', outcome)
            return
        end if
        if (present(checkpoint)) then
            if (allocated(checkpoint%filename) .neqv. (checkpoint%interval > 0)) then
                call fail('Supply --checkpoint and --checkpoint-interval together', outcome)
                return
            end if
            if (present(output) .and. allocated(checkpoint%filename)) then
                if (allocated(output)) then
                    if (output == checkpoint%filename) then
                        call fail('--output and --checkpoint must be different', outcome)
                        return
                    end if
                end if
            end if
            if (allocated(checkpoint%restart)) then
                if (grid_supplied) then
                    call fail('--restart replaces --nx, --ny and --dt', outcome)
                    return
                end if
                ! The snapshot reader validates the grid and time step.
                return
            end if
        end if
        if (params%nx < 3) then
            call fail('--nx is required and must be at least 3', outcome)
            return
        end if
        if (params%ny < 3) then
            call fail('--ny is required and must be at least 3', outcome)
            return
        end if
        if (params%dt <= 0.0_real64) then
            call fail('--dt is required and must be positive', outcome)
            return
        end if

        ! Convert before squaring to avoid overflow in integer arithmetic.
        limit = 0.5_real64 / (real(params%nx - 1, real64)**2 + real(params%ny - 1, real64)**2)
        if (params%dt > limit) then
            write(limit_text, '(g0)') limit
            call fail('Unstable --dt for this grid. Maximum is ' // trim(limit_text), outcome)
        end if
    end subroutine parse_options

end module command_line
