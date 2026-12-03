#include "openairfix/formats/ccf_vertex_paint.hpp"

#include <algorithm>
#include <cmath>
#include <map>
#include <vector>

namespace oa::formats {
namespace {

Vec3 sub(Vec3 a, Vec3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
Vec3 add(Vec3 a, Vec3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
Vec3 mul(Vec3 a, float s) { return {a.x * s, a.y * s, a.z * s}; }
Vec3 cross(Vec3 a, Vec3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
float dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }

// Wierzchołki obiektu w świecie: v.x·wiersz0 + v.y·wiersz1 + v.z·wiersz2 + położenie (PaintObject 0x10007d00);
// normalne wierzchołków: ten sam obrót × skala obiektu (+0x7c·+0x80, 0x10008634), bez normalizacji.
Vec3 rotate(const CcfTransform& t, Vec3 v) {
    return add(add(mul(t.rotation.row[0], v.x), mul(t.rotation.row[1], v.y)), mul(t.rotation.row[2], v.z));
}

struct Occluder { Vec3 a, e1, e2, n; };

// LitPoint 0x10007760: acc *= 1 − k·kolor światła; k = (d·N)/|d| przy d·N ≥ 0 i |d| < zasięg, × (zasięg − |d|)/(zasięg −
// wewn.) poza promieniem wewnętrznym (gdy zasięg ≠ FLT_MAX), × natężenie (PaintRoom 0x10007977: obcięte do 1).
void lit_point(const CcfLight& L, Vec3 p, Vec3 n, Vec3& acc) {
    const Vec3 d = sub(L.position, p);
    const float dn = dot(d, n);
    // fcomp 0 / test ah,1 (0x1000779d): wynik nieuporządkowany (NaN — normalna NaN z pliku albo trójkąt zdegenerowany)
    // ustawia C0 i jest traktowany jak d·N < 0
    if (!(dn >= 0.0f)) return;
    const float d2 = dot(d, d);
    if (!(d2 < L.range * L.range)) return;
    const float dist = std::sqrt(d2);
    float k = dn / dist;
    if (L.range != 3.40282347e38f && dist > L.inner) k *= (L.range - dist) * (1.0f / (L.range - L.inner));
    k *= std::min(L.intensity, 1.0f);
    acc = {acc.x * (1.0f - k * L.color.x), acc.y * (1.0f - k * L.color.y), acc.z * (1.0f - k * L.color.z)};
}

// PhLine::GetBspCollision 0x10038bd0 → 0x100391d0 [uproszczenie: zamiast przejścia drzewa — wszystkie wielokąty
// statycznego BSP pokoju światła; bez BSP obiektów dynamicznych (+0x35) i przejść przez portale (+0x34)].
// Wielokąt liczy się przy kierunek·normalna ≥ 0 (0x1003938d…0x10039398: `je` przy C0 = 0 → zwykła ścieżka); przy < 0
// tylko z PhLine +0x37 (malowanie przez portal; kierunek odwrócony) [kod]. Normalna BSP = −normalna ściany, więc
// zasłania ściana trafiona od strony oświetlanej; od tyłu promień przechodzi (Etap 136 — w Etapach 134–135 odwrotnie).
float segment_hit(const std::vector<Occluder>& occ, Vec3 s, Vec3 e, bool two_sided) {
    const Vec3 d = sub(e, s);
    float best = -1.0f;
    for (const auto& t : occ) {
        if (!two_sided && !(dot(d, t.n) >= 0.0f)) continue;
        const Vec3 p = cross(d, t.e2);
        const float det = dot(t.e1, p);
        if (std::fabs(det) < 1e-12f) continue;
        const float inv = 1.0f / det;
        const Vec3 q = sub(s, t.a);
        const float u = dot(q, p) * inv;
        if (u < 0.0f || u > 1.0f) continue;
        const Vec3 r = cross(q, t.e1);
        const float v = dot(d, r) * inv;
        if (v < 0.0f || u + v > 1.0f) continue;
        const float tt = dot(t.e2, r) * inv;
        if (tt < 0.0f || tt > 1.0f) continue;
        if (best < 0.0f || tt < best) best = tt;
    }
    return best;
}

Vec3 clamp01(Vec3 c) {
    return {std::clamp(c.x, 0.0f, 1.0f), std::clamp(c.y, 0.0f, 1.0f), std::clamp(c.z, 0.0f, 1.0f)};
}

} // namespace

VertexPaintStats ccf_vertex_paint(CcfScene& scene, bool shadows) {
    VertexPaintStats st;
    std::map<uint32_t, std::vector<Occluder>> occ;
    for (const auto& r : scene.rooms)
        for (const auto& p : r.static_polys) occ[r.id].push_back({p.v0, p.e1, add(p.e1, p.e3), p.normal});

    // CcWorld::FreezeAll (LoadLevel przed VertexPaint) → CcRoom::Freeze 0x100218e0: obiekt z dynamicznym BSP (+0x198),
    // którego ani on, ani żaden przodek nie jest CcNull (IsNull, vtable +0x44) z danymi węzła (+0x15c / +0x160 =
    // chunk 0x4210), traci dynamiczne BSP i staje się statyczny (+0x19a = 1); statyczne BSP pokoju jest budowane od
    // nowa z obiektów +0x19a i +0x19b (0x10021720) — więc zamrożony obiekt jest malowany i zasłania [kod]. Pozostałe
    // obiekty z dynamicznym BSP (przełączniki, drzwi z danymi węzła, rolety) zasłaniają przez PhLine +0x35 (BSP
    // obiektów dynamicznych pokoju, 0x10038c6e) [kod], ale nie są malowane. Dynamiczne BSP z chunka 0x4101 włączone
    // (+0x198 = 1) [pomiar Etapu 134–135: kolory zamrożonych obiektów w plikach = to malowanie; przy +0x198 = 0 Freeze
    // by ich nie zamroził i nie byłyby malowane]. Wielokąty obu rodzajów z trójkątów meshu: normalna BSP = (v1 − v0) × (v2 − v0), czyli
    // przeciwna do normalnej ściany — jak w statycznym BSP (pomiar Etap 134: 4883/4883).
    std::map<uint32_t, uint32_t> parent_of;
    std::map<uint32_t, bool> null_with_data;
    for (const auto& i : scene.instances) parent_of[i.id] = i.parent;
    for (const auto* list : {&scene.nulls, &scene.instance_nulls})
        for (const auto& n : *list) { parent_of[n.id] = n.parent; if (n.data_size) null_with_data[n.id] = true; }
    std::map<uint32_t, bool> frozen;
    for (const auto& i : scene.instances) {
        if (!i.has_dynamic_bsp) continue;
        bool keep = false;
        uint32_t p = i.parent;
        for (int depth = 0; p && depth < 64 && !keep; ++depth) {
            if (null_with_data.count(p)) keep = true;
            auto it = parent_of.find(p);
            p = it == parent_of.end() ? 0 : it->second;
        }
        if (!keep) { frozen[i.id] = true; ++st.frozen_objects; }
        else ++st.dynamic_objects;
        if (!i.collide_flag && !keep) continue;   // Freeze: statyczne BSP tylko z obiektów +0x19b
        const CcfMesh* m = scene.mesh(i.mesh);
        if (!m) continue;
        for (const auto& t : m->triangles) {
            Vec3 v[3];
            for (int k = 0; k < 3; ++k) v[k] = add(rotate(m->transform, m->vertices[t.v[k]].position), m->transform.position);
            const Vec3 e1 = sub(v[1], v[0]), e2 = sub(v[2], v[0]);
            occ[i.room].push_back({v[0], e1, e2, cross(e1, e2)});
        }
    }
    // PaintRoom 0x10007a1d…0x10007a43: światło maluje swój pokój (arg3 = 0) i — przez każdy portal tego pokoju (lista
    // +0xc, portal +0x13c) — pokój za portalem (arg3 = 1). Dwa portale do tego samego pokoju = dwa malowania [kod;
    // pomiar df_8]. Portal = instancja z portal_room ≠ pokój.
    std::map<uint32_t, std::vector<uint32_t>> lit_from;
    for (const auto& in : scene.instances)
        if (in.portal_room && in.room && in.portal_room != in.room) lit_from[in.portal_room].push_back(in.room);
    // VertexPaint 0x10011c3f: ClearPaint obiektów pokoju tylko, gdy pokój ma własne światła (+0x30)
    std::map<uint32_t, bool> has_lights;
    for (const auto& l : scene.lights) if (!l.has_texture) has_lights[l.room] = true;
    for (const auto& r : scene.rooms) if (!has_lights[r.id]) ++st.rooms_not_cleared;

    std::map<uint32_t, int> painted_mesh;
    for (const auto& in : scene.instances) {
        if (!in.static_bsp_flag && !frozen.count(in.id)) {   // PaintObject / ClearPaint: CcObject +0x19a
            if (in.room && scene.mesh(in.mesh)) st.runtime_lit_meshes.push_back(in.mesh);
            continue;
        }
        CcfMesh* m = nullptr;
        for (auto& mm : scene.meshes) if (mm.id == in.mesh) { m = &mm; break; }
        if (!m) continue;
        if (painted_mesh[m->id]++) { ++st.shared_meshes; continue; }
        st.painted_meshes.push_back(m->id);
        // światła świata (pokój 0, lista CcWorld +0x30), światła pokoju, światła pokoi z portalem do tego pokoju
        std::vector<std::pair<const CcfLight*, bool>> ls;   // (światło, przez portal)
        for (const auto& l : scene.lights) {
            if (l.has_texture) continue;   // światło z mapą: osobna ścieżka (rzutnik), nie maluje wierzchołków
            if (l.room == 0 || l.room == in.room) ls.push_back({&l, false});
            else for (uint32_t x : lit_from[in.room]) if (x == l.room) ls.push_back({&l, true});
        }
        const bool cleared = has_lights[in.room];
        ++st.objects;
        for (auto& t : m->triangles) {
            const CcfMaterial* mt = scene.material(t.material);
            if (!mt) continue;
            const int mode = mt->paint_mode.value_or(0);
            if (mode == 0) continue;   // +0x3c = 0: ClearPaint i PaintObject pomijają (0x10007e04)
            const bool corners = mt->paint_corners.value_or(0) != 0;   // +0x0
            Vec3 v[3], n[3];
            for (int k = 0; k < 3; ++k) {
                const auto& src = m->vertices[t.v[k]];
                v[k] = add(rotate(m->transform, src.position), m->transform.position);
                n[k] = src.normal ? mul(rotate(m->transform, *src.normal), m->transform.scale * m->transform.scale) : Vec3{};
            }
            // normalna ściany (v2 − v0) × (v1 − v0), znormalizowana (0x10007e9e…0x10007f29)
            Vec3 fn = cross(sub(v[2], v[0]), sub(v[1], v[0]));
            const float fl2 = dot(fn, fn);
            if (fl2 != 1.0f) fn = mul(fn, 1.0f / std::sqrt(fl2));
            // podstawa: istniejąca farba (wirtualna +4 farby, 0x10007f52) albo color1 materiału (+0x44)
            Vec3 out[3];
            const Vec3 c1 = mt->color1.value_or(Vec3{}), c2 = mt->color2.value_or(Vec3{});
            for (int k = 0; k < 3; ++k) out[k] = (!cleared && t.paint_type) ? t.colors[k] : c1;
            for (const auto& [L, via_portal] : ls) {
                Vec3 acc[3] = {{1, 1, 1}, {1, 1, 1}, {1, 1, 1}};
                if (!corners) {
                    // CcPolyPaintFlat (0x100092bf): środek trójkąta, normalna ściany, bez cieni
                    lit_point(*L, mul(add(add(v[0], v[1]), v[2]), 0.333333343f), fn, acc[0]);
                } else if (mode == 1 || mode == 2) {
                    for (int k = 0; k < 3; ++k) {
                        if (shadows) {
                            const Vec3 d = sub(v[k], L->position);
                            const float d2 = dot(d, d);
                            if (!(d2 < L->range * L->range)) continue;
                            ++st.corners_tested;
                            const float th = segment_hit(occ[L->room], L->position, v[k], via_portal);
                            // trafienie bliżej niż 0.1 od narożnika (|(1 − t)·d|² < 0.01, 0x100081f5) nie zasłania
                            if (th >= 0.0f) {
                                const float r = 1.0f - th;
                                if (!(r * r * d2 < 0.01f)) { ++st.corners_shadowed; continue; }
                            }
                        }
                        lit_point(*L, v[k], mode == 1 ? n[k] : fn, acc[k]);
                    }
                }   // inny tryb ≠ 0: światło nic nie dodaje (0x10008041 → 0x10008d0f)
                const int nc = corners ? 3 : 1;
                for (int k = 0; k < nc; ++k) {
                    // 0x10008d0f…0x1000927e: wynik = 1 − (1 − podstawa)(1 − color2·(1 − acc)), obcięty do [0, 1]
                    const Vec3 l = {(1 - acc[k].x) * c2.x, (1 - acc[k].y) * c2.y, (1 - acc[k].z) * c2.z};
                    out[k] = clamp01({1 - (1 - out[k].x) * (1 - l.x), 1 - (1 - out[k].y) * (1 - l.y), 1 - (1 - out[k].z) * (1 - l.z)});
                }
            }
            if (!corners) out[1] = out[2] = out[0];
            for (int k = 0; k < 3; ++k) t.colors[k] = out[k];
            t.paint_type = corners ? 3u : 1u;   // gra: CcPolyPaintTriF (0x10014110) / CcPolyPaintFlat (0x10013a20); w pliku zapisane jako 3 / 1
            ++st.triangles;
        }
    }
    // mesh pomalowany wygrywa (wspólny blueprint z obiektem statycznym)
    std::vector<uint32_t> lit;
    for (uint32_t id : st.runtime_lit_meshes)
        if (!painted_mesh.count(id) && std::find(lit.begin(), lit.end(), id) == lit.end()) lit.push_back(id);
    st.runtime_lit_meshes = lit;
    return st;
}

} // namespace oa::formats
