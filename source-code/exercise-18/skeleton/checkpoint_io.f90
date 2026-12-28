module checkpoint_io
    use iso_fortran_env, only: real32, real64, int32, int64, file_storage_size
    use ieee_arithmetic, only: ieee_is_finite
    use snapshot_records, only: validate_grid
    implicit none
    private
    public :: read_checkpoint, write_checkpoint

    character(8), parameter :: magic = 'HEAT2DCK'
    integer(int32), parameter :: version = 1

    interface write_checkpoint
        module procedure write_checkpoint_32, write_checkpoint_64
    end interface
    interface read_checkpoint
        module procedure read_checkpoint_32, read_checkpoint_64
    end interface

contains

    subroutine start_write(filename, unit, bits, nx, ny, dt, steps, problem)
        character(*), intent(in) :: filename
        integer, intent(out) :: unit
        integer, intent(in) :: bits, nx, ny, steps
        real(real64), intent(in) :: dt
        character(:), allocatable, intent(out) :: problem
        integer :: status
        character(512) :: detail

        unit = 0
        call validate_grid(nx, ny, dt, steps, problem)
        if (allocated(problem)) return
        if (max(nx, ny, steps) > huge(0_int32)) then
            problem = 'metadata exceeds 32-bit integer range'
            return
        end if

        ! TODO: Select unformatted stream access.
        open(newunit=unit, file=filename, status='replace', action='write', &
             iostat=status, iomsg=detail)
        if (status /= 0) then
            problem = 'open failed: ' // trim(detail)
            return
        end if

        ! TODO: Write the header in the documented order with explicit integer kinds.
        error stop 'Implement header write'
        if (status /= 0) problem = 'header write failed: ' // trim(detail)
    end subroutine start_write

    subroutine start_read(filename, unit, bits, nx, ny, dt, steps, problem)
        character(*), intent(in) :: filename
        integer, intent(out) :: unit, nx, ny, steps
        integer, intent(in) :: bits
        real(real64), intent(out) :: dt
        character(:), allocatable, intent(out) :: problem
        character(len(magic)) :: signature
        integer(int32) :: revision, width, columns, rows, count
        integer(int64) :: length, position, remaining, point_size
        integer :: status
        character(512) :: detail

        unit = 0
        ! TODO: Select unformatted stream access.
        open(newunit=unit, file=filename, status='old', action='read', &
             iostat=status, iomsg=detail)
        if (status /= 0) then
            problem = 'open failed: ' // trim(detail)
            return
        end if

        ! TODO: Read the header in the same order.
        error stop 'Implement header read'
        if (status /= 0) then
            problem = 'header read failed: ' // trim(detail)
        else if (signature /= magic) then
            problem = 'not a binary heat checkpoint'
        else if (revision /= version) then
            problem = 'unsupported checkpoint version or byte order'
        else if (width /= bits) then
            problem = 'checkpoint precision does not match executable'
        end if
        if (allocated(problem)) return
        nx = columns
        ny = rows
        steps = count
        call validate_grid(nx, ny, dt, steps, problem)
        if (allocated(problem)) return

        ! POS is one-based. Divide before comparing to avoid overflow on corrupt headers.
        inquire(unit=unit, size=length, pos=position, iostat=status, iomsg=detail)
        if (status /= 0) then
            problem = 'cannot determine checkpoint length: ' // trim(detail)
            return
        end if
        remaining = length - (position - 1)
        point_size = bits / file_storage_size
        if (remaining / point_size /= int(nx, int64) * ny .or. mod(remaining, point_size) /= 0) &
            problem = 'checkpoint length does not match grid'
    end subroutine start_read

    subroutine finish(unit, filename, problem, message)
        integer, intent(in) :: unit
        character(*), intent(in) :: filename
        character(:), allocatable, intent(inout) :: problem
        character(:), allocatable, optional, intent(out) :: message
        integer :: status
        character(512) :: detail

        ! NEWUNIT returns a negative number. Zero means that no file was opened.
        if (unit < 0) then
            close(unit, iostat=status, iomsg=detail)
            if (status /= 0 .and. .not. allocated(problem)) problem = 'close failed: ' // trim(detail)
        end if
        if (allocated(problem)) call report_problem(filename, problem, message)
    end subroutine finish

    subroutine report_problem(filename, problem, message)
        character(*), intent(in) :: filename, problem
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: diagnostic

        diagnostic = 'checkpoint "' // trim(filename) // '": ' // problem
        if (.not. present(message)) error stop diagnostic
        message = diagnostic
    end subroutine report_problem

    subroutine write_checkpoint_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), intent(in) :: field(:, :)
        real(real64), intent(in) :: dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status

        ! Validate before replacing the previous checkpoint.
        if (.not. all(ieee_is_finite(field))) then
            call report_problem(filename, 'non-finite temperature', message)
            return
        end if
        call start_write(filename, unit, 64, size(field, 1), size(field, 2), dt, steps, problem)
        if (.not. allocated(problem)) then
            ! TODO: Transfer the entire field in a single statement.
            error stop 'Implement field write'
            if (status /= 0) problem = 'field write failed: ' // trim(detail)
        end if
        call finish(unit, filename, problem, message)
    end subroutine write_checkpoint_64

    subroutine read_checkpoint_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status, nx, ny

        call start_read(filename, unit, 64, nx, ny, dt, steps, problem)
        if (.not. allocated(problem)) then
            allocate(field(nx, ny), stat=status, errmsg=detail)
            if (status /= 0) problem = 'allocation failed: ' // trim(detail)
        end if
        if (.not. allocated(problem)) then
            ! TODO: Transfer the entire field in a single statement.
            error stop 'Implement field read'
            if (status /= 0) problem = 'field read failed: ' // trim(detail)
        end if
        if (.not. allocated(problem)) then
            if (.not. all(ieee_is_finite(field))) problem = 'non-finite temperature'
        end if
        call finish(unit, filename, problem, message)
        if (allocated(problem) .and. allocated(field)) deallocate(field)
    end subroutine read_checkpoint_64

    subroutine write_checkpoint_32(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real32), intent(in) :: field(:, :)
        real(real64), intent(in) :: dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status

        ! Validate before replacing the previous checkpoint.
        if (.not. all(ieee_is_finite(field))) then
            call report_problem(filename, 'non-finite temperature', message)
            return
        end if
        call start_write(filename, unit, 32, size(field, 1), size(field, 2), dt, steps, problem)
        if (.not. allocated(problem)) then
            ! TODO: Transfer the entire field in a single statement.
            error stop 'Implement field write'
            if (status /= 0) problem = 'field write failed: ' // trim(detail)
        end if
        call finish(unit, filename, problem, message)
    end subroutine write_checkpoint_32

    subroutine read_checkpoint_32(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real32), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status, nx, ny

        call start_read(filename, unit, 32, nx, ny, dt, steps, problem)
        if (.not. allocated(problem)) then
            allocate(field(nx, ny), stat=status, errmsg=detail)
            if (status /= 0) problem = 'allocation failed: ' // trim(detail)
        end if
        if (.not. allocated(problem)) then
            ! TODO: Transfer the entire field in a single statement.
            error stop 'Implement field read'
            if (status /= 0) problem = 'field read failed: ' // trim(detail)
        end if
        if (.not. allocated(problem)) then
            if (.not. all(ieee_is_finite(field))) problem = 'non-finite temperature'
        end if
        call finish(unit, filename, problem, message)
        if (allocated(problem) .and. allocated(field)) deallocate(field)
    end subroutine read_checkpoint_32

end module checkpoint_io
