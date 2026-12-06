include(tests.cmake)
find_package(Threads REQUIRED)
include(FetchContent)
set(INSTALL_GTEST OFF)
set(BUILD_GMOCK OFF)
FetchContent_Declare(googletest
  GIT_REPOSITORY https://github.com/google/googletest.git
  GIT_TAG f8d7d77c06936315286eb55f8de22cd23c188571)
FetchContent_MakeAvailable(googletest)

add_library(bzla_test_common INTERFACE)
target_include_directories(bzla_test_common INTERFACE
  "${PROJECT_SOURCE_DIR}/src" "${PROJECT_SOURCE_DIR}"
  "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(bzla_test_common INTERFACE
  bzla_common bitwuzla bzla::mpfr bzla::gmp Threads::Threads)
# Tests must not include config.h, the configuration is passed as definitions.
target_compile_definitions(bzla_test_common INTERFACE
  BZLA_ENABLE_UNIT_TESTING
  BZLA_CADICAL_PATCHED
  BZLA_KISSAT_PATCHED)
target_compile_options(bzla_test_common INTERFACE -fno-access-control)

add_library(symfpu_test STATIC
  "${PROJECT_SOURCE_DIR}/src/fp/floating_point_symfpu.cpp")
target_link_libraries(symfpu_test PUBLIC bzla_test_common)

foreach(entry IN LISTS BZLA_UNIT_TESTS)
  string(REPLACE ":" ";" entry "${entry}")
  list(GET entry 0 dir)
  list(GET entry 1 base)
  string(REPLACE "/" "_" suite "${dir}")
  set(name "${suite}_${base}")
  add_executable(test_${name} ${dir}/test_${base}.cpp)
  # Compiling tests without optimization is much faster.
  target_compile_options(test_${name} PRIVATE -O0)
  target_link_libraries(test_${name} PRIVATE symfpu_test GTest::gtest_main)
  add_test(NAME unit_${name} COMMAND test_${name}
           WORKING_DIRECTORY "${PROJECT_BINARY_DIR}")
  set_tests_properties(unit_${name} PROPERTIES LABELS "unit;${suite}")
endforeach()
