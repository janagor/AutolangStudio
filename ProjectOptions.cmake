include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)

include(CheckCXXSourceCompiles)

macro(AutolangStudio_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if(NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(AutolangStudio_setup_options)
  option(AutolangStudio_ENABLE_HARDENING "Enable hardening" ON)
  option(AutolangStudio_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    AutolangStudio_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    AutolangStudio_ENABLE_HARDENING
    OFF)

  AutolangStudio_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR AutolangStudio_PACKAGING_MAINTAINER_MODE)
    option(AutolangStudio_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(AutolangStudio_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(AutolangStudio_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(AutolangStudio_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(AutolangStudio_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(AutolangStudio_ENABLE_PCH "Enable precompiled headers" OFF)
    option(AutolangStudio_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(AutolangStudio_ENABLE_IPO "Enable IPO/LTO" ON)
    option(AutolangStudio_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(AutolangStudio_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(AutolangStudio_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(AutolangStudio_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(AutolangStudio_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(AutolangStudio_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(AutolangStudio_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(AutolangStudio_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(AutolangStudio_ENABLE_PCH "Enable precompiled headers" OFF)
    option(AutolangStudio_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      AutolangStudio_ENABLE_IPO
      AutolangStudio_WARNINGS_AS_ERRORS
      AutolangStudio_ENABLE_SANITIZER_ADDRESS
      AutolangStudio_ENABLE_SANITIZER_LEAK
      AutolangStudio_ENABLE_SANITIZER_UNDEFINED
      AutolangStudio_ENABLE_SANITIZER_THREAD
      AutolangStudio_ENABLE_SANITIZER_MEMORY
      AutolangStudio_ENABLE_UNITY_BUILD
      AutolangStudio_ENABLE_CLANG_TIDY
      AutolangStudio_ENABLE_CPPCHECK
      AutolangStudio_ENABLE_COVERAGE
      AutolangStudio_ENABLE_PCH
      AutolangStudio_ENABLE_CACHE)
  endif()

  AutolangStudio_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED
     AND (AutolangStudio_ENABLE_SANITIZER_ADDRESS
          OR AutolangStudio_ENABLE_SANITIZER_THREAD
          OR AutolangStudio_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(AutolangStudio_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(AutolangStudio_global_options)
  if(AutolangStudio_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    AutolangStudio_enable_ipo()
  endif()

  AutolangStudio_supports_sanitizers()

  if(AutolangStudio_ENABLE_HARDENING AND AutolangStudio_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN
       OR AutolangStudio_ENABLE_SANITIZER_UNDEFINED
       OR AutolangStudio_ENABLE_SANITIZER_ADDRESS
       OR AutolangStudio_ENABLE_SANITIZER_THREAD
       OR AutolangStudio_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${AutolangStudio_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${AutolangStudio_ENABLE_SANITIZER_UNDEFINED}")
    AutolangStudio_enable_hardening(AutolangStudio_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(AutolangStudio_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(AutolangStudio_warnings INTERFACE)
  add_library(AutolangStudio_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  AutolangStudio_set_project_warnings(
    AutolangStudio_warnings
    ${AutolangStudio_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    AutolangStudio_enable_sanitizers(
      AutolangStudio_options
      ${AutolangStudio_ENABLE_SANITIZER_ADDRESS}
      ${AutolangStudio_ENABLE_SANITIZER_LEAK}
      ${AutolangStudio_ENABLE_SANITIZER_UNDEFINED}
      ${AutolangStudio_ENABLE_SANITIZER_THREAD}
      ${AutolangStudio_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(AutolangStudio_options PROPERTIES UNITY_BUILD ${AutolangStudio_ENABLE_UNITY_BUILD})

  if(AutolangStudio_ENABLE_PCH)
    target_precompile_headers(
      AutolangStudio_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(AutolangStudio_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    AutolangStudio_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(AutolangStudio_ENABLE_CLANG_TIDY)
    AutolangStudio_enable_clang_tidy(AutolangStudio_options ${AutolangStudio_WARNINGS_AS_ERRORS})
  endif()

  if(AutolangStudio_ENABLE_CPPCHECK)
    AutolangStudio_enable_cppcheck(${AutolangStudio_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(AutolangStudio_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    AutolangStudio_enable_coverage(AutolangStudio_options)
  endif()

  if(AutolangStudio_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(AutolangStudio_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(AutolangStudio_ENABLE_HARDENING AND NOT AutolangStudio_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN
       OR AutolangStudio_ENABLE_SANITIZER_UNDEFINED
       OR AutolangStudio_ENABLE_SANITIZER_ADDRESS
       OR AutolangStudio_ENABLE_SANITIZER_THREAD
       OR AutolangStudio_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    AutolangStudio_enable_hardening(AutolangStudio_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
