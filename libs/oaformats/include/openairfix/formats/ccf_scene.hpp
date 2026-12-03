#pragma once
// Sceny/modele CcFf (*.ccf) — CcLoadedScene z Cc.dll.
// Parser strukturalny: tools/cc_formats/ksy/cc_loaded_scene.ksy (wygenerowany C++).
// Ta warstwa wyciąga tylko pola, których znaczenie potwierdzono (docs/FILE_FORMATS.md).
// Współrzędne pozostają w ORYGINALNYM układzie gry (lewoskrętny, +X prawo, +Y góra, +Z przód).

#include <array>
#include <cstdint>
#include <optional>
#include <span>
#include <string>
#include <vector>

namespace oa::formats {

struct Vec3 { float x = 0, y = 0, z = 0; };
struct Mat3 { std::array<Vec3, 3> row{}; };   // 3 wektory w kolejności z pliku

struct CcfMaterial {
    uint32_t id = 0;              // identyfikator (adres obiektu w chwili zapisu)
    std::string name;             // np. "mat45"
    std::string texture;          // nazwa tekstury bez rozszerzenia (pusta = brak)
    std::optional<Vec3> color1, color2;
    std::optional<float> color_float;
    // Rodzaj powierzchni: liczba z chunka 0x2152 = pole CcMaterial +0x5c (zapis 0x10026643 w Cc.dll).
    // Etap 37: 15 = woda (tekstura „water”), 8 = niewidzialna bariera („barrier”), 13 = trawnik, 21 = podłoga…
    // Brak chunka = 0 (modele obiektów). Samoloty pomijają 8 i 15 w zderzeniu OBB (AirCraft.type 0x10007e78).
    std::optional<uint32_t> surface;
    // Etap 134: chunk 0x2150 (cc_material__a_char_a_bool_and_an_int). char_v → CcMaterial +0x3c = rodzaj
    // malowania przez CcLight::PaintObject (Cc.dll 0x10007cb0): 1 = normalne wierzchołków, 2 = normalna ściany,
    // inna ≠ 0 = bez światła, 0 = wielokąt pomijany (kolory z pliku zostają); bool_char → +0x0: ≠ 0 = trzy kolory
    // narożników (CcPolyPaintTriF), 0 = jeden kolor w środku trójkąta (CcPolyPaintFlat). Brak chunka = nullopt.
    std::optional<uint8_t> paint_mode, paint_corners;
    std::optional<uint32_t> paint_int;
};

struct CcfVertex {
    Vec3 position;
    std::optional<Vec3> normal;
};

struct CcfTriangle {
    std::array<uint32_t, 3> v{};
    uint32_t material = 0;        // = CcfMaterial::id
    bool has_uv = false;
    std::array<std::array<float, 2>, 3> uv{};
    // cc_poly_paint: kolory narożników (wypalone oświetlenie w domach). paint_type: 1 = płaski (1 kolor),
    // 3 = narożniki, 4 = narożniki + kolor ściany (czwarty pomijany). 0 = brak.
    uint32_t paint_type = 0;
    std::array<Vec3, 3> colors{};
};

struct CcfTransform {
    Vec3 position;
    Mat3 rotation;
    float scale = 1.0f;           // pole float po pozycji (zawsze 1.0 w zbadanych danych)
};

struct CcfMesh {                  // blueprint CcMesh (0x3100)
    uint32_t id = 0;
    uint32_t parent = 0;          // id rodzica (mesh wyższego LOD albo CcNull)
    std::string name, scene;      // np. "r_wing2LOD3", "build3"
    CcfTransform transform;       // absolutna w przestrzeni modelu
    std::vector<CcfVertex> vertices;
    std::vector<CcfTriangle> triangles;
};

struct CcfNull {                  // CcNull (0x4200) w sekcji blueprintów (nulls) albo instancji (instance_nulls)
    uint32_t id = 0, parent = 0;
    std::string name;
    CcfTransform transform;
    // Etap 135: chunk 0x4210 (cc_null_2__data) — dane węzła; loader gry: rozmiar → CcNull +0x15c, dane → +0x160
    // (CcRoom::LoadSceneCcf 0x1002812a). CcRoom::Freeze 0x100218e0 nie zamraża obiektów pod takim węzłem.
    uint32_t data_size = 0;
    // Etap 170: pole room (klucz pokoju, CcRoom::LoadSceneCcf 0x10028b98…0x10028bc8: brak pokoju → świat) i dane 0x4210
    uint32_t room = 0;
    std::string data;
};

struct CcfInstance {              // CcObject (0x4100) w sekcji instancji
    uint32_t id = 0;              // identyfikator instancji (adres z chwili zapisu)
    uint32_t mesh = 0;            // = CcfMesh::id (blueprint)
    uint32_t room = 0;            // = CcfRoom::id
    uint32_t parent = 0;
    int32_t portal_type = 0;      // pola nazwane przez cc-tools; znaczenie niepotwierdzone
    uint32_t portal_room = 0;
    std::string name;
    // Etap 37: chunki 0xF0B0 / 0xF0B1 = flagi CcObject +0x19a (geometria w static_bsp pokoju) / +0x19b (kolizyjny)
    // [kod, Etap 169: loader Cc 0x10028fac; CcWorld::FreezeAll 0x1002175b… bierze do statycznego BSP tylko obiekty z +0x19a
    // i +0x19b; dane allied_1: (1,1) → static_bsp, (0,1) → własne BSP 0x4101, (x,0) → poza BSP]
    bool static_bsp_flag = false, collide_flag = true;
    bool visible = true;           // bajt po some_address → CcObject +0x199 (loader Cc 0x10028dcd; Hide/Unhide 0x100151e0)
    bool has_dynamic_bsp = false;   // chunk 0x4101 (dynamiczne BSP obiektu)
    Vec3 position;
};

// Wielokąt drzewa BSP pokoju (cc_bsp_node_poly / CcBspPoly): n = e1×e2 (nieznormalizowana, w głąb bryły),
// normal = n/|n|, v0, e1, e3 = e2 − e1 (układ jak CcBspPoly +0x8/+0x14/+0x20/+0x2c/+0x38 w Cc.dll).
struct CcfBspPoly {
    Vec3 n, normal, v0, e1, e3;
    uint32_t object = 0, polygon = 0;
};

// Etap 134: CcLight (0x4300) w sekcji instancji: nazwa, u4, u4 pokój (0 = wzorzec / światło świata), u4,
// położenie (0xF040), liczba, obrót; dane światła w 0x4310 / 0x4311 (z bajtem na początku).
struct CcfLight {
    std::string name;
    uint32_t room = 0;
    Vec3 position;
    float intensity = 0, inner = 0, range = 0;   // CcLight +0x148, +0x14c, +0x150
    Vec3 color;                                  // CcLight +0x13c
    bool has_texture = false;                    // mapa światła (rzutnik) — nie maluje wierzchołków
    bool new_format = false;                     // 0x4311
    uint8_t new_flag = 0;                        // pierwszy bajt 0x4311 (znaczenie nieznane)
    // Etap 137: chunk 0xF0B0 w CcLight → +0x154 (CcRoom::LoadSceneCcf 0x10027fde): światło „statyczne” — maluje
    // przy VertexPaint (PaintRoom wymaga +0x154) i nie oświetla na bieżąco obiektów statycznych (AddAffectingLights).
    bool static_light = false;
    std::vector<uint16_t> chunk_types;           // typy chunków podrzędnych (diagnostyka)
};

struct CcfRoom {                  // CcRoom (0x1100) w sekcji pokoi (tylko domy)
    uint32_t id = 0;              // room_pointer — wskazywany przez CcfInstance::room
    std::string name;             // np. "kids_room"
    std::vector<uint32_t> static_objects;   // instancje wskazywane przez static_bsp (widoczna geometria)
    std::vector<uint32_t> portal_objects;   // instancje wskazywane przez portal_bsp (portale widoczności)
    std::vector<CcfBspPoly> static_polys, portal_polys;   // Etap 37: wielokąty obu drzew
    size_t static_bsp_nodes = 0, static_bsp_polygons = 0;
    bool fog = false;
    float fog_float_1 = 0, fog_float_2 = 0;
    Vec3 fog_color;
};

struct CcfScene {
    std::vector<CcfMaterial> materials;
    std::vector<CcfMesh> meshes;
    std::vector<CcfNull> nulls;
    std::vector<CcfInstance> instances;
    std::vector<CcfRoom> rooms;   // modele obiektów: pusta
    std::vector<CcfLight> lights; // Etap 134
    std::vector<CcfNull> instance_nulls;   // Etap 135: CcNull w sekcji instancji
    size_t instance_objects = 0;  // = instances.size()
    size_t room_chunks = 0;       // = rooms.size()

    const CcfMaterial* material(uint32_t id) const;
    const CcfMesh* mesh(uint32_t id) const;
    const CcfNull* null_node(uint32_t id) const;
    const CcfRoom* room(uint32_t id) const;
    // Instancje danego blueprintu meshu (zwykle jedna).
    std::vector<const CcfInstance*> instances_of(uint32_t mesh_id) const;
};

CcfScene ccf_load(std::span<const uint8_t> data);   // rzuca std::runtime_error

} // namespace oa::formats
