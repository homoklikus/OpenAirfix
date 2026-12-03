# GDExtension OpenAirfix (C++20, godot-cpp).
# Budowanie: cmake -S . -B build -DOPENAIRFIX_BUILD_GDEXTENSION=ON [-DOPENAIRFIX_GODOT_CPP_DIR=...]
# Uwaga: godot-cpp generuje bindingi skryptem Python (binding_generator.py) — wymóg upstreamu,
# dotyczy wyłącznie tego modułu. Rdzeń OpenAirfix (oaformats, narzędzia) nie wymaga Pythona.

set(OPENAIRFIX_GODOT_CPP_DIR "${PROJECT_SOURCE_DIR}/third_party/godot-cpp" CACHE PATH
    "Katalog godot-cpp (tag godot-4.5-stable)")
if(NOT EXISTS "${OPENAIRFIX_GODOT_CPP_DIR}/CMakeLists.txt")
  message(FATAL_ERROR "Brak godot-cpp w ${OPENAIRFIX_GODOT_CPP_DIR}.\n"
    "git clone --depth 1 --branch godot-4.5-stable https://github.com/godotengine/godot-cpp third_party/godot-cpp")
endif()

# Tylko klasy używane przez rozszerzenie (skraca kompilację godot-cpp z kilkunastu minut do ~1-2).
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/build_profile.json" CACHE PATH "" FORCE)
add_subdirectory("${OPENAIRFIX_GODOT_CPP_DIR}" "${CMAKE_BINARY_DIR}/godot-cpp" EXCLUDE_FROM_ALL)

add_library(openairfix_gdext SHARED
  src/register_types.cpp
  src/orbit_camera_3d.cpp
  src/oa_aircraft.cpp
  src/oa_mission.cpp)
# oaafs (skrypty misji) i oaformats (konwencja obrotów poziomu); biblioteki statyczne muszą być PIC.
target_link_libraries(openairfix_gdext PRIVATE godot-cpp oaafs oaformats)
# godot-cpp wyłącza wyjątki; oaformats zgłasza błędy archiwów wyjątkami — łapane w oa_mission.cpp.
set_source_files_properties(src/oa_mission.cpp PROPERTIES COMPILE_OPTIONS "-fexceptions")
get_target_property(GODOTCPP_SUFFIX godot-cpp GODOTCPP_SUFFIX)

# Biblioteka trafia do katalogu budowania; target 'openairfix_gdext_install' kopiuje ją do godot/bin.
set_target_properties(openairfix_gdext PROPERTIES
  CXX_STANDARD 20
  CXX_EXTENSIONS OFF
  CXX_VISIBILITY_PRESET hidden
  POSITION_INDEPENDENT_CODE ON
  PREFIX "lib"
  OUTPUT_NAME "openairfix${GODOTCPP_SUFFIX}")

add_custom_target(openairfix_gdext_install ALL
  COMMAND ${CMAKE_COMMAND} -E copy_if_different $<TARGET_FILE:openairfix_gdext> "${CMAKE_CURRENT_SOURCE_DIR}/../bin/"
  DEPENDS openairfix_gdext
  COMMENT "Kopiowanie GDExtension do godot/bin")
