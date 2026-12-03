# Biblioteki zewnętrzne — wersjonowane w repozytorium (bez pobierania z sieci przy budowaniu).
# Licencje: patrz third_party/README.md

# Kaitai Struct C++/STL runtime 0.11 (MIT)
add_library(kaitai_runtime STATIC kaitai_runtime/kaitai/kaitaistream.cpp)
target_include_directories(kaitai_runtime PUBLIC kaitai_runtime)
target_compile_definitions(kaitai_runtime PUBLIC KS_STR_ENCODING_NONE)
set_target_properties(kaitai_runtime PROPERTIES POSITION_INDEPENDENT_CODE ON)

# tinygltf 2.9.6 (MIT) + nlohmann/json (MIT) + stb_image/stb_image_write (public domain/MIT)
# Header-only; implementacja kompilowana w jednym pliku konsumenta (TINYGLTF_IMPLEMENTATION).
add_library(tinygltf INTERFACE)
target_include_directories(tinygltf SYSTEM INTERFACE tinygltf)
