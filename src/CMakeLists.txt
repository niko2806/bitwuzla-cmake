include(sources.cmake)

get_property(object_libs GLOBAL PROPERTY BZLA_OBJECT_LIBS)
get_property(system_includes GLOBAL PROPERTY BZLA_SYSTEM_INCLUDES)
get_property(link_libs GLOBAL PROPERTY BZLA_LINK_LIBS)
list(REMOVE_DUPLICATES link_libs)

# ---
# Configuration shared by library, executable and tests
# ---

set(defs MPFR_USE_C99_FEATURE=1 BZLA_IS_SAT_SOLVER_CONFIGURED)
foreach(pair CADICAL:CADICAL KISSAT:KISSAT CRYPTOMINISAT:CMS GIMSATUL:GIMSATUL
             AIGER:AIGER FPEXP:FPEXP)
  string(REPLACE ":" ";" pair ${pair})
  list(GET pair 0 opt)
  list(GET pair 1 def)
  if(BZLA_${opt})
    list(APPEND defs BZLA_USE_${def})
  endif()
endforeach()
check_symbol_exists(getrusage sys/resource.h HAVE_GETRUSAGE)
if(HAVE_GETRUSAGE)
  list(APPEND defs HAVE_RUSAGE)
endif()

add_library(bzla_common INTERFACE)
target_compile_definitions(bzla_common INTERFACE ${defs})
target_include_directories(bzla_common SYSTEM INTERFACE ${system_includes})
# clang-cl reads -Wall as -Weverything.
if(MSVC)
  target_compile_options(bzla_common INTERFACE /W3)
else()
  target_compile_options(bzla_common INTERFACE -Wall -Wextra)
endif()

# ---
# config.h
# ---

file(READ "${PROJECT_SOURCE_DIR}/COPYING" license)
string(STRIP "${license}" license)
string(APPEND license "\n\n\nThis version of Bitwuzla is linked against the following\n"
  "third party libraries. For copyright information of each\n"
  "library see the corresponding url.")
function(add_license name url)
  set(license "${license}\n\n  ${name}\n  ${url}" PARENT_SCOPE)
