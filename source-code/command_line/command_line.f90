module command_line
    use iso_fortran_env, only: real64
    use simulation_config, only: simulation_parameters
    use arguments, only: next_option, integer_value, real_value, fail
    implicit none
    private
    public :: simulation_parameters, read_options, checkpoint_options

    type :: checkpoint_options
        character(:), allocatable :: restart, filename
        integer :: interval = 0
    end type checkpoint_options

contains

    subroutine read_options(params, output, tolerance, checkpoint)
        type(simulation_parameters), intent(out) :: params
        character(:), allocatable, intent(out) :: output
        real(real64), optional, intent(out) :: tolerance
        type(checkpoint_options), optional, intent(out) :: checkpoint
        logical :: grid_supplied
        character(:), allocatable :: option, value
        integer :: position
        real(real64) :: limit
        character(32) :: limit_text

        ! Only callers requesting a tolerance support early stopping.
        if (present(tolerance)) tolerance = 0.0_real64
        grid_supplied = .false.
        position = 1
        do while (position <= command_argument_count())
            call next_option(position, option, value, allow_tolerance=present(tolerance), &
                             allow_checkpoint=present(checkpoint))
            select case (option)
            case ('--restart', '--checkpoint', '--checkpoint-interval')
                if (.not. present(checkpoint)) call fail('Unknown option: ' // option)
                select case (option)
                case ('--restart')
                    checkpoint%restart = value
                case ('--checkpoint')
                    checkpoint%filename = value
                case ('--checkpoint-interval')
                    checkpoint%interval = integer_value(option, value)
                    if (checkpoint%interval <= 0) call fail('--checkpoint-interval must be positive')
                end select
            case ('--tolerance')
                if (.not. present(tolerance)) call fail('Unknown option: ' // option)
                tolerance = real_value(option, value)
                if (tolerance <= 0.0_real64) call fail('--tolerance must be positive')
            case ('--steps')
                params%steps = integer_value(option, value)
            case ('--nx')
                grid_supplied = .true.
                params%nx = integer_value(option, value)
            case ('--ny')
                grid_supplied = .true.
                params%ny = integer_value(option, value)
            case ('--dt')
                grid_supplied = .true.
                params%dt = real_value(option, value)
            case ('-o', '--output')
                output = value
            case default
                call fail('Unknown option: ' // option)
            end select
        end do

        if (params%steps < 0) call fail('--steps is required and must be non-negative')
        if (present(checkpoint)) then
            if (allocated(checkpoint%filename) .neqv. (checkpoint%interval > 0)) &
                call fail('Supply --checkpoint and --checkpoint-interval together')
            if (allocated(output) .and. allocated(checkpoint%filename)) then
                if (output == checkpoint%filename) call fail('--output and --checkpoint must be different')
            end if
            if (allocated(checkpoint%restart)) then
                if (grid_supplied) call fail('--restart replaces --nx, --ny and --dt')
                ! The snapshot reader validates the grid and time step.
                return
            end if
        end if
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
