! Low-level helpers exposed separately for the command-line exercises.
module arguments
    use iso_fortran_env, only: real64, error_unit
    use ieee_arithmetic, only: ieee_is_finite
    use ieee_exceptions, only: ieee_status_type, ieee_get_status, ieee_set_status, &
        ieee_set_halting_mode, ieee_overflow, ieee_support_halting
    implicit none
    private
    public :: argument, next_option, integer_value, real_value, fail

contains

    subroutine fail(message)
        character(*), intent(in) :: message

        write(error_unit, '(a)') 'Error: ' // message
        stop 2, quiet=.true.
    end subroutine fail

    function argument(position) result(text)
        integer, intent(in) :: position
        character(:), allocatable :: text
        integer :: length, status

        call get_command_argument(position, length=length, status=status)
        if (status /= 0) call fail('Cannot determine argument length')
        allocate(character(length) :: text)
        call get_command_argument(position, value=text, status=status)
        if (status /= 0) call fail('Cannot read argument')
    end function argument

    subroutine next_option(position, option, value, allow_tolerance, allow_checkpoint)
        integer, intent(inout) :: position
        character(:), allocatable, intent(out) :: option, value
        logical, optional, intent(in) :: allow_tolerance, allow_checkpoint
        integer :: separator
        character(:), allocatable :: usage
        logical :: show_tolerance, show_checkpoint

        option = argument(position)
        position = position + 1
        if (option == '-h' .or. option == '--help') then
            show_checkpoint = .false.
            if (present(allow_checkpoint)) show_checkpoint = allow_checkpoint
            usage = 'Usage: ' // argument(0)
            if (show_checkpoint) then
                usage = usage // ' (--nx NX --ny NY --dt DT | --restart FILE)'
            else
                usage = usage // ' --nx NX --ny NY --dt DT'
            end if
            usage = usage // ' --steps N [-o FILE]'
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
            print '(a)', '  -o, --output Save the final snapshot to FILE (optional)'
            stop, quiet=.true.
        end if

        separator = index(option, '=')
        if (separator > 0) then
            value = option(separator+1:)
            option = option(:separator-1)
        else
            if (position > command_argument_count()) call fail('Missing value for ' // option)
            value = argument(position)
            position = position + 1
            if (index(value, '--') == 1 .or. value == '-o') call fail('Missing value for ' // option)
        end if
        if (len_trim(value) == 0) call fail('Empty value for ' // option)
    end subroutine next_option

    integer function integer_value(option, text) result(value)
        character(*), intent(in) :: option, text
        integer :: status

        ! List-directed input alone also accepts lists and null values.
        if (verify(text, '0123456789+-') /= 0) call fail('Expected an integer for ' // option)
        read(text, *, iostat=status) value
        if (status /= 0) call fail('Invalid integer for ' // option // ': ' // text)
    end function integer_value

    real(real64) function real_value(option, text) result(value)
        character(*), intent(in) :: option, text
        integer :: status, k
        type(ieee_status_type) :: saved

        if (verify(text, '0123456789+-.eE') /= 0) call fail('Expected a decimal number for ' // option)
        ! Require an explicit exponent marker, as in Python's 1e-4.
        do k = 2, len(text)
            if (index('+-', text(k:k)) > 0 .and. index('eE', text(k-1:k-1)) == 0) &
                call fail('Invalid exponent for ' // option)
        end do
        ! A large exponent can trigger a debug-build trap during conversion.
        call ieee_get_status(saved)
        if (ieee_support_halting(ieee_overflow)) call ieee_set_halting_mode(ieee_overflow, .false.)
        read(text, *, iostat=status) value
        call ieee_set_status(saved)
        if (status /= 0) call fail('Invalid number for ' // option // ': ' // text)
        if (.not. ieee_is_finite(value)) call fail('Expected a finite value for ' // option)
    end function real_value

end module arguments
