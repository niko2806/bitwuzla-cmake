# Build time script: generates config.h with the current git id.
include("${INPUT_VARS}")

set(git_id "")
set(is_git_version false)
if(GIT_EXECUTABLE)
  function(git out rc_var)
    execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${SOURCE_DIR}" ${ARGN}
                    OUTPUT_VARIABLE o RESULT_VARIABLE rc ERROR_QUIET
                    OUTPUT_STRIP_TRAILING_WHITESPACE)
    set(${out} "${o}" PARENT_SCOPE)
    set(${rc_var} "${rc}" PARENT_SCOPE)
  endfunction()
  # Only if the sources are the repository itself, not nested in another one.
  if(EXISTS "${SOURCE_DIR}/.git")
    git(branch rc rev-parse --abbrev-ref HEAD)
    if(rc EQUAL 0)
      set(is_git_version true)
      git(commit rc rev-parse --short HEAD)
      set(git_id "${branch}@${commit}")
      git(unused rc diff-index --quiet --ignore-all-space HEAD)
      if(NOT rc EQUAL 0)
        string(APPEND git_id "-dirty")
      endif()
    endif()
  endif()
endif()

# Only rewrites the output if its content changes.
configure_file("${INPUT}" "${OUTPUT}" @ONLY)
