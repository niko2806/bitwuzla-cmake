# Third party dependencies, all of them are downloaded and built.
#
# Bundled libraries are OBJECT libraries, their objects become part of
# libbitwuzla. Results are communicated through global properties:
#   BZLA_OBJECT_LIBS     bundled libraries
#   BZLA_SYSTEM_INCLUDES include directories needed to compile Bitwuzla
#   BZLA_LINK_LIBS       libraries to link

include("${CMAKE_CURRENT_SOURCE_DIR}/Fetch.cmake")
include(Sources.cmake)

# Third party warnings are not actionable.
add_compile_options(-w)
if(MSVC)
  # CaDiCaL selects its Windows code with __WIN32.
  add_compile_definitions(__WIN32)
endif()

# The autotools builds of GMP and MPFR do not support the MSVC ABI.
if(MSVC)
  set(_gmp_default cmake)
else()
  set(_gmp_default autotools)
endif()
set(BZLA_GMP_BUILD ${_gmp_default} CACHE STRING
    "How to build GMP and MPFR: autotools (with assembly) or cmake (C only)")
if(BZLA_GMP_BUILD STREQUAL "cmake")
  include(GmpMpfrNative.cmake)
else()
  include(GmpMpfr.cmake)
endif()
find_package(Threads REQUIRED)

function(bzla_append prop)
  set_property(GLOBAL APPEND PROPERTY ${prop} ${ARGN})
endfunction()

function(bzla_bundled target)
  if(MSVC)
    # Static libraries, so that only Bitwuzla's own symbols are exported from
    # the DLL, which is limited to 65535 exports.
    add_library(${target} STATIC ${ARGN})
    bzla_append(BZLA_LINK_LIBS ${target})
  else()
    add_library(${target} OBJECT ${ARGN})
    set_target_properties(${target} PROPERTIES POSITION_INDEPENDENT_CODE ON)
    bzla_append(BZLA_OBJECT_LIBS ${target})
  endif()
endfunction()

set(patches "${PROJECT_SOURCE_DIR}/cmake/patches")

# --- SymFPU (header only) ---
bzla_fetch(symfpu https://github.com/martin-cs/symfpu.git
  40bdec00e99f8ea1b96c3dac0a05eed11c541639
  ${patches}/symfpu-0001-fix-conversions-for-experimental-formats.patch
  ${patches}/symfpu-0002-fix-unpacked-exponent-width-for-small-formats.patch)
# Headers are included as <symfpu/...>.
set(inc "${CMAKE_CURRENT_BINARY_DIR}/include")
file(COPY "${symfpu_SRC}/core" "${symfpu_SRC}/utils" DESTINATION "${inc}/symfpu")
bzla_append(BZLA_SYSTEM_INCLUDES "${inc}")

# --- CaDiCaL ---
if(BZLA_CADICAL)
  bzla_fetch(cadical https://github.com/arminbiere/cadical.git
    c60730422e758ef1cebe7aeddf2dda31c996bf04
    ${patches}/0001-restore-clauses-before-observing-weakened-var.patch
    ${patches}/0002-prefix-bundled-kitten-symbols.patch)
  file(COPY kitten_prefix.h DESTINATION "${cadical_SRC}/src")
  set(inc "${CMAKE_CURRENT_BINARY_DIR}/include")
  file(COPY "${cadical_SRC}/src/cadical.hpp" "${cadical_SRC}/src/tracer.hpp"
       DESTINATION "${inc}/cadical")
  file(STRINGS "${cadical_SRC}/VERSION" VERSION)
  set(COMPILER "${CMAKE_CXX_COMPILER_ID} ${CMAKE_CXX_COMPILER_VERSION}")
  set(version "${VERSION}")
  set(compiler "${COMPILER}")
  configure_file(cadical_build.hpp.in cadical-gen/build.hpp @ONLY)
  list(TRANSFORM BZLA_CADICAL_SOURCES PREPEND "${cadical_SRC}/src/")
  bzla_bundled(bzla_cadical ${BZLA_CADICAL_SOURCES})
  # The MSVC standard library needs at least C++14.
  if(MSVC)
    set(std 14)
  else()
    set(std 11)
  endif()
  set_target_properties(bzla_cadical PROPERTIES CXX_STANDARD ${std}
                        C_STANDARD 11 CXX_EXTENSIONS ON C_EXTENSIONS ON)
  target_include_directories(bzla_cadical PRIVATE
                             "${CMAKE_CURRENT_BINARY_DIR}/cadical-gen")
  cmake_push_check_state()
  set(CMAKE_REQUIRED_DEFINITIONS -D_GNU_SOURCE)
  check_symbol_exists(getc_unlocked stdio.h HAVE_GETC_UNLOCKED)
  check_symbol_exists(closefrom unistd.h HAVE_CLOSEFROM)
  cmake_pop_check_state()
  if(NOT HAVE_GETC_UNLOCKED)
    target_compile_definitions(bzla_cadical PRIVATE NUNLOCKED)
  endif()
  if(NOT HAVE_CLOSEFROM)
    target_compile_definitions(bzla_cadical PRIVATE NCLOSEFROM)
  endif()
  bzla_append(BZLA_SYSTEM_INCLUDES "${inc}")
  if(WIN32)
    bzla_append(BZLA_LINK_LIBS psapi)
  endif()
endif()

