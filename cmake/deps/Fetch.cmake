include(FetchContent)

find_program(BZLA_PATCH_EXECUTABLE patch)

# bzla_fetch(<name> <git repository> <commit> [<patch>...])
#
# Sets <name>_SRC to a private, patched copy of the sources. Set
# BZLA_<NAME>_SOURCE_DIR to an unpatched checkout to build without network.
function(bzla_fetch name repo commit)
  string(TOUPPER ${name} upper)
  set(BZLA_${upper}_SOURCE_DIR "" CACHE PATH "Local ${name} sources (offline builds)")
  if(BZLA_${upper}_SOURCE_DIR)
    get_filename_component(origin "${BZLA_${upper}_SOURCE_DIR}" ABSOLUTE
                           BASE_DIR "${CMAKE_BINARY_DIR}")
  else()
    # SOURCE_SUBDIR names no directory: download only, never add_subdirectory().
    FetchContent_Declare(bzla_${name}
      GIT_REPOSITORY ${repo}
      GIT_TAG ${commit}
      # The patches do not apply to CRLF line endings (Git for Windows).
      GIT_CONFIG core.autocrlf=false
      SOURCE_SUBDIR bzla-none)
    FetchContent_MakeAvailable(bzla_${name})
    set(origin "${bzla_${name}_SOURCE_DIR}")
  endif()
  if(NOT IS_DIRECTORY "${origin}")
    message(FATAL_ERROR "${name}: no sources in '${origin}'")
  endif()

  set(dest "${CMAKE_CURRENT_BINARY_DIR}/${name}-src")
  set(key "${origin};${commit}")
  foreach(p IN LISTS ARGN)
    file(SHA256 "${p}" hash)
    string(APPEND key ";${hash}")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${p}")
  endforeach()
  set(stamp "${dest}.stamp")
  set(old "")
  if(EXISTS "${stamp}")
    file(READ "${stamp}" old)
  endif()
  if(NOT old STREQUAL key)
    file(REMOVE_RECURSE "${dest}" "${stamp}")
    file(COPY "${origin}/" DESTINATION "${dest}" PATTERN ".git" EXCLUDE)
    foreach(p IN LISTS ARGN)
      if(BZLA_PATCH_EXECUTABLE)
        set(cmd "${BZLA_PATCH_EXECUTABLE}" -p1 --binary -i "${p}")
      else()
        find_package(Git REQUIRED)
        # Without the ceiling, git silently skips patches inside another repo.
        set(cmd "${CMAKE_COMMAND}" -E env
            "GIT_CEILING_DIRECTORIES=${CMAKE_CURRENT_BINARY_DIR}"
            "${GIT_EXECUTABLE}" apply "${p}")
      endif()
      execute_process(COMMAND ${cmd} WORKING_DIRECTORY "${dest}"
                      RESULT_VARIABLE rc OUTPUT_VARIABLE log ERROR_VARIABLE log)
      if(NOT rc EQUAL 0)
        message(FATAL_ERROR "${name}: failed to apply ${p}:\n${log}")
      endif()
    endforeach()
    file(WRITE "${stamp}" "${key}")
  endif()
  set(${name}_SRC "${dest}" PARENT_SCOPE)
endfunction()
