module search
    use iso_fortran_env, only: real64
    use omp_lib, only: omp_get_num_threads
    use model
    implicit none (type, external)
    private
    public :: locate

contains

    subroutine locate(method, n, observed, results)
        character(*), intent(in) :: method
        integer, intent(in) :: n
        real(real64), intent(in) :: observed(sensors,times)
        type(trial), intent(out) :: results(candidates)
        integer :: k

        select case (method)
        case ('serial', 'rows')
            do k = 1, candidates
                call evaluate(n, k, observed, method == 'rows', results(k))
            end do
        case ('cases', 'nested')
            ! TODO 1: Divide candidates statically. Give each iteration one results(k).
            ! TODO 4: Reuse this team for the nested strategy. Check both team sizes.
            do k = 1, candidates
                call evaluate(n, k, observed, method == 'nested', results(k))
            end do
        case ('tasks')
            ! TODO 3: One thread creates one task per candidate. Capture k at creation.
            ! Finish the tasks before returning to the driver's minimum search.
            do k = 1, candidates
                call evaluate(n, k, observed, .false., results(k))
            end do
        case default
            error stop 'Choose serial, rows, cases, tasks or nested'
        end select
    end subroutine

    subroutine evaluate(n, k, observed, share_rows, result)
        integer, intent(in) :: n, k
        real(real64), intent(in) :: observed(sensors,times)
        logical, intent(in) :: share_rows
        type(trial), intent(out) :: result
        real(real64), allocatable :: phi_old(:, :), phi(:, :)
        integer :: bounds(4), pairs, m, step, j

        result%case_threads = omp_get_num_threads()
        result%row_threads = 1
        call setup(n, k, phi_old, phi, bounds)
        ! All supported grids have an even number of steps between observations.
        pairs = ((n-1)/16)**2 / 2
        if (share_rows) then
            ! TODO 2: Start a persistent team here, sharing this candidate's two arrays.
            ! Record its size once. Distribute each row loop with a barrier after it.
            ! Sample exactly once per measurement and end the team before else.
            result%row_threads = omp_get_num_threads()
            do m = 1, times
                do step = 1, pairs
                    do j = 2, n-1
                        call advance_row(n, j, bounds, phi_old, phi)
                    end do
                    do j = 2, n-1
                        call advance_row(n, j, bounds, phi, phi_old)
                    end do
                end do
                result%prediction(:,m) = sample(n, phi_old)
            end do
        else
            do m = 1, times
                do step = 1, pairs
                    do j = 2, n-1
                        call advance_row(n, j, bounds, phi_old, phi)
                    end do
                    do j = 2, n-1
                        call advance_row(n, j, bounds, phi, phi_old)
                    end do
                end do
                result%prediction(:,m) = sample(n, phi_old)
            end do
        end if
        result%error = sum((result%prediction - observed)**2)
    end subroutine
end module search
