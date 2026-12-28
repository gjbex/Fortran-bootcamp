add_library(snapshot_records STATIC snapshot_records.f90)
target_link_libraries(snapshot_records PRIVATE bootcamp_options)
set(records_dir "${CMAKE_CURRENT_BINARY_DIR}/records")
set_target_properties(snapshot_records PROPERTIES Fortran_MODULE_DIRECTORY "${records_dir}")
target_include_directories(snapshot_records PUBLIC "${records_dir}")

add_library(snapshot_io STATIC ../exercise-16/solution/snapshot_io.f90)
target_link_libraries(snapshot_io PRIVATE snapshot_records)
target_link_libraries(snapshot_io PRIVATE bootcamp_options)

set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/modules")
set_target_properties(snapshot_io PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
target_include_directories(snapshot_io PUBLIC "${module_dir}")