endfunction()
if(BZLA_CADICAL)
  add_license(CaDiCaL https://github.com/arminbiere/cadical)
endif()
add_license("GMP - GNU Multiple Precision Arithmetic Library" https://gmplib.org)
add_license("MPFR - GNU Multiple Precision Floating-Point Realiable Library" https://www.mpfr.org)
if(BZLA_CRYPTOMINISAT)
  add_license(CryptoMiniSat https://github.com/msoos/cryptominisat)
endif()
if(BZLA_KISSAT)
  add_license(Kissat https://github.com/arminbiere/kissat)
endif()
add_license(SymFPU https://github.com/martin-cs/symfpu)
string(REPLACE "\\" "\\\\" license "${license}")
string(REPLACE "\"" "\\\"" license "${license}")
string(REPLACE "\n" "\\n" license "${license}")

find_package(Git QUIET)
if(BZLA_VERSION MATCHES "-dev$")
  set(is_dev_version true)
else()
  set(is_dev_version false)
endif()
set(vars "${CMAKE_CURRENT_BINARY_DIR}/config_vars.cmake")
set(content "")
foreach(kv
    "version=${BZLA_VERSION}"
    "is_dev_version=${is_dev_version}"
    "license=${license}"
    "os=${CMAKE_SYSTEM_NAME}"
    "cc=${CMAKE_C_COMPILER_ID} ${CMAKE_C_COMPILER_VERSION}"
    "cxx=${CMAKE_CXX_COMPILER_ID} ${CMAKE_CXX_COMPILER_VERSION}"
    "cadical_patched=true"
    "kissat_patched=true")
  string(FIND "${kv}" "=" pos)
  string(SUBSTRING "${kv}" 0 ${pos} key)
  math(EXPR pos "${pos} + 1")
  string(SUBSTRING "${kv}" ${pos} -1 value)
  string(APPEND content "set(${key} [==[${value}]==])\n")
endforeach()
file(CONFIGURE OUTPUT "${vars}" CONTENT "${content}" @ONLY)

set(config_h "${CMAKE_CURRENT_BINARY_DIR}/config.h")
add_custom_target(bzla_config_h
  COMMAND "${CMAKE_COMMAND}" "-DINPUT_VARS=${vars}"
          "-DINPUT=${CMAKE_CURRENT_SOURCE_DIR}/config.h.in"
          "-DOUTPUT=${config_h}" "-DSOURCE_DIR=${PROJECT_SOURCE_DIR}"
          "-DGIT_EXECUTABLE=${GIT_EXECUTABLE}"
          -P "${PROJECT_SOURCE_DIR}/cmake/GenerateConfig.cmake"
  BYPRODUCTS "${config_h}"
  VERBATIM)

# ---
# libbitwuzla
# ---

add_library(bitwuzla SHARED ${BZLA_SOURCES})
add_library(bitwuzla::bitwuzla ALIAS bitwuzla)
add_dependencies(bitwuzla bzla_config_h bzla_gmp_build bzla_mpfr_build)
foreach(lib IN LISTS object_libs)
  target_sources(bitwuzla PRIVATE $<TARGET_OBJECTS:${lib}>)
endforeach()
set_target_properties(bitwuzla PROPERTIES
  VERSION 0
  SOVERSION 0
  WINDOWS_EXPORT_ALL_SYMBOLS ON)
target_compile_features(bitwuzla PUBLIC cxx_std_20)
target_include_directories(bitwuzla
  PUBLIC
    $<BUILD_INTERFACE:${PROJECT_SOURCE_DIR}/include>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
  PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}"
    "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_definitions(bitwuzla PRIVATE
  $<$<CONFIG:Debug>:BZLA_DEBUG_BUILD>)
# The local search unit tests need exhaustive enumeration of inverse values.
if(BZLA_TESTING)
  target_compile_definitions(bitwuzla PRIVATE BZLA_ENABLE_UNIT_TESTING)
endif()
# GMP and MPFR are linked into the shared library, users do not need them.
target_link_libraries(bitwuzla PRIVATE
  $<BUILD_INTERFACE:bzla_common>
  $<BUILD_INTERFACE:bzla::mpfr>
  $<BUILD_INTERFACE:bzla::gmp>
  $<BUILD_INTERFACE:${link_libs}>)
if(NOT APPLE AND NOT MSVC)
  # Do not export GMP and MPFR, they could clash with those of the application.
  target_link_options(bitwuzla PRIVATE
    "LINKER:--exclude-libs,libgmp.a:libmpfr.a")
endif()

# ---
# CMake package, usable from the build tree and after installation
# ---

include(CMakePackageConfigHelpers)
set(config "include(\"\${CMAKE_CURRENT_LIST_DIR}/bitwuzlaTargets.cmake\")\n")
file(WRITE "${PROJECT_BINARY_DIR}/bitwuzlaConfig.cmake" "${config}")
write_basic_package_version_file(
  "${PROJECT_BINARY_DIR}/bitwuzlaConfigVersion.cmake"
  VERSION ${PROJECT_VERSION}
  COMPATIBILITY SameMinorVersion)

if(BZLA_INSTALL)
  set(cmakedir "${CMAKE_INSTALL_LIBDIR}/cmake/bitwuzla")
  install(TARGETS bitwuzla EXPORT bitwuzlaTargets
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
    INCLUDES DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
  install(DIRECTORY "${PROJECT_SOURCE_DIR}/include/bitwuzla"
          DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
  install(EXPORT bitwuzlaTargets NAMESPACE bitwuzla:: DESTINATION ${cmakedir})
  install(FILES
    "${PROJECT_BINARY_DIR}/bitwuzlaConfig.cmake"
    "${PROJECT_BINARY_DIR}/bitwuzlaConfigVersion.cmake"
    DESTINATION ${cmakedir})
  export(EXPORT bitwuzlaTargets NAMESPACE bitwuzla::
         FILE "${PROJECT_BINARY_DIR}/bitwuzlaTargets.cmake")
endif()
