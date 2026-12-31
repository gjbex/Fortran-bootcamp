# Keep the bootcamp's Fortran 2018 options for the driver and stencil.
# Only the separately compiled scan needs Fortran 2023.
include(CheckFortranSourceCompiles)
include(CMakePushCheckState)
cmake_push_check_state(RESET)
set(CMAKE_REQUIRED_LIBRARIES OpenMP::OpenMP_Fortran)
if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
    set(CMAKE_REQUIRED_FLAGS "-std=f2023")
endif()
check_fortran_source_compiles([=[
    program probe
        integer :: i, m
        m = 0
        do concurrent (i=1:10) reduce(max:m)
            m = max(m, i)
        end do
        if (m /= 10) error stop
    end program
]=] EX25_HAVE_REDUCE SRC_EXT F90)
cmake_pop_check_state()
if(NOT EX25_HAVE_REDUCE)
    message(STATUS "Skipping optional Exercise 25 extension (DO CONCURRENT REDUCE unavailable)")
    return()
endif()

function(add_scan target source)
    set(modules "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    add_library(${target}_scan STATIC EXCLUDE_FROM_ALL ${source})
    set_target_properties(${target}_scan PROPERTIES Fortran_MODULE_DIRECTORY "${modules}")
    target_include_directories(${target}_scan PUBLIC "${modules}")
    target_link_libraries(${target}_scan PRIVATE OpenMP::OpenMP_Fortran)
    if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
        target_compile_options(${target}_scan PRIVATE -std=f2023 -Wall -Wextra "$<$<CONFIG:Debug>:-fcheck=all>")
        if(NOT target STREQUAL "ex25_openmp" AND CMAKE_Fortran_COMPILER_VERSION VERSION_GREATER_EQUAL 16)
            target_compile_options(${target}_scan PRIVATE -ftree-parallelize-loops -fopt-info-loop-optimized)
        endif()
    endif()

    add_executable(${target} EXCLUDE_FROM_ALL ../solution/main.f90 heat_equation.f90)
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${modules}")
    target_link_libraries(${target} PRIVATE ${target}_scan OpenMP::OpenMP_Fortran command_line snapshot_io bootcamp_options)
endfunction()

add_scan(ex25_openmp openmp.f90)
add_scan(ex25_concurrent skeleton/change_scan.f90)
add_scan(ex25_concurrent_solution solution/change_scan.f90)

add_executable(ex25_check_scan EXCLUDE_FROM_ALL check_scan.f90)
target_link_libraries(ex25_check_scan PRIVATE ex25_concurrent_solution_scan OpenMP::OpenMP_Fortran bootcamp_options)
add_custom_target(ex25_reductions DEPENDS ex25_check_scan ex25_solution ex25_openmp ex25_concurrent_solution)
