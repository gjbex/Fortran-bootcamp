! Low-level helpers exposed separately for the command-line exercises.
module arguments
    use iso_fortran_env, only: real64, error_unit
    use ieee_arithmetic, only: ieee_is_finite
    use ieee_exceptions, only: ieee_status_type, ieee_get_status, ieee_set_status, &
        ieee_set_halting_mode, ieee_overflow, ieee_support_halting
    implicit none
    private
    public :: argument, next_option, integer_value, real_value, fail

    integer, parameter, public :: options_ok = 0, options_help = 1, options_error = 2

contains

    subroutine fail(message, outcome)
        character(*), intent(in) :: message
        integer, optional, intent(out) :: outcome

        write(error_unit, '(a)') 'Error: ' // message
        if (present(outcome)) then
            outcome = options_error
        else
            stop 2, quiet=.true.
        end if
    end subroutine fail

    function argument(position, outcome) result(text)
        integer, intent(in) :: position
        character(:), allocatable :: text
        integer :: length, status
        integer, optional, intent(out) :: outcome

        if (present(outcome)) outcome = options_ok
        call get_command_argument(position, length=length, status=status)
        if (status /= 0) then
            call fail('Cannot determine argument length', outcome)
            text = ''
            return
        end if
        allocate(character(length) :: text)
        call get_command_argument(position, value=text, status=status)
        if (status /= 0) then
            call fail('Cannot read argument', outcome)
            text = ''
            return
        end if
    end function argument

    subroutine next_option(position, option, value, allow_tolerance, allow_checkpoint, outcome, allow_output)
        integer, intent(inout) :: position
        character(:), allocatable, intent(out) :: option, value
        logical, optional, intent(in) :: allow_tolerance, allow_checkpoint
        logical, optional, intent(in) :: allow_output
        integer :: separator
        character(:), allocatable :: usage
        logical :: show_tolerance, show_checkpoint, show_output
        integer, optional, intent(out) :: outcome

        if (present(outcome)) outcome = options_ok
        option = argument(position, outcome)
        if (present(outcome)) then
            if (outcome /= options_ok) return
        end if
        position = position + 1
        if (option == '-h' .or. option == '--help') then
            show_checkpoint = .false.
            if (present(allow_checkpoint)) show_checkpoint = allow_checkpoint
            usage = argument(0, outcome)
            if (present(outcome)) then
                if (outcome /= options_ok) return
            end if
            usage = 'Usage: ' // usage
            if (show_checkpoint) then
                usage = usage // ' (--nx NX --ny NY --dt DT | --restart FILE)'
            else
                usage = usage // ' --nx NX --ny NY --dt DT'
            end if
            usage = usage // ' --steps N'
            show_output = .true.
            if (present(allow_output)) show_output = allow_output
            if (show_output) usage = usage // ' [-o FILE]'
            show_tolerance = .false.
            if (present(allow_tolerance)) show_tolerance = allow_tolerance
            if (show_tolerance) usage = usage // ' [--tolerance RATE]'
            if (show_checkpoint) usage = usage // ' [--checkpoint FILE --checkpoint-interval K]'
            print '(a)', usage
            print '(a)', '  --nx, --ny   Grid points including edges (at least 3 per axis)'
            print '(a)', '  --dt         Positive time step within the stability limit'
            if (show_checkpoint) then
                print '(a)', '  --restart FILE  Restore the grid, time step and completed count from FILE'
                print '(a)', '  --checkpoint FILE --checkpoint-interval K  Save every K completed updates (K > 0)'
                print '(a)', '  --steps      Total target including updates already completed'
            else if (show_tolerance) then
                print '(a)', '  --steps      Maximum updates (0 for the initial field)'
            else
                print '(a)', '  --steps      Number of updates (0 for the initial field)'
            end if
            if (show_tolerance) print '(a)', '  --tolerance  Stop when the maximum absolute rate is at most RATE (> 0)'
            if (show_output) print '(a)', '  -o, --output Save the final snapshot to FILE (optional)'
            if (present(outcome)) then
                outcome = options_help
                return
            end if
            stop, quiet=.true.
        end if

        separator = index(option, '=')
        if (separator > 0) then
            value = option(separator+1:)
            option = option(:separator-1)
        else
            if (position > command_argument_count()) then
                call fail('Missing value for ' // option, outcome)
                return
            end if
            value = argument(position, outcome)
            if (present(outcome)) then
                if (outcome /= options_ok) return
            end if
            position = position + 1
            if (index(value, '--') == 1 .or. value == '-o') then
                call fail('Missing value for ' // option, outcome)
                return
            end if
        end if
        if (len_trim(value) == 0) then
            call fail('Empty value for ' // option, outcome)
            return
        end if
    end subroutine next_option

    integer function integer_value(option, text, outcome) result(value)
        character(*), intent(in) :: option, text
        integer :: status
        integer, optional, intent(out) :: outcome

        if (present(outcome)) outcome = options_ok
        ! List-directed input alone also accepts lists and null values.
        if (verify(text, '0123456789+-') /= 0) then
            call fail('Expected an integer for ' // option, outcome)
            value = 0
            return
        end if
        read(text, *, iostat=status) value
        if (status /= 0) then
            call fail('Invalid integer for ' // option // ': ' // text, outcome)
            value = 0
            return
        end if
    end function integer_value

    real(real64) function real_value(option, text, outcome) result(value)
        character(*), intent(in) :: option, text
        integer :: status, k
        type(ieee_status_type) :: saved
        integer, optional, intent(out) :: outcome

        if (present(outcome)) outcome = options_ok
        if (verify(text, '0123456789+-.eE') /= 0) then
            call fail('Expected a decimal number for ' // option, outcome)
            value = 0.0_real64
            return
        end if
        ! Require an explicit exponent marker, as in Python's 1e-4.
        do k = 2, len(text)
            if (index('+-', text(k:k)) > 0 .and. index('eE', text(k-1:k-1)) == 0) then
                call fail('Invalid exponent for ' // option, outcome)
                value = 0.0_real64
                return
            end if
        end do
        ! A large exponent can trigger a debug-build trap during conversion.
        call ieee_get_status(saved)
        if (ieee_support_halting(ieee_overflow)) call ieee_set_halting_mode(ieee_overflow, .false.)
        read(text, *, iostat=status) value
        call ieee_set_status(saved)
        if (status /= 0) then
            call fail('Invalid number for ' // option // ': ' // text, outcome)
            value = 0.0_real64
            return
        end if
        if (.not. ieee_is_finite(value)) then
            call fail('Expected a finite value for ' // option, outcome)
            value = 0.0_real64
            return
        end if
    end function real_value

end module arguments
