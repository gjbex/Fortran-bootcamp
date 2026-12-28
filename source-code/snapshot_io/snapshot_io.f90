module snapshot_io
    use ieee_arithmetic, only: ieee_is_finite
    use iso_fortran_env, only: real64, int64
    implicit none
    private
    public :: write_snapshot, read_snapshot

contains

    subroutine read_snapshot(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status

        open(newunit=unit, file=filename, status='old', action='read', iostat=status, iomsg=detail)
        if (status /= 0) then
            problem = 'open failed: ' // trim(detail)
        else
            call read_records(unit, field, dt, steps, problem)
            close(unit, iostat=status, iomsg=detail)
            if (status /= 0 .and. .not. allocated(problem)) problem = 'close failed: ' // trim(detail)
        end if
        if (.not. allocated(problem)) return
        if (allocated(field)) deallocate(field)
        problem = 'read_snapshot "' // trim(filename) // '": ' // problem
        if (.not. present(message)) error stop problem
        call move_alloc(problem, message)
    end subroutine read_snapshot

    subroutine read_records(unit, field, dt, steps, problem)
        integer, intent(in) :: unit
        real(real64), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, intent(out) :: problem
        character(:), allocatable :: line
        character(32) :: row
        integer :: nx, ny, j, status
        integer(int64) :: bytes

        call read_line(unit, line, status)
        problem = 'expected header # nx ny dt steps'
        if (status /= 0 .or. len(line) < 2) return
        if (line(1:2) /= '# ' .or. numeric_columns(line(2:)) /= 4) return
        read(line(2:), *, iostat=status) nx, ny, dt, steps
        if (status /= 0) return
        call validate_grid(nx, ny, dt, steps, problem)
        if (allocated(problem)) return

        ! Even a single digit per point must fit in the file.
        inquire(unit=unit, size=bytes, iostat=status)
        if (status /= 0) then
            problem = 'cannot determine file size'
            return
        end if
        if (int(nx, int64) * ny > bytes) then
            problem = 'file too small for declared grid'
            return
        end if
        allocate(field(nx, ny), stat=status)
        if (status /= 0) then
            problem = 'cannot allocate temperature field'
            return
        end if
        do j = 1, ny
            ! A list-directed read from the file could silently span two rows.
            call read_line(unit, line, status)
            if (status == 0 .and. numeric_columns(line) == nx) then
                read(line, *, iostat=status) field(:, j)
                if (status == 0) then
                    if (all(ieee_is_finite(field(:, j)))) cycle
                end if
            end if
            write(row, '(i0)') j
            problem = 'missing or invalid temperature row ' // trim(row)
            return
        end do
        do
            call read_line(unit, line, status)
            if (is_iostat_end(status)) exit
            if (status /= 0 .or. len_trim(line) /= 0) then
                problem = 'unexpected data after last row'
                return
            end if
        end do
    end subroutine read_records

    subroutine read_line(unit, line, status)
        integer, intent(in) :: unit
        character(:), allocatable, intent(out) :: line
        integer, intent(out) :: status
        character(8192) :: chunk
        integer :: n

        line = ''
        do
            read(unit, '(a)', advance='no', size=n, iostat=status) chunk
            if (n > 0) line = line // chunk(:n)
            if (status /= 0) exit
        end do
        if (is_iostat_eor(status)) status = 0
    end subroutine read_line

    integer function numeric_columns(line) result(columns)
        character(*), intent(in) :: line
        integer :: k
        logical :: in_number

        ! Exclude list-directed syntax such as nulls, repetition and '/'.
        columns = 0
        in_number = .false.
        do k = 1, len(line)
            select case (line(k:k))
            case (' ', achar(9))
                in_number = .false.
            case ('0':'9', '+', '-', '.', 'e', 'E')
                if (.not. in_number) columns = columns + 1
                in_number = .true.
            case default
                columns = -1
                return
            end select
        end do
    end function numeric_columns

    ! Supply an allocatable message to handle errors in the caller.
    ! It is unallocated on success. Otherwise the default is to stop.
    subroutine write_snapshot(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), intent(in) :: field(:, :), dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message
        character(:), allocatable :: problem
        character(512) :: detail
        integer :: unit, status

        ! Check the Python snapshot contract before replacing an existing file.
        call validate_snapshot(filename, field, dt, steps, problem)
        if (.not. allocated(problem)) then
            open(newunit=unit, file=filename, status='replace', action='write', iostat=status, iomsg=detail)
            if (status /= 0) then
                problem = 'open failed: ' // trim(detail)
            else
                call write_records(unit, field, dt, steps, problem)
                ! Always close an opened unit and preserve the original error.
                close(unit, iostat=status, iomsg=detail)
                if (status /= 0 .and. .not. allocated(problem)) problem = 'close failed: ' // trim(detail)
            end if
        end if

        if (.not. allocated(problem)) return
        problem = 'write_snapshot "' // trim(filename) // '": ' // problem
        if (.not. present(message)) error stop problem
        call move_alloc(problem, message)
    end subroutine write_snapshot

    subroutine validate_snapshot(filename, field, dt, steps, problem)
        character(*), intent(in) :: filename
        real(real64), intent(in) :: field(:, :), dt
        integer, intent(in) :: steps
        character(:), allocatable, intent(out) :: problem
        if (len_trim(filename) == 0) then
            problem = 'empty filename'
            return
        end if
        call validate_grid(size(field, 1), size(field, 2), dt, steps, problem)
        if (allocated(problem)) return
        if (.not. all(ieee_is_finite(field))) problem = 'non-finite temperature'
    end subroutine validate_snapshot

    subroutine validate_grid(nx, ny, dt, steps, problem)
        integer, intent(in) :: nx, ny, steps
        real(real64), intent(in) :: dt
        character(:), allocatable, intent(out) :: problem
        real(real64) :: max_dt

        if (nx < 3 .or. ny < 3) then
            problem = 'each axis needs at least three points'
        else if (steps < 0) then
            problem = 'negative step count'
        else if (.not. ieee_is_finite(dt)) then
            problem = 'non-finite time step'
        else
            max_dt = 0.5_real64 / (real(nx - 1, real64)**2 + real(ny - 1, real64)**2)
            if (dt <= 0.0_real64 .or. dt > max_dt) then
                problem = 'time step must be positive and satisfy the stability limit'
            end if
        end if

    end subroutine validate_grid

    subroutine write_records(unit, field, dt, steps, problem)
        integer, intent(in) :: unit, steps
        real(real64), intent(in) :: field(:, :), dt
        character(:), allocatable, intent(out) :: problem
        character(512) :: detail
        character(32) :: row
        integer :: j, status

        write(unit, '(a, 2(1x,i0), 1x,es25.16e3, 1x,i0)', iostat=status, iomsg=detail) &
            '#', size(field, 1), size(field, 2), dt, steps
        if (status /= 0) then
            problem = 'header write failed: ' // trim(detail)
            return
        end if

        do j = 1, size(field, 2)
            write(unit, '(*(es25.16e3,1x))', iostat=status, iomsg=detail) field(:, j)
            if (status /= 0) then
                write(row, '(i0)') j
                problem = 'write failed at row ' // trim(row) // ': ' // trim(detail)
                return
            end if
        end do
        flush(unit, iostat=status, iomsg=detail)
        if (status /= 0) problem = 'flush failed: ' // trim(detail)
    end subroutine write_records

end module snapshot_io
