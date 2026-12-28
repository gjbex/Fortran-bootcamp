add_library(snapshot_io STATIC snapshot_io.f90)
target_link_libraries(snapshot_io PRIVATE bootcamp_options)

set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/modules")
set_target_properties(snapshot_io PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
target_include_directories(snapshot_io PUBLIC "${module_dir}")
