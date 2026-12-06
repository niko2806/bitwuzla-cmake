# Cross compile for the MSVC ABI from Linux with clang-cl and lld-link.
# BZLA_WINSDK is the output directory of `xwin splat` (CRT and Windows SDK).
# Not needed on Windows itself.
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR AMD64)

if(NOT BZLA_WINSDK)
  set(BZLA_WINSDK "$ENV{BZLA_WINSDK}")
endif()
if(NOT BZLA_WINSDK)
  message(FATAL_ERROR "Set BZLA_WINSDK to the `xwin splat` output directory.")
endif()
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES BZLA_WINSDK)

set(CMAKE_C_COMPILER clang-cl)
set(CMAKE_CXX_COMPILER clang-cl)
set(CMAKE_LINKER lld-link)
set(CMAKE_AR llvm-lib)
set(CMAKE_RC_COMPILER llvm-rc)
set(CMAKE_MT llvm-mt)

set(_flags "")
foreach(dir crt/include sdk/include/ucrt sdk/include/um sdk/include/shared)
  string(APPEND _flags " /imsvc \"${BZLA_WINSDK}/${dir}\"")
endforeach()
set(CMAKE_C_FLAGS_INIT "${_flags}")
set(CMAKE_CXX_FLAGS_INIT "${_flags}")
set(_libs "")
foreach(dir crt/lib/x86_64 sdk/lib/ucrt/x86_64 sdk/lib/um/x86_64)
  string(APPEND _libs " /libpath:\"${BZLA_WINSDK}/${dir}\"")
endforeach()
set(CMAKE_EXE_LINKER_FLAGS_INIT "${_libs}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${_libs}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "${_libs}")
# The debug CRT is not part of the xwin download.
set(CMAKE_TRY_COMPILE_CONFIGURATION Release)

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE BOTH)
