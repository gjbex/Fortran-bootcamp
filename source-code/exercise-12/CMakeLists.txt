# All three variants use the same timed driver and compiler options.
add_executable(ex12_baseline solution/main.f90 ../exercise-06/solution/heat_equation.f90)
add_executable(ex12_array solution/main.f90 ../exercise-11/solution/heat_equation.f90)
add_executable(ex12 EXCLUDE_FROM_ALL skeleton/main.f90 skeleton/heat_equation.f90)
add_executable(ex12_solution solution/main.f90 solution/heat_equation.f90)

foreach(target IN ITEMS ex12_baseline ex12_array ex12 ex12_solution)
    set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
    target_include_directories(${target} PRIVATE "${module_dir}")
    target_link_libraries(${target} PRIVATE command_line snapshot_io bootcamp_options)
endforeach()

# Optional CPU experiment. Only the numerical module gets the auto-parallelisation pass.
if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU" AND CMAKE_Fortran_COMPILER_VERSION VERSION_GREATER_EQUAL 16)
    set(driver ../exercise-21/solution/main.f90)
    add_executable(ex12_concurrent_serial EXCLUDE_FROM_ALL ${driver} concurrent_subroutine.f90)
    set_target_properties(ex12_concurrent_serial PROPERTIES
        Fortran_MODULE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/ex12_concurrent_serial/modules")
    target_link_libraries(ex12_concurrent_serial PRIVATE command_line snapshot_io bootcamp_options)

    function(add_auto_stencil target kernel)
        set(modules "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
        add_library(${target}_kernel STATIC EXCLUDE_FROM_ALL ${kernel})
        set_target_properties(${target}_kernel PROPERTIES Fortran_MODULE_DIRECTORY "${modules}")
        target_include_directories(${target}_kernel PUBLIC "${modules}")
        target_compile_options(${target}_kernel PRIVATE -ftree-parallelize-loops -fopt-info-loop-optimized)
        target_link_libraries(${target}_kernel PRIVATE bootcamp_options)

        add_executable(${target} EXCLUDE_FROM_ALL ${driver})
        target_link_options(${target} PRIVATE -ftree-parallelize-loops)
        target_link_libraries(${target} PRIVATE ${target}_kernel command_line snapshot_io bootcamp_options)
    endfunction()
    add_auto_stencil(ex12_auto concurrent_subroutine.f90)
    add_auto_stencil(ex12_auto_loops ../exercise-21/solution/heat_equation.f90)
endif()
