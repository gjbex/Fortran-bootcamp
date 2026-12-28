# Build the original stencil with the same timer and options as the experiment.
add_executable(ex10_baseline solution/main.f90 ../exercise-06/solution/heat_equation.f90)
add_executable(ex10 EXCLUDE_FROM_ALL skeleton/main.f90 skeleton/heat_equation.f90)
add_executable(ex10_solution solution/main.f90 solution/heat_equation.f90)

foreach(target IN ITEMS ex10_baseline ex10 ex10_solution)
    set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
    target_include_directories(${target} PRIVATE "${module_dir}")
    target_link_libraries(${target} PRIVATE command_line snapshot_io bootcamp_options)
    if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
        # Preserve the loop-order experiment while still allowing vectorisation.
        target_compile_options(${target} PRIVATE -fno-loop-interchange)
    endif()
endforeach()
