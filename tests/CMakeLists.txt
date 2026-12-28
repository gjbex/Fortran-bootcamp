find_package(Python3 3.9 REQUIRED COMPONENTS Interpreter)

add_executable(test_snapshot_io test_snapshot_io.f90)
target_link_libraries(test_snapshot_io PRIVATE snapshot_io bootcamp_options)

add_test(NAME ex01_initial_state
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            initial "$<TARGET_FILE:ex01_solution>")
add_test(NAME ex02_one_step
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            step "$<TARGET_FILE:ex02_solution>")
add_test(NAME ex03_initialise_temperature
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            step "$<TARGET_FILE:ex03_solution>")
foreach(steps IN ITEMS 0 1 2 99 100)
    add_test(NAME ex04_steps_${steps}
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
                advance "$<TARGET_FILE:ex04_solution>" ${steps})
endforeach()
add_test(NAME snapshot_io_validation
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            validation "$<TARGET_FILE:test_snapshot_io>")
add_test(NAME snapshot_io_open_failure
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            failure "$<TARGET_FILE:ex01_solution>")
