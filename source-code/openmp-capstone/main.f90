program find_heater
    use iso_fortran_env, only: real64
    use ieee_arithmetic, only: ieee_is_finite
    use omp_lib, only: omp_get_wtime
    use arguments, only: argument
    use model
    use search, only: locate
    implicit none (type, external)

    type(trial) :: results(candidates)
    real(real64) :: observed(sensors,times), start, elapsed
    integer :: n, unit, k, best, m, status
    character(:), allocatable :: method, input, output

    if (command_argument_count() /= 3) error stop 'Usage: heater_search METHOD OBSERVATIONS RESULTS'
    method = argument(1)
    input = argument(2)
    output = argument(3)
    if (input == output) error stop 'Use different observation and result files'
    open(newunit=unit, file=input, status='old', action='read')
    ! A list-directed null field or slash can leave a variable unchanged.
    n = 0
    observed = huge(1.0_real64)
    read(unit, *, iostat=status) n
    if (status /= 0) error stop 'Expected grid size'
    if (n < 33 .or. n > 513) error stop 'Grid size must be between 33 and 513'
    if (mod(n-1, 32) /= 0) error stop 'Grid size must be one more than a multiple of 32'
    do m = 1, times
        read(unit, *, iostat=status) observed(:,m)
        if (status /= 0) error stop 'Expected four rows of six sensor values'
    end do
    close(unit)
    if (.not. all(ieee_is_finite(observed))) error stop 'Non-finite measurements'
    if (any(abs(observed) > sqrt(huge(1.0_real64) / (2*sensors*times)))) &
        error stop 'Missing measurement or value too large to score'

    start = omp_get_wtime()
    call locate(method, n, observed, results)
    ! One serial scan also resolves ties in a fixed order.
    best = minloc(results%error, dim=1)
    elapsed = omp_get_wtime() - start

    if (any(results%case_threads /= results(1)%case_threads) .or. &
        any(results%row_threads /= results(1)%row_threads)) error stop 'Inconsistent team sizes'
    print '(a,i0,a,i0)', 'teams = ', results(1)%case_threads, ' x ', results(1)%row_threads
    print '(a,i0,a,2f9.5,a,es16.8)', 'candidate = ', best, ', centre = ', centre(best)/16.0_real64, &
        ', error = ', results(best)%error
    print '(a,es24.16)', 'elapsed_seconds = ', elapsed

    open(newunit=unit, file=output, status='replace', action='write')
    write(unit, '(a,i0)') '# grid ', n
    write(unit, '(a)') '# x y squared_error predictions (six sensors per time)'
    do k = 1, candidates
        write(unit, '(*(es25.16e3,1x))') centre(k)/16.0_real64, results(k)%error, results(k)%prediction
    end do
    close(unit)
end program find_heater
