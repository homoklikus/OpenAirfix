#include "openairfix/formats/ccf_scene.hpp"

#include <algorithm>
#include <stdexcept>
#include <string>

#include <kaitai/kaitaistream.h>
#include "cc_loaded_scene.h"

namespace oa::formats {
namespace {

using S = cc_loaded_scene_t;
using Chunk = S::chunk_t;

template <typename T>
T* as(const Chunk* c, S::chunk_t::chunk_type_t expected) {
    if (!c || c->type() != expected)
        throw std::runtime_error("ccf: nieoczekiwany typ chunka " +
                                 std::to_string(c ? int(c->type()) : -1) + ", oczekiwano " +
                                 std::to_string(int(expected)));
    return static_cast<T*>(c->data());
}

std::string str_of(const Chunk* c) {
    return as<S::cc_string_t>(c, Chunk::CHUNK_TYPE_CC_NAME__STRING)->value();
}

// cc_name: pole "prefix" = nazwa obiektu, pole "name" = nazwa sceny (np. "build3")
void name_of(const Chunk* c, std::string& object, std::string& scene) {
    auto* n = as<S::cc_name_t>(c, Chunk::CHUNK_TYPE_CC_NAME);
    object = str_of(n->prefix());
    scene = str_of(n->name());
}

Vec3 vec_of(const Chunk* c) {
    auto* v = as<S::cc_coord_3d_t>(c, Chunk::CHUNK_TYPE_CC_COORD_3D);
    return {v->x(), v->y(), v->z()};
}

Vec3 color_of(const Chunk* c) {
    auto* v = as<S::cc_color_flt_t>(c, Chunk::CHUNK_TYPE_CC_COLOR_FLT);
    return {v->red(), v->green(), v->blue()};
}

Mat3 mat_of(const Chunk* wrapped) {
    auto* w = as<S::cc_coord_3d_wrapped_t>(wrapped, Chunk::CHUNK_TYPE_CC_COORD_3D_WRAPPED);
    auto* t = as<S::cc_coord_3d_but_three_times_t>(w->data(), Chunk::CHUNK_TYPE_CC_COORD_3D_BUT_THREE_TIMES);
    Mat3 m;
    for (size_t i = 0; i < 3; ++i) m.row[i] = vec_of(t->coords()->at(i).get());
    return m;
}

CcfMaterial read_material(const Chunk* c) {
    auto* m = as<S::cc_material_t>(c, Chunk::CHUNK_TYPE_CC_MATERIAL);
    CcfMaterial out;
    std::string scene;
    name_of(m->name(), out.name, scene);
    out.id = m->some_int();
    for (const auto& sub : *m->chunks()) {
        switch (sub->type()) {
        case Chunk::CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE:
            out.texture = str_of(static_cast<S::cc_material__set_texture_t*>(sub->data())->name());
            break;
        case Chunk::CHUNK_TYPE_CC_MATERIAL__SOME_COLORS_AND_A_FLOAT: {
            auto* d = static_cast<S::cc_material__some_colors_and_a_float_t*>(sub->data());
            out.color1 = color_of(d->color_1());
            out.color2 = color_of(d->color_2());
            out.color_float = d->float_v();
            break;
        }
        case Chunk::CHUNK_TYPE_CC_MATERIAL__A_CHAR_A_BOOL_AND_AN_INT: {
            auto* d = static_cast<S::cc_material__a_char_a_bool_and_an_int_t*>(sub->data());
            out.paint_mode = d->char_v();
            out.paint_corners = d->bool_char();
            out.paint_int = d->int_v();
            break;
        }
        case Chunk::CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_TWO_FLOATS:
            out.surface = static_cast<S::cc_material__an_int_and_two_floats_t*>(sub->data())->int_v();
            break;
        default: break;   // pozostałe pola materiału: znaczenie nieznane (OPEN_QUESTIONS)
        }
    }
    return out;
}

CcfMesh read_mesh(const Chunk* c) {
    auto* m = as<S::cc_mesh_t>(c, Chunk::CHUNK_TYPE_CC_MESH);
    CcfMesh out;
    name_of(m->name(), out.name, out.scene);
    out.id = m->int_v();
    out.parent = m->int_2();
    out.transform.position = vec_of(m->coord());
    out.transform.scale = m->float_v();
    out.transform.rotation = mat_of(m->something());
    for (const auto& sub : *m->chunks()) {
        if (sub->type() == Chunk::CHUNK_TYPE_CC_VERTEX) {
            auto* v = static_cast<S::cc_vertex_t*>(sub->data());
            CcfVertex vx;
            vx.position = vec_of(v->chunk());
            for (const auto& vs : *v->chunks())
                if (vs->type() == Chunk::CHUNK_TYPE_CC_COORD_3D && !vx.normal) vx.normal = vec_of(vs.get());
            out.vertices.push_back(vx);
        } else if (sub->type() == Chunk::CHUNK_TYPE_CC_POLYGON) {
            auto* p = static_cast<S::cc_polygon_t*>(sub->data());
            CcfTriangle t;
            t.v = {p->unknwon_int_1(), p->unknwon_int_2(), p->unknwon_int_3()};
            t.material = p->material_reference();
            for (const auto& ps : *p->chunks()) {
                if (ps->type() == Chunk::CHUNK_TYPE_CC_POLY_PAINT) {
                    auto* pp = static_cast<S::cc_poly_paint_t*>(ps->data());
                    std::vector<Vec3> cols;
                    for (const auto& c : *pp->colors())
                        if (c->type() == Chunk::CHUNK_TYPE_CC_COLOR_FLT) cols.push_back(color_of(c.get()));
                    if (!cols.empty()) {
                        t.paint_type = static_cast<uint32_t>(pp->color_type());
                        for (size_t k = 0; k < 3; ++k) t.colors[k] = cols[cols.size() >= 3 ? k : 0];
                    }
                    continue;
                }
                if (ps->type() != Chunk::CHUNK_TYPE_CC_POLYGON__MAPPING_COORD) continue;
                auto* uv = static_cast<S::cc_polygon__mapping_coord_t*>(ps->data());
                t.has_uv = true;
                t.uv = {{{uv->coord_1_float_1(), uv->coord_1_float_2()},
                         {uv->coord_2_float_1(), uv->coord_2_float_2()},
                         {uv->coord_3_float_1(), uv->coord_3_float_2()}}};
            }
            out.triangles.push_back(t);
        }
    }
    return out;
}

CcfNull read_null(const Chunk* c) {
    auto* n = as<S::cc_null_2_t>(c, Chunk::CHUNK_TYPE_CC_NULL_2);
    CcfNull out;
    std::string scene;
    name_of(n->name(), out.name, scene);
    out.id = n->world_maybe();
    out.parent = n->some_address();
    out.room = n->room();
    out.transform.position = vec_of(n->coord());
    out.transform.scale = n->float_v();
    out.transform.rotation = mat_of(n->unknown_chunk());
    for (const auto& sub : *n->chunks())
        if (sub->type() == Chunk::CHUNK_TYPE_CC_NULL_2__DATA)
        {
            out.data_size = static_cast<S::cc_null_2__data_t*>(sub->data())->size();
            out.data = static_cast<S::cc_null_2__data_t*>(sub->data())->data();
        }
    return out;
}

// Drzewo BSP pokoju: zbiera identyfikatory instancji z wielokątów węzłów (cc_bsp_node_poly.int_2).
Vec3 vec_any(const Chunk* c) {
    while (c && c->type() == Chunk::CHUNK_TYPE_CC_COORD_3D_WRAPPED)
        c = static_cast<S::cc_coord_3d_wrapped_t*>(c->data())->data();
    return vec_of(c);
}

void collect_bsp(const Chunk* tree_chunk, std::vector<uint32_t>& objects, size_t& nodes, size_t& polys,
                 std::vector<CcfBspPoly>* out_polys = nullptr) {
    auto* tree = static_cast<S::cc_bsp_tree_t*>(tree_chunk->data());
    std::vector<const Chunk*> stack;
    for (const auto& n : *tree->nodes()) stack.push_back(n.get());
    std::vector<uint32_t> seen;
    while (!stack.empty()) {
        const Chunk* c = stack.back();
        stack.pop_back();
        if (!c || c->type() != Chunk::CHUNK_TYPE_CC_BSP_NODE) continue;
        auto* n = static_cast<S::cc_bsp_node_t*>(c->data());
        ++nodes;
        if (n->has_node_1()) stack.push_back(n->node_1());
        if (n->has_node_2()) stack.push_back(n->node_2());
        for (const auto& pn : *n->poly_nodes()) {
            if (pn->type() != Chunk::CHUNK_TYPE_CC_BSP_NODE_POLY) continue;
            ++polys;
            // int_2 = instancja (CcObject), int_1 = indeks wielokąta w jej meshu — potwierdzone na allied_1:
            // 4891/4891 wielokątów BSP (docs/FILE_FORMATS.md)
            auto* bp = static_cast<S::cc_bsp_node_poly_t*>(pn->data());
            const uint32_t obj = bp->int_2();
            if (out_polys && bp->coords()->size() == 5) {
                CcfBspPoly q;
                q.n = vec_any(bp->coords()->at(0).get());
                q.normal = vec_any(bp->coords()->at(1).get());
                q.v0 = vec_any(bp->coords()->at(2).get());
                q.e1 = vec_any(bp->coords()->at(3).get());
                q.e3 = vec_any(bp->coords()->at(4).get());
                q.object = obj;
                q.polygon = bp->int_1();
                out_polys->push_back(q);
            }
            if (std::find(seen.begin(), seen.end(), obj) == seen.end()) seen.push_back(obj);
        }
    }
    objects.insert(objects.end(), seen.begin(), seen.end());
}

CcfRoom read_room(const Chunk* c) {
    auto* r = as<S::cc_room_t>(c, Chunk::CHUNK_TYPE_CC_ROOM);
    CcfRoom out;
    std::string scene;
    name_of(r->name(), out.name, scene);
    out.id = r->room_pointer();
    for (const auto& sub : *r->chunks()) {
        if (sub->type() == Chunk::CHUNK_TYPE_STATIC_BSP)
            collect_bsp(sub.get(), out.static_objects, out.static_bsp_nodes, out.static_bsp_polygons, &out.static_polys);
        else if (sub->type() == Chunk::CHUNK_TYPE_PORTAL_BSP) {
            size_t n = 0, p = 0;
            collect_bsp(sub.get(), out.portal_objects, n, p, &out.portal_polys);
        } else if (sub->type() == Chunk::CHUNK_TYPE_CC_FOG) {
            auto* f = static_cast<S::cc_fog_t*>(sub->data());
            out.fog = f->fog_bool() != 0;
            out.fog_float_1 = f->float_1();
            out.fog_float_2 = f->float_2();
            out.fog_color = color_of(f->color());
        }
    }
    return out;
}

CcfInstance read_instance(const Chunk* c) {
    auto* o = as<S::cc_object_t>(c, Chunk::CHUNK_TYPE_CC_OBJECT);
    CcfInstance out;
    std::string scene;
    name_of(o->name(), out.name, scene);
    out.id = o->world_maybe();
    out.mesh = o->mesh();
    out.room = o->room();
    out.parent = o->some_address();
    out.portal_type = o->portal_type();
    out.portal_room = o->portal_room();
    out.visible = o->some_bool() != 0;   // Etap 173: +0x199 (zapis Cc 0x10026e97, odczyt 0x10028dcd)
    out.position = vec_any(o->coord());
    for (const auto& sub : *o->chunks()) {
        if (sub->type() == Chunk::CHUNK_TYPE_CC_OBJECT__BOOL_1)
            out.static_bsp_flag = static_cast<S::cc_object__bool_1_t*>(sub->data())->bool_v() != 0;
        else if (sub->type() == Chunk::CHUNK_TYPE_CC_OBJECT__BOOL_2)
            out.collide_flag = static_cast<S::cc_object__bool_2_t*>(sub->data())->bool_v() != 0;
        else if (sub->type() == Chunk::CHUNK_TYPE_CC_OBJECT__SOME_BSP)
            out.has_dynamic_bsp = true;
    }
    return out;
}

CcfLight read_light(const Chunk* c) {
    auto* l = as<S::cc_light_t>(c, Chunk::CHUNK_TYPE_CC_LIGHT);
    CcfLight out;
    std::string scene;
    name_of(l->name(), out.name, scene);
    out.room = l->room_reference();
    out.position = vec_any(l->coord());
    for (const auto& sub : *l->chunks()) {
        out.chunk_types.push_back(static_cast<uint16_t>(sub->type()));
        if (sub->type() == Chunk::CHUNK_TYPE_CC_OBJECT__BOOL_1)
            out.static_light = static_cast<S::cc_object__bool_1_t*>(sub->data())->bool_v() != 0;
        if (sub->type() == Chunk::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP) {
            auto* d = static_cast<S::cc_light__set_lightmap_t*>(sub->data());
            out.intensity = d->float_1(); out.color = color_of(d->color());
            out.inner = d->float_2(); out.range = d->float_3();
            out.has_texture = !d->_is_null_texture_name();
            continue;
        }
        if (sub->type() == Chunk::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP_NEW) {
            auto* d = static_cast<S::cc_light__set_lightmap_new_t*>(sub->data());
            out.new_format = true; out.new_flag = d->bool_v();
            out.intensity = d->float_1(); out.color = color_of(d->color());
            out.inner = d->float_2(); out.range = d->float_3();
            out.has_texture = !d->_is_null_texture_name();
            continue;
        }
    }
    return out;
}

} // namespace

const CcfRoom* CcfScene::room(uint32_t id) const {
    for (const auto& r : rooms) if (r.id == id) return &r;
    return nullptr;
}
std::vector<const CcfInstance*> CcfScene::instances_of(uint32_t mesh_id) const {
    std::vector<const CcfInstance*> out;
    for (const auto& i : instances) if (i.mesh == mesh_id) out.push_back(&i);
    return out;
}

const CcfMaterial* CcfScene::material(uint32_t id) const {
    for (const auto& m : materials) if (m.id == id) return &m;
    return nullptr;
}
const CcfMesh* CcfScene::mesh(uint32_t id) const {
    for (const auto& m : meshes) if (m.id == id) return &m;
    return nullptr;
}
const CcfNull* CcfScene::null_node(uint32_t id) const {
    for (const auto& n : nulls) if (n.id == id) return &n;
    return nullptr;
}

CcfScene ccf_load(std::span<const uint8_t> data) {
    std::string buf(reinterpret_cast<const char*>(data.data()), data.size());
    kaitai::kstream ks(buf);
    S scene(&ks);
    CcfScene out;
    auto* root = as<S::root_t>(scene.root(), Chunk::CHUNK_TYPE_ROOT);
    for (const auto& top : *root->chunks()) {
        switch (top->type()) {
        case Chunk::CHUNK_TYPE_ROOT_ROOMS:
            for (const auto& r : *static_cast<S::root_rooms_t*>(top->data())->rooms())
                if (r->type() == Chunk::CHUNK_TYPE_CC_ROOM) out.rooms.push_back(read_room(r.get()));
            out.room_chunks = out.rooms.size();
            break;
        case Chunk::CHUNK_TYPE_ROOT_MATERIALS:
            for (const auto& m : *static_cast<S::root_materials_t*>(top->data())->materials())
                out.materials.push_back(read_material(m.get()));
            break;
        case Chunk::CHUNK_TYPE_ROOT_BLUEPRINTS:
            for (const auto& b : *static_cast<S::root_blueprints_t*>(top->data())->chunks()) {
                if (b->type() == Chunk::CHUNK_TYPE_CC_MESH) out.meshes.push_back(read_mesh(b.get()));
                else if (b->type() == Chunk::CHUNK_TYPE_CC_NULL_2) out.nulls.push_back(read_null(b.get()));
            }
            break;
        case Chunk::CHUNK_TYPE_ROOT_INSTANCES:
            for (const auto& i : *static_cast<S::root_instances_t*>(top->data())->chunks())
                if (i->type() == Chunk::CHUNK_TYPE_CC_OBJECT) out.instances.push_back(read_instance(i.get()));
                else if (i->type() == Chunk::CHUNK_TYPE_CC_LIGHT) out.lights.push_back(read_light(i.get()));
                else if (i->type() == Chunk::CHUNK_TYPE_CC_NULL_2) out.instance_nulls.push_back(read_null(i.get()));
            out.instance_objects = out.instances.size();
            break;
        default: break;
        }
    }
    return out;
}

} // namespace oa::formats
