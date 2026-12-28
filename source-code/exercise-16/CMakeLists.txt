# Keep the participant's snapshot_io.mod separate from the shared solution.
add_executable(ex16 EXCLUDE_FROM_ALL skeleton/snapshot_io.f90 skeleton/main.f90)
set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/modules")
set_target_properties(ex16 PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
target_include_directories(ex16 PRIVATE "${module_dir}")
target_link_libraries(ex16 PRIVATE snapshot_records command_line bootcamp_options)

add_executable(ex16_solution solution/main.f90)
target_link_libraries(ex16_solution PRIVATE snapshot_io command_line bootcamp_options)
