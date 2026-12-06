# Downloads and builds static, position independent GMP and MPFR with their
# autotools build system, using the compiler CMake is configured with.
# Defines the imported targets bzla::gmp and bzla::mpfr.

include(ExternalProject)

set(BZLA_GMP_URL
    "https://gmplib.org/download/gmp/gmp-6.3.0.tar.xz;https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz"
    CACHE STRING "GMP source archive (URLs or a local file)")
set(BZLA_GMP_SHA256 a3c2b80201b89e68616f4ad30bc66aee4927c3ce50e33929ca819d5c43538898
    CACHE STRING "SHA256 of the GMP archive")
set(BZLA_MPFR_URL
    "https://www.mpfr.org/mpfr-4.2.1/mpfr-4.2.1.tar.xz;https://ftp.gnu.org/gnu/mpfr/mpfr-4.2.1.tar.xz"
    CACHE STRING "MPFR source archive (URLs or a local file)")
set(BZLA_MPFR_SHA256 277807353a6726978996945af13e52829e3abd7a9a5b7fb2793894e18f1fcbb2
    CACHE STRING "SHA256 of the MPFR archive")
set(BZLA_HOST_TRIPLE "" CACHE STRING "autotools --host (derived if empty)")
set(BZLA_GMP_CONFIGURE_ARGS "" CACHE STRING "Extra arguments for GMP's configure")

find_program(BZLA_MAKE NAMES gmake make mingw32-make)
find_program(BZLA_SH NAMES sh bash)
find_program(BZLA_M4 NAMES m4)
if(NOT BZLA_MAKE OR NOT BZLA_SH OR NOT BZLA_M4)
  message(FATAL_ERROR "Building GMP and MPFR needs sh, make and m4 on the build "
                      "machine (on Windows, build from an MSYS2 shell).")
endif()

# --- Target triple ---
set(host "${BZLA_HOST_TRIPLE}")
if(NOT host)
  set(host "${CMAKE_C_COMPILER_TARGET}")
endif()
if(NOT host)
  execute_process(COMMAND "${CMAKE_C_COMPILER}" -dumpmachine
                  OUTPUT_VARIABLE host OUTPUT_STRIP_TRAILING_WHITESPACE
                  COMMAND_ERROR_IS_FATAL ANY)
endif()
# Android: aarch64-none-linux-android24 -> aarch64-linux-android
string(REPLACE "-none-linux-" "-linux-" host "${host}")
string(REGEX REPLACE "(android[a-z]*)[0-9]+$" "\\1" host "${host}")

# --- Compiler and flags ---
set(target_flags "")
if(CMAKE_C_COMPILER_TARGET AND CMAKE_C_COMPILER_ID MATCHES "Clang")
  string(APPEND target_flags " --target=${CMAKE_C_COMPILER_TARGET}")
endif()
if(CMAKE_SYSROOT)
  string(APPEND target_flags " --sysroot=${CMAKE_SYSROOT}")
endif()
if(APPLE)
  list(LENGTH CMAKE_OSX_ARCHITECTURES n)
  if(n GREATER 1)
    message(FATAL_ERROR "Universal binaries are not supported, build each "
                        "architecture separately.")
  elseif(n EQUAL 1)
    string(APPEND target_flags " -arch ${CMAKE_OSX_ARCHITECTURES}")
    string(REGEX REPLACE "^[^-]+" "${CMAKE_OSX_ARCHITECTURES}" host "${host}")
    string(REGEX REPLACE "^arm64-" "aarch64-" host "${host}")
  endif()
  if(CMAKE_OSX_SYSROOT)
    string(APPEND target_flags " -isysroot ${CMAKE_OSX_SYSROOT}")
  endif()
  if(CMAKE_OSX_DEPLOYMENT_TARGET)
    string(APPEND target_flags " -mmacosx-version-min=${CMAKE_OSX_DEPLOYMENT_TARGET}")
  endif()
endif()

# GMP's configure does not work with the C23 default of recent compilers.
set(cflags "-O2 -std=gnu17 ${CMAKE_C_FLAGS}")
set(cxxflags "-O2 ${CMAKE_CXX_FLAGS}")
if(NOT WIN32)
  string(APPEND cflags " -fPIC")
  string(APPEND cxxflags " -fPIC")
endif()

set(env
  "CC=${CMAKE_C_COMPILER}${target_flags}"
  "CXX=${CMAKE_CXX_COMPILER}${target_flags}"
  "CFLAGS=${cflags}"
  "CXXFLAGS=${cxxflags}")
foreach(tool AR RANLIB NM STRIP)
  if(CMAKE_${tool})
    list(APPEND env "${tool}=${CMAKE_${tool}}")
  endif()
endforeach()

set(prefix "${CMAKE_CURRENT_BINARY_DIR}/prefix")
file(MAKE_DIRECTORY "${prefix}/include")
set(common --prefix=${prefix} --libdir=${prefix}/lib --host=${host}
    --enable-static --disable-shared --with-pic)

# One library for all x86 CPUs instead of one tuned for the build machine.
set(gmp_args --enable-cxx ${BZLA_GMP_CONFIGURE_ARGS})
if(host MATCHES "^(x86_64|i.86)-" AND NOT APPLE
   AND NOT "--disable-assembly" IN_LIST gmp_args)
  list(APPEND gmp_args --enable-fat)
endif()

include(ProcessorCount)
ProcessorCount(jobs)
if(jobs EQUAL 0)
  set(jobs 1)
endif()

# bzla_autotools(<name> <urls> <sha256> <depends> <configure arg>...)
function(bzla_autotools name urls sha depends)
  ExternalProject_Add(bzla_${name}_build
    URL ${urls}
    URL_HASH SHA256=${sha}
    DOWNLOAD_EXTRACT_TIMESTAMP ON
    PREFIX "${CMAKE_CURRENT_BINARY_DIR}/${name}"
    DEPENDS ${depends}
    CONFIGURE_COMMAND "${CMAKE_COMMAND}" -E env ${env}
      "${BZLA_SH}" <SOURCE_DIR>/configure ${common} ${ARGN}
    BUILD_COMMAND "${BZLA_MAKE}" -j${jobs}
    INSTALL_COMMAND "${BZLA_MAKE}" install
    BUILD_BYPRODUCTS "${prefix}/lib/lib${name}.a"
    LOG_CONFIGURE ON
    LOG_BUILD ON
    LOG_INSTALL ON
    LOG_OUTPUT_ON_FAILURE ON)
  add_library(bzla::${name} STATIC IMPORTED GLOBAL)
  set_target_properties(bzla::${name} PROPERTIES
    IMPORTED_LOCATION "${prefix}/lib/lib${name}.a"
    INTERFACE_INCLUDE_DIRECTORIES "${prefix}/include")
  add_dependencies(bzla::${name} bzla_${name}_build)
endfunction()

message(STATUS "GMP and MPFR will be built for ${host}")
bzla_autotools(gmp "${BZLA_GMP_URL}" ${BZLA_GMP_SHA256} "" ${gmp_args})
bzla_autotools(mpfr "${BZLA_MPFR_URL}" ${BZLA_MPFR_SHA256} bzla_gmp_build
               --with-gmp=${prefix})
set_property(TARGET bzla::mpfr PROPERTY INTERFACE_LINK_LIBRARIES bzla::gmp)
