# OpenAirfix Launcher — SDL3 + Dear ImGui (third_party/imgui), bez zależności od Godota.
set(IMGUI_DIR ${PROJECT_SOURCE_DIR}/third_party/imgui)
add_library(oa_imgui STATIC
  ${IMGUI_DIR}/imgui.cpp ${IMGUI_DIR}/imgui_draw.cpp ${IMGUI_DIR}/imgui_tables.cpp ${IMGUI_DIR}/imgui_widgets.cpp
  ${IMGUI_DIR}/backends/imgui_impl_sdl3.cpp ${IMGUI_DIR}/backends/imgui_impl_sdlrenderer3.cpp)
target_include_directories(oa_imgui SYSTEM PUBLIC ${IMGUI_DIR} ${IMGUI_DIR}/backends)
target_link_libraries(oa_imgui PUBLIC SDL3::SDL3)

add_executable(openairfix-launcher main.cpp launcher_core.cpp)
target_link_libraries(openairfix-launcher PRIVATE oa_imgui SDL3::SDL3 oaformats)
target_include_directories(openairfix-launcher SYSTEM PRIVATE ${PROJECT_SOURCE_DIR}/third_party/tinygltf)
target_compile_definitions(openairfix-launcher PRIVATE OA_SOURCE_DIR="${PROJECT_SOURCE_DIR}")
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
  target_compile_options(openairfix-launcher PRIVATE -Wall -Wextra)
  option(OPENAIRFIX_LAUNCHER_STATIC_RUNTIME "Statyczne libstdc++/libgcc (przenośna binarka)" ON)
  if(OPENAIRFIX_LAUNCHER_STATIC_RUNTIME)
    target_link_options(openairfix-launcher PRIVATE -static-libstdc++ -static-libgcc)
  endif()
endif()
install(TARGETS openairfix-launcher RUNTIME DESTINATION bin)
install(DIRECTORY ${PROJECT_SOURCE_DIR}/third_party/fonts/ DESTINATION share/openairfix/fonts)

# Ekran Narzędzia uruchamia konwertery z drzewa budowania — budujemy je razem z launcherem.
foreach(tool ccf2gltf gti2png level2godot text2json dialogue2json)
  if(TARGET ${tool})
    add_dependencies(openairfix-launcher ${tool})
  endif()
endforeach()
