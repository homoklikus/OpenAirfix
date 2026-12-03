#pragma once
// Etap 134: odtworzenie malowania wierzchołków domu przy wczytaniu misji (Cc.dll):
// CcWorld::VertexPaint(bool cienie) 0x10011bb0 → CcLight::ClearPaint 0x10007b80, CcLight::PaintRoom 0x10007950
// → CcLight::PaintObject 0x10007cb0 → CcLight::LitPoint 0x10007760. NfMission::LoadLevel (AfEngine 0x1002e842)
// woła VertexPaint(true), bo NfMission +0x44c zapisuje tylko konstruktor (0).
#include <cstddef>
#include "openairfix/formats/ccf_scene.hpp"

namespace oa::formats {

struct VertexPaintStats {
    size_t objects = 0;            // instancje statyczne (+0x19a) pomalowane
    size_t triangles = 0;          // trójkąty z nową farbą
    size_t corners_tested = 0;     // narożniki w zasięgu światła z testem zasłonięcia
    size_t corners_shadowed = 0;   // … zasłonięte
    size_t shared_meshes = 0;      // meshe z więcej niż jedną instancją statyczną (malowana pierwsza)
    size_t rooms_not_cleared = 0;  // pokoje bez własnych świateł (farba z pliku zostaje pod światłami sąsiadów)
    size_t frozen_objects = 0;     // Etap 135: obiekty z dynamicznym BSP zamrożone przez CcRoom::Freeze (malowane, zasłaniają)
    size_t dynamic_objects = 0;    // … zostające dynamiczne (pod węzłem z danymi; zasłaniają przez PhLine +0x35)
    // Etap 137: meshe obiektów pomalowanych przy wczytaniu (statyczne po CcRoom::Freeze); obiekty pozostałe w pokojach
    // gra oświetla na bieżąco światłami pokoju od ich farby z pliku (render Cc 0x10017d63…).
    std::vector<uint32_t> painted_meshes;
    std::vector<uint32_t> runtime_lit_meshes;
};

// Zastępuje CcfTriangle::colors / paint_type trójkątów obiektów statycznych tak jak gra. shadows = argument
// VertexPaint (zasłonięcie odcinkiem światło → narożnik po wielokątach statycznego BSP pokoju światła).
VertexPaintStats ccf_vertex_paint(CcfScene& scene, bool shadows);

} // namespace oa::formats
