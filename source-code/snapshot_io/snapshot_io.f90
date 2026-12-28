module snapshot_io
    use ieee_arithmetic, only: ieee_is_finite
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: write_snapshot

contains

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
        integer :: nx, ny
        real(real64) :: max_dt

        nx = size(field, 1)
        ny = size(field, 2)
        if (len_trim(filename) == 0) then
            problem = 'empty filename'
        else if (nx < 3 .or. ny < 3) then
            problem = 'each axis needs at least three points'
        else if (steps < 0) then
            problem = 'negative step count'
        else if (.not. ieee_is_finite(dt)) then
            problem = 'non-finite time step'
        else
            max_dt = 0.5_real64 / (real(nx - 1, real64)**2 + real(ny - 1, real64)**2)
            if (dt <= 0.0_real64 .or. dt > max_dt) then
                problem = 'time step must be positive and satisfy the stability limit'
            else if (.not. all(ieee_is_finite(field))) then
                problem = 'non-finite temperature'
            end if
        end if

    end subroutine validate_snapshot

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
