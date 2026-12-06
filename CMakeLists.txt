###
# Bitwuzla: Satisfiability Modulo Theories (SMT) solver.
#
# This file is part of Bitwuzla under the MIT license. See COPYING for more
# information at https://github.com/bitwuzla/bitwuzla/blob/main/COPYING
##

# Builds the shared library libbitwuzla, including all of its dependencies.

cmake_minimum_required(VERSION 3.24)

# The full version, including a pre-release suffix.
set(BZLA_VERSION "0.11.1-dev")
string(REGEX MATCH "^[0-9]+\\.[0-9]+\\.[0-9]+" _bzla_numeric_version "${BZLA_VERSION}")

project(bitwuzla VERSION ${_bzla_numeric_version} LANGUAGES C CXX)

if(MSVC AND NOT CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
  message(FATAL_ERROR
    "cl.exe cannot compile Bitwuzla, use clang-cl:\n"
    "  cmake -S . -B <new build dir> -T ClangCL          (Visual Studio)\n"
    "  cmake -S . -B <new build dir> -G Ninja -DCMAKE_C_COMPILER=clang-cl "
    "-DCMAKE_CXX_COMPILER=clang-cl")
endif()

get_property(_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(PROJECT_IS_TOP_LEVEL AND NOT _multi_config AND NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

option(BZLA_CADICAL "CaDiCaL SAT solver" ON)
option(BZLA_KISSAT "Kissat SAT solver" OFF)
option(BZLA_CRYPTOMINISAT "CryptoMiniSat SAT solver" OFF)
option(BZLA_GIMSATUL "Gimsatul SAT solver" OFF)
option(BZLA_AIGER "AIGER support to print AIGs" OFF)
option(BZLA_FPEXP "Experimental floating-point formats" OFF)
option(BZLA_TESTING "Build unit tests" OFF)
option(BZLA_INSTALL "Generate install rules" ${PROJECT_IS_TOP_LEVEL})

if(NOT (BZLA_CADICAL OR BZLA_KISSAT OR BZLA_CRYPTOMINISAT OR BZLA_GIMSATUL))
  message(FATAL_ERROR "Enable at least one SAT solver.")
endif()

set(CMAKE_C_STANDARD 17)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

include(GNUInstallDirs)
include(CheckSymbolExists)
include(CMakePushCheckState)

if(MSVC)
  add_compile_definitions(NOMINMAX _CRT_SECURE_NO_WARNINGS
                          _CRT_NONSTDC_NO_WARNINGS)
  add_compile_options(/bigobj "/FI${CMAKE_CURRENT_SOURCE_DIR}/cmake/msvc/msvc_compat.h")
  include_directories("${CMAKE_CURRENT_SOURCE_DIR}/cmake/msvc")
endif()

set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lib")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lib")
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/bin")

add_subdirectory(cmake/deps)
add_subdirectory(src)

if(BZLA_TESTING AND MSVC)
  message(FATAL_ERROR "Unit tests are not supported with clang-cl.")
endif()
if(BZLA_TESTING)
  enable_testing()
  add_subdirectory(test/unit)
endif()
