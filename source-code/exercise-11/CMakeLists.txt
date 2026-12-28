# Rebuild the first-index-inner loops with the same optimisations as the array version.
add_executable(ex11_baseline solution/main.f90 ../exercise-06/solution/heat_equation.f90)
add_executable(ex11 EXCLUDE_FROM_ALL skeleton/main.f90 skeleton/heat_equation.f90)
add_executable(ex11_solution solution/main.f90 solution/heat_equation.f90)

foreach(target IN ITEMS ex11_baseline ex11 ex11_solution)
    set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
    target_include_directories(${target} PRIVATE "${module_dir}")
    target_link_libraries(${target} PRIVATE command_line snapshot_io bootcamp_options)
endforeach()
