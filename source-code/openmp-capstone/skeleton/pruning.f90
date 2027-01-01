module pruning
    use iso_fortran_env, only: real64
    use ieee_arithmetic, only: ieee_value, ieee_quiet_nan
    use omp_lib
    use model
    implicit none (type, external)
    private
    public :: locate_pruned

contains

    subroutine locate_pruned(policy, mode, order, n, observed, results)
        character(*), intent(in) :: policy, mode, order
        integer, intent(in) :: n
        real(real64), intent(in) :: observed(sensors,times)
        type(trial), intent(out) :: results(candidates)
        integer :: sequence(candidates), first, i, k
        real(real64) :: best
        logical :: prune, update

        call candidate_order(order, sequence)
        select case (policy)
        case ('static')
            call omp_set_schedule(omp_sched_static, 0)
        case ('cyclic')
            call omp_set_schedule(omp_sched_static, 1)
        case ('dynamic')
            call omp_set_schedule(omp_sched_dynamic, 1)
        case ('guided')
            call omp_set_schedule(omp_sched_guided, 1)
        case ('tasks')
            ! Explicit tasks ignore the loop schedule.
        case default
            error stop 'Choose static, cyclic, dynamic, guided or tasks'
        end select
        if (mode /= 'off' .and. mode /= 'fixed' .and. mode /= 'shared') error stop 'Choose off, fixed or shared'
        prune = mode /= 'off'
        update = mode == 'shared'
        best = huge(best)
        first = 1
        ! TODO 1: For fixed and shared, simulate sequence(1) to completion here.
        ! Use its error as best and skip the seed in the parallel work.

        ! Compare the four runtime schedules with explicit tasks from stage one.
        !$omp parallel default(none) private(i,k) shared(policy,sequence,first,n,observed,prune,update,best,results)
        if (policy == 'tasks') then
            !$omp single
            do i = first, candidates
                k = sequence(i)
                !$omp task default(none) firstprivate(k) shared(n,observed,prune,update,best,results)
                call simulate(k, n, observed, prune, update, best, results(k))
                !$omp end task
            end do
            !$omp taskwait
            !$omp end single
        else
            !$omp do schedule(runtime)
            do i = first, candidates
                k = sequence(i)
                call simulate(k, n, observed, prune, update, best, results(k))
            end do
            !$omp end do
        end if
        !$omp end parallel
    end subroutine

    subroutine simulate(k, n, observed, prune, update, best, result)
        integer, intent(in) :: k, n
        real(real64), intent(in) :: observed(sensors,times)
        logical, intent(in) :: prune, update
        real(real64), intent(inout) :: best
        type(trial), intent(out) :: result
        real(real64), allocatable :: phi_old(:,:), phi(:,:)
        real(real64) :: bound
        integer :: bounds(4), step, j, m

        result%case_threads = omp_get_num_threads()
        result%worker = omp_get_thread_num()
        result%prediction = ieee_value(0.0_real64, ieee_quiet_nan)
        result%error = 0.0_real64
        call setup(n, k, phi_old, phi, bounds)
        do m = 1, times
            do step = 1, ((n-1)/16)**2 / 2
                do j = 2, n-1
                    call advance_row(n, j, bounds, phi_old, phi)
                end do
                do j = 2, n-1
                    call advance_row(n, j, bounds, phi, phi_old)
                end do
            end do
            result%prediction(:,m) = sample(n, phi_old)
            result%intervals = m
            result%error = result%error + sum((result%prediction(:,m) - observed(:,m))**2)
            if (prune .and. m < times) then
                ! This placeholder disables pruning until you supply a bound.
                bound = huge(best)
                if (update) then
                    ! TODO 3: Read the current best atomically into bound.
                else
                    ! TODO 2: Read the fixed seed score into bound.
                end if
                if (result%error > bound) return
            end if
        end do
        if (update) then
            ! TODO 4: Only completed trials can lower the shared best. Use an atomic minimum.
        end if
    end subroutine
end module pruning