# --- Kissat ---
if(BZLA_KISSAT)
  bzla_fetch(kissat https://github.com/arminbiere/kissat.git
    8af8e56f174b778aef3aa45af9f739b2a5f492c2
    ${patches}/0001-poll-terminate-callback.patch)
  file(STRINGS "${kissat_SRC}/VERSION" version)
  set(compiler "${CMAKE_C_COMPILER_ID} ${CMAKE_C_COMPILER_VERSION}")
  configure_file(kissat_build.h.in kissat-gen/build.h @ONLY)
  list(TRANSFORM BZLA_KISSAT_SOURCES PREPEND "${kissat_SRC}/src/")
  bzla_bundled(bzla_kissat ${BZLA_KISSAT_SOURCES})
  set_target_properties(bzla_kissat PROPERTIES C_STANDARD 99)
  target_include_directories(bzla_kissat PRIVATE
                             "${CMAKE_CURRENT_BINARY_DIR}/kissat-gen")
  # Only expose kissat.h, other headers would clash.
  set(inc "${CMAKE_CURRENT_BINARY_DIR}/include-kissat")
  file(COPY "${kissat_SRC}/src/kissat.h" DESTINATION "${inc}")
  bzla_append(BZLA_SYSTEM_INCLUDES "${inc}")
  if(NOT WIN32)
    bzla_append(BZLA_LINK_LIBS m)
  endif()
endif()

# --- CryptoMiniSat ---
# A function, so that these variables do not leak into the build.
function(bzla_cms_version_file)
  set(PROJECT_VERSION 5.11.21)
  set(CMAKE_CXX_COMPILER "")
  set(CMAKE_CXX_FLAGS "")
  configure_file(GitSHA1.cpp.in cms-gen/GitSHA1.cpp @ONLY)
endfunction()
if(BZLA_CRYPTOMINISAT)
  bzla_fetch(cryptominisat https://github.com/msoos/cryptominisat.git
    4c9a6b6b459b7c1381744115ccfe744f1121794b)
  bzla_cms_version_file()
  list(FILTER BZLA_CMS_SOURCES EXCLUDE REGEX "gitsha1")
  list(TRANSFORM BZLA_CMS_SOURCES PREPEND "${cryptominisat_SRC}/src/")
  bzla_bundled(bzla_cms ${BZLA_CMS_SOURCES}
               "${CMAKE_CURRENT_BINARY_DIR}/cms-gen/GitSHA1.cpp")
  set_target_properties(bzla_cms PROPERTIES CXX_STANDARD 17 CXX_EXTENSIONS ON
                        C_EXTENSIONS ON)
  target_include_directories(bzla_cms PRIVATE "${cryptominisat_SRC}/src")
  set(inc "${CMAKE_CURRENT_BINARY_DIR}/include")
  file(COPY "${cryptominisat_SRC}/src/cryptominisat.h"
            "${cryptominisat_SRC}/src/solvertypesmini.h"
       DESTINATION "${inc}/cryptominisat5")
  bzla_append(BZLA_SYSTEM_INCLUDES "${inc}")
endif()

# --- Gimsatul ---
if(BZLA_GIMSATUL)
  bzla_fetch(gimsatul https://github.com/arminbiere/gimsatul.git
    b0ed0f698ec9138a127972c8c9a40d14c00115bb)
  file(COPY gimsatul/gimsatul.c gimsatul/message.h gimsatul/tiers.c
       DESTINATION "${gimsatul_SRC}" NO_SOURCE_PERMISSIONS)
  set(compiler "${CMAKE_C_COMPILER_ID} ${CMAKE_C_COMPILER_VERSION}")
  set(version 1.1.3)
  set(gitid 44ae6e9e265c4e16850e0fdb8fdaed8c9b8c5a85)
  configure_file(gimsatul/config.h.in gimsatul-gen/config.h @ONLY)
  list(TRANSFORM BZLA_GIMSATUL_SOURCES PREPEND "${gimsatul_SRC}/")
  bzla_bundled(bzla_gimsatul ${BZLA_GIMSATUL_SOURCES})
  set_target_properties(bzla_gimsatul PROPERTIES C_STANDARD 11 C_EXTENSIONS ON)
  target_compile_definitions(bzla_gimsatul PRIVATE QUIET)
  target_include_directories(bzla_gimsatul PRIVATE
    "${CMAKE_CURRENT_BINARY_DIR}/gimsatul-gen"
    "${CMAKE_CURRENT_SOURCE_DIR}/gimsatul/include")
  bzla_append(BZLA_SYSTEM_INCLUDES "${CMAKE_CURRENT_SOURCE_DIR}/gimsatul/include")
  bzla_append(BZLA_LINK_LIBS Threads::Threads)
endif()

# --- AIGER ---
if(BZLA_AIGER)
  bzla_fetch(aiger https://github.com/arminbiere/aiger.git
    9b243f2d93ed9d797b8064d54c863863980c1b2b)
  bzla_bundled(bzla_aiger "${aiger_SRC}/aiger.c")
  set_target_properties(bzla_aiger PROPERTIES C_STANDARD 99 C_EXTENSIONS ON)
  set(inc "${CMAKE_CURRENT_BINARY_DIR}/include-aiger")
  file(COPY "${aiger_SRC}/aiger.h" DESTINATION "${inc}")
  bzla_append(BZLA_SYSTEM_INCLUDES "${inc}")
endif()

if(BZLA_CRYPTOMINISAT)
  bzla_append(BZLA_LINK_LIBS Threads::Threads)
endif()
