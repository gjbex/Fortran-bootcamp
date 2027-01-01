find_package(Python3 3.9 REQUIRED COMPONENTS Interpreter)

add_executable(test_snapshot_io test_snapshot_io.f90)
target_link_libraries(test_snapshot_io PRIVATE snapshot_io bootcamp_options)

add_executable(test_ex21 test_ex21.f90 ../source-code/exercise-21/solution/heat_equation.f90)
set_target_properties(test_ex21 PROPERTIES Fortran_MODULE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/ex21_modules")
target_link_libraries(test_ex21 PRIVATE bootcamp_options)
add_test(NAME ex21_one_step COMMAND test_ex21)
add_test(NAME spatial_blocking
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_spatial.py"
            "$<TARGET_FILE:spatial_solution>")

add_test(NAME ex01_initial_state
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            initial "$<TARGET_FILE:ex01_solution>")
add_test(NAME ex02_one_step
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            step "$<TARGET_FILE:ex02_solution>")
add_test(NAME ex03_initialise_temperature
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            step "$<TARGET_FILE:ex03_solution>")
foreach(exercise IN ITEMS ex04 ex05 ex06)
    foreach(steps IN ITEMS 0 1 2 99 100)
        add_test(NAME ${exercise}_steps_${steps}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
                    advance "$<TARGET_FILE:${exercise}_solution>" ${steps})
    endforeach()
endforeach()
foreach(exercise IN ITEMS ex07 ex08 ex09 ex10 ex11 ex12 ex14 ex21)
    add_test(NAME ${exercise}_cli
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_cli.py"
                "$<TARGET_FILE:${exercise}_solution>")
endforeach()
foreach(exercise IN ITEMS ex10 ex11 ex12 ex21)
    add_test(NAME ${exercise}_baseline_cli
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_cli.py"
                "$<TARGET_FILE:${exercise}_baseline>")
endforeach()
add_test(NAME ex12_array_cli
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_cli.py"
            "$<TARGET_FILE:ex12_array>")
add_test(NAME ex13_statistics
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_stats.py"
            "$<TARGET_FILE:ex13_solution>")
add_test(NAME ex14_stopping
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_stopping.py"
            "$<TARGET_FILE:ex14_solution>")
add_test(NAME ex15_precision
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_precision.py"
            "$<TARGET_FILE:ex15_solution>" "$<TARGET_FILE:ex15_solution_single>")
add_test(NAME ex16_generic_io
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_generic_io.py"
            "$<TARGET_FILE:ex16_solution>")
foreach(target IN ITEMS ex17_solution ex17_solution_single)
    add_test(NAME ${target}_checkpoint
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_checkpoint.py"
                "$<TARGET_FILE:${target}>")
endforeach()
add_test(NAME ex18_binary_checkpoint
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_binary_checkpoint.py"
            "$<TARGET_FILE:ex18_solution>" "$<TARGET_FILE:ex18_solution_single>")
foreach(target IN ITEMS ex18_solution_timer ex18_solution_single_timer)
    foreach(format IN ITEMS txt bin)
        add_test(NAME ${target}_${format}
            COMMAND ${target} --nx 33 --ny 25 --dt 0.0001 --steps 1 -o ${target}.${format})
    endforeach()
endforeach()
add_test(NAME ex19_elemental
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_diffusivity.py"
            "$<TARGET_FILE:ex19_solution>")
add_test(NAME ex20_heater
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_heater.py"
            "$<TARGET_FILE:ex20_solution>" "$<TARGET_FILE:ex20_solution_single>")
foreach(exercise IN ITEMS ex22 ex23 ex24 ex25 ex26 ex27 ex29 ex34)
    if(NOT TARGET ${exercise}_solution)
        continue()
    endif()
    foreach(threads IN ITEMS 1 2 4)
        add_test(NAME ${exercise}_threads_${threads}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_cli.py"
                    "$<TARGET_FILE:${exercise}_solution>")
        set_tests_properties(${exercise}_threads_${threads} PROPERTIES
            ENVIRONMENT "OMP_NUM_THREADS=${threads};OMP_DYNAMIC=FALSE" PROCESSORS ${threads})
    endforeach()
endforeach()
foreach(exercise IN ITEMS ex25 ex26 ex27 ex29 ex34)
    if(NOT TARGET ${exercise}_solution)
        continue()
    endif()
    foreach(threads IN ITEMS 1 2 4)
        add_test(NAME ${exercise}_stopping_${threads}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_stopping.py"
                    "$<TARGET_FILE:${exercise}_solution>")
        set_tests_properties(${exercise}_stopping_${threads} PROPERTIES
            ENVIRONMENT "OMP_NUM_THREADS=${threads};OMP_DYNAMIC=FALSE" PROCESSORS ${threads} TIMEOUT 60)
    endforeach()
endforeach()
if(TARGET ex33_solution)
    add_test(NAME ex33_synchronisation
        COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/source-code/exercise-33/benchmark.py"
                --check "$<TARGET_FILE:ex33_solution>")
    set_tests_properties(ex33_synchronisation PROPERTIES PROCESSORS 4 TIMEOUT 60)
endif()
if(TARGET ex32_solution)
    add_test(NAME ex32_reproducibility
        COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/source-code/exercise-32/benchmark.py"
                --check "$<TARGET_FILE:ex32_solution>")
    set_tests_properties(ex32_reproducibility PROPERTIES PROCESSORS 4 TIMEOUT 60)
endif()
if(TARGET ex31_solution)
    foreach(threads IN ITEMS 1 2 4)
        add_test(NAME ex31_count_${threads}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_counts.py"
                    "$<TARGET_FILE:ex31_solution>")
        set_tests_properties(ex31_count_${threads} PROPERTIES
            ENVIRONMENT "OMP_NUM_THREADS=${threads};OMP_DYNAMIC=FALSE" PROCESSORS ${threads} TIMEOUT 60)
    endforeach()
endif()
if(TARGET ex30_solution)
    foreach(threads IN ITEMS 1 2 4)
        add_test(NAME ex30_schedules_${threads}
            COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/source-code/exercise-30/benchmark.py"
                    --check "$<TARGET_FILE:ex30_solution>" --threads ${threads})
        set_tests_properties(ex30_schedules_${threads} PROPERTIES PROCESSORS ${threads} TIMEOUT 60)
    endforeach()
endif()
if(TARGET ex29_solution)
    add_test(NAME ex29_tiles
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_tiles.py"
                "$<TARGET_FILE:ex27_solution>" "$<TARGET_FILE:ex29_solution>")
    set_tests_properties(ex29_tiles PROPERTIES ENVIRONMENT "OMP_NUM_THREADS=4;OMP_DYNAMIC=FALSE" PROCESSORS 4 TIMEOUT 90)
endif()
if(TARGET ex34_triangle AND TARGET ex30_solution)
    add_test(NAME ex34_triangle_fields
        COMMAND "${Python3_EXECUTABLE}" "${PROJECT_SOURCE_DIR}/source-code/exercise-34/triangle/benchmark.py"
                --check "$<TARGET_FILE_DIR:ex34_triangle>")
    set_tests_properties(ex34_triangle_fields PROPERTIES PROCESSORS 4 TIMEOUT 90)
endif()
if(TARGET ex34_solution)
    add_test(NAME ex34_tiles
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_tiles.py"
                "$<TARGET_FILE:ex29_solution>" "$<TARGET_FILE:ex34_solution>")
    set_tests_properties(ex34_tiles PROPERTIES ENVIRONMENT "OMP_NUM_THREADS=4;OMP_DYNAMIC=FALSE" PROCESSORS 4 TIMEOUT 90)
endif()
if(TARGET heater_search_solution)
    add_test(NAME openmp_heater_search
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_heater_search.py"
                "$<TARGET_FILE:heater_search_solution>")
    set_tests_properties(openmp_heater_search PROPERTIES PROCESSORS 4 TIMEOUT 90)
    add_test(NAME openmp_heater_pruning
        COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_heater_search.py"
                "$<TARGET_FILE:heater_search_solution>" --pruning)
    set_tests_properties(openmp_heater_pruning PROPERTIES PROCESSORS 4 TIMEOUT 90)
endif()
if(TARGET ex35_solution AND MPIEXEC_EXECUTABLE AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/check_ranks.py")
    foreach(nprocs IN ITEMS 1 2)
        add_test(NAME ex35_ranks_${nprocs}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_ranks.py"
                    ${nprocs} "${MPIEXEC_EXECUTABLE}" ${MPIEXEC_NUMPROC_FLAG} ${nprocs}
                    ${MPIEXEC_PREFLAGS} "$<TARGET_FILE:ex35_solution>" ${MPIEXEC_POSTFLAGS})
        set_tests_properties(ex35_ranks_${nprocs} PROPERTIES PROCESSORS ${nprocs} TIMEOUT 30)
    endforeach()
endif()
if(TARGET ex36_solution AND MPIEXEC_EXECUTABLE AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/check_broadcast.py")
    foreach(nprocs IN ITEMS 1 2)
        add_test(NAME ex36_broadcast_${nprocs}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_broadcast.py"
                    ${nprocs} "${MPIEXEC_EXECUTABLE}" ${MPIEXEC_NUMPROC_FLAG} ${nprocs}
                    ${MPIEXEC_PREFLAGS} "$<TARGET_FILE:ex36_solution>" ${MPIEXEC_POSTFLAGS})
        set_tests_properties(ex36_broadcast_${nprocs} PROPERTIES PROCESSORS ${nprocs} TIMEOUT 60)
    endforeach()
endif()
if(TARGET ex37_solution AND MPIEXEC_EXECUTABLE AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/check_rows.py")
    foreach(nprocs IN ITEMS 1 2)
        add_test(NAME ex37_rows_${nprocs}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_rows.py"
                    ${nprocs} "${MPIEXEC_EXECUTABLE}" ${MPIEXEC_NUMPROC_FLAG} ${nprocs}
                    ${MPIEXEC_PREFLAGS} "$<TARGET_FILE:ex37_solution>" ${MPIEXEC_POSTFLAGS})
        set_tests_properties(ex37_rows_${nprocs} PROPERTIES PROCESSORS ${nprocs} TIMEOUT 60)
    endforeach()
endif()
if(TARGET ex38_solution AND MPIEXEC_EXECUTABLE AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/check_gather.py")
    foreach(nprocs IN ITEMS 1 2)
        add_test(NAME ex38_gather_${nprocs}
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_gather.py"
                    ${nprocs} "${MPIEXEC_EXECUTABLE}" ${MPIEXEC_NUMPROC_FLAG} ${nprocs}
                    ${MPIEXEC_PREFLAGS} "$<TARGET_FILE:ex38_solution>" ${MPIEXEC_POSTFLAGS})
        set_tests_properties(ex38_gather_${nprocs} PROPERTIES PROCESSORS ${nprocs} TIMEOUT 60)
    endforeach()
endif()
if(TARGET ex28_calibrate)
    add_test(NAME ex28_calibration COMMAND ex28_calibrate --small)
    set_tests_properties(ex28_calibration PROPERTIES ENVIRONMENT "OMP_NUM_THREADS=2;OMP_DYNAMIC=FALSE" PROCESSORS 2)
endif()
add_test(NAME snapshot_io_validation
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            validation "$<TARGET_FILE:test_snapshot_io>")
add_test(NAME snapshot_io_open_failure
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/check_snapshot.py"
            failure "$<TARGET_FILE:ex01_solution>")
