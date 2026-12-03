# oaformats — wspólna biblioteka odczytu formatów Airfix Dogfighter / silnika UDS CC.
set(CC_GEN ${PROJECT_SOURCE_DIR}/tools/cc_formats/generated)

add_library(oaformats STATIC
  src/up_archive.cpp
  src/gt_image.cpp
  src/ccf_scene.cpp
  src/ccf_vertex_paint.cpp
  src/af_chunks.cpp
  src/level.cpp
  src/game_text.cpp
  src/afs_messages.cpp
  ${CC_GEN}/up_package.cpp
  ${CC_GEN}/gt_image.cpp
  ${CC_GEN}/cc_loaded_scene.cpp
)
target_include_directories(oaformats
  PUBLIC  include
  PRIVATE ${CC_GEN})
target_link_libraries(oaformats PUBLIC kaitai_runtime)
target_compile_features(oaformats PUBLIC cxx_std_20)
set_target_properties(oaformats PROPERTIES POSITION_INDEPENDENT_CODE ON)
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(oaformats PRIVATE $<$<COMPILE_LANGUAGE:CXX>:-Wall -Wextra>)
  # kod wygenerowany przez Kaitai: bez ostrzeżeń
  set_source_files_properties(${CC_GEN}/up_package.cpp ${CC_GEN}/gt_image.cpp ${CC_GEN}/cc_loaded_scene.cpp
    PROPERTIES COMPILE_OPTIONS "-w")
endif()
