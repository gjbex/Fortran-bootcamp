# Reuse the explicit-loop reference and its timed driver unchanged.
add_executable(ex21_baseline ../exercise-12/solution/main.f90 ../exercise-06/solution/heat_equation.f90)
add_executable(ex21 EXCLUDE_FROM_ALL skeleton/main.f90 skeleton/heat_equation.f90)
add_executable(ex21_solution solution/main.f90 solution/heat_equation.f90)

foreach(target IN ITEMS ex21_baseline ex21 ex21_solution)
    set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
    target_include_directories(${target} PRIVATE "${module_dir}")
    target_link_libraries(${target} PRIVATE command_line snapshot_io bootcamp_options)
endforeach()
