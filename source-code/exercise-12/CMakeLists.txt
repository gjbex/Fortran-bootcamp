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
