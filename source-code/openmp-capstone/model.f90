module model
    use iso_fortran_env, only: real64
    use heat_equation, only: initialise_temperature
    implicit none (type, external)
    private
    public :: trial, setup, advance_row, sample, centre, sensors, times, candidates
    public :: candidate_order

    integer, parameter :: sensors = 6, times = 4, candidates = 9 * 7
    ! All positions are in sixteenths of the side length.
    integer, parameter :: sx(sensors) = [4, 4, 9, 11, 11, 7], sy(sensors) = [6, 12, 14, 11, 5, 3]
    real(real64), parameter :: hot = 1.5_real64

    type :: trial
        real(real64) :: prediction(sensors, times), error
        integer :: row_threads, case_threads
        integer :: intervals = times, worker = 0
    end type

contains

    subroutine candidate_order(order, sequence)
        use iso_fortran_env, only: int64
        character(*), intent(in) :: order
        integer, intent(out) :: sequence(candidates)
        integer :: i, j, tmp
        integer(int64) :: state

        sequence = [(i, i=1,candidates)]
        select case (order)
        case ('natural')
            return
        case ('centre')
            sequence(1:32) = [32, (i, i=1,31)]
        case ('random')
            ! Reproducible Fisher-Yates shuffle, independent of compiler and thread count.
            state = 35
            do i = candidates, 2, -1
                state = mod(16807_int64 * state, 2147483647_int64)
                j = 1 + int(mod(state, int(i,int64)))
                tmp = sequence(i)
                sequence(i) = sequence(j)
                sequence(j) = tmp
            end do
        case default
            error stop 'Choose natural, centre or random'
        end select
    end subroutine

    pure function centre(k) result(xy)
        integer, intent(in) :: k
        integer :: xy(2)
        xy = [4 + mod(k-1, 9), 5 + (k-1)/9]
    end function

    subroutine setup(n, k, phi_old, phi, bounds)
        integer, intent(in) :: n, k
        real(real64), allocatable, intent(out) :: phi_old(:, :), phi(:, :)
        integer, intent(out) :: bounds(4)
        integer :: unit, xy(2)
        real(real64) :: dx

        unit = (n-1)/16
        xy = centre(k)
        bounds = 1 + unit * [xy(1)-2, xy(1)+2, xy(2)-4, xy(2)+4]
        allocate(phi_old(n,n), phi(n,n))
        dx = 1.0_real64 / (n-1)
        call initialise_temperature(phi_old, dx, dx)
        phi_old(bounds(1):bounds(2), bounds(3):bounds(4)) = hot
        phi = 0.0_real64
    end subroutine

    pure subroutine advance_row(n, j, bounds, phi_old, phi)
        integer, intent(in) :: n, j, bounds(4)
        real(real64), intent(in) :: phi_old(n,n)
        real(real64), intent(inout) :: phi(n,n)
        integer :: i

        ! Both stencil weights are 0.2. The outer edges stay cold in both buffers.
        do i = 2, n-1
            phi(i,j) = phi_old(i,j) &
                + 0.2_real64 * (phi_old(i-1,j) - 2*phi_old(i,j) + phi_old(i+1,j)) &
                + 0.2_real64 * (phi_old(i,j-1) - 2*phi_old(i,j) + phi_old(i,j+1))
        end do
        if (j >= bounds(3) .and. j <= bounds(4)) phi(bounds(1):bounds(2),j) = hot
    end subroutine

    pure function sample(n, phi) result(values)
        integer, intent(in) :: n
        real(real64), intent(in) :: phi(n,n)
        real(real64) :: values(sensors)
        integer :: s, unit

        unit = (n-1)/16
        do s = 1, sensors
            values(s) = phi(1 + unit*sx(s), 1 + unit*sy(s))
        end do
    end function
end module model
