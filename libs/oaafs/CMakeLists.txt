# oaafs — kompilator i maszyna wirtualna języka skryptów misji AFS.
add_library(oaafs STATIC
  src/compiler.cpp
  src/runtime.cpp
)
target_include_directories(oaafs PUBLIC include PRIVATE src)
target_compile_features(oaafs PUBLIC cxx_std_20)
set_target_properties(oaafs PROPERTIES POSITION_INDEPENDENT_CODE ON)
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(oaafs PRIVATE -Wall -Wextra)
endif()
