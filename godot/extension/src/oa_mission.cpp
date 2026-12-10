#include <openairfix/formats/gt_image.hpp>
#include <cstring>
#include "oa_mission.h"

#include <openairfix/formats/level.hpp>
#include <openairfix/formats/up_archive.hpp>
#include <openairfix/formats/af_chunks.hpp>
#include <openairfix/formats/ccf_scene.hpp>

#include <algorithm>
#include <cctype>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <cstring>

using namespace godot;
namespace afs = openairfix::afs;

namespace openairfix {

namespace {

const char32_t kCp1252Hi[32] = {0x20AC, 0xFFFD, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160,
                                0x2039, 0x0152, 0xFFFD, 0x017D, 0xFFFD, 0xFFFD, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022,
                                0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0xFFFD, 0x017E, 0x0178};

String from_cp1252(const std::string& s) {
    String out;
    for (unsigned char c : s) {
        char32_t u = c < 0x80 ? c : c < 0xA0 ? kCp1252Hi[c - 0x80] : c;
        out += String::chr(u);
    }
    return out;
}

std::string to_cp1252(const String& s) {
    std::string out;
    for (int64_t i = 0; i < s.length(); ++i) {
        const char32_t u = s[i];
        if (u < 0x80 || (u >= 0xA0 && u < 0x100)) { out += static_cast<char>(u); continue; }
        char b = '?';
        for (int k = 0; k < 32; ++k)
            if (kCp1252Hi[k] == u) { b = static_cast<char>(0x80 + k); break; }
        out += b;
    }
    return out;
}

Variant to_variant(const afs::Value& v) {
    switch (v.type) {
        case afs::Type::Int: return v.i;
        case afs::Type::Trig: return v.i;
        case afs::Type::Float: return v.f;
        case afs::Type::Str: return from_cp1252(v.str());
        case afs::Type::Vec: return Vector3(v.v.x, v.v.y, v.v.z);
        case afs::Type::Void: break;
    }
    return Variant();
}

afs::Value from_variant(const Variant& x, afs::Type want) {
    switch (want) {
        case afs::Type::Int:
            if (x.get_type() == Variant::BOOL) return afs::Value::Int(bool(x) ? 1 : 0);
            return afs::Value::Int(x.get_type() == Variant::NIL ? 0 : int32_t(int64_t(x)));
        case afs::Type::Trig: return afs::Value::Trig(x.get_type() == Variant::NIL ? 0 : int32_t(int64_t(x)));
        case afs::Type::Float: return afs::Value::Float(x.get_type() == Variant::NIL ? 0.0f : float(double(x)));
        case afs::Type::Str: return afs::Value::Str(x.get_type() == Variant::NIL ? std::string() : to_cp1252(String(x)));
        case afs::Type::Vec: {
            const Vector3 p = x.get_type() == Variant::VECTOR3 ? Vector3(x) : Vector3();
            return afs::Value::Vector({float(p.x), float(p.y), float(p.z)});
        }
        case afs::Type::Void: break;
    }
    return afs::Value::zero(want);
}

}  // namespace

struct OaMission::Bridge : afs::Host {
    OaMission* owner = nullptr;
    afs::Value call(const afs::Builtin& fn, std::span<const afs::Value> args, afs::Process& caller) override {
        Object* h = owner->get_host();
        if (!h) return afs::Value::zero(fn.ret);
        Array a;
        for (const auto& v : args) a.push_back(to_variant(v));
        const Variant r = h->call("afs_call", String(fn.name), a, caller.id);
        return from_variant(r, fn.ret);
    }
    bool trigger_fired(std::int32_t handle) override {
        Object* h = owner->get_host();
        return h && bool(h->call("afs_trigger", handle));
    }
    void log(std::string_view line) override {
        UtilityFunctions::push_warning(String("AFS: ") + from_cp1252(std::string(line)));
    }
};

OaMission::OaMission() : bridge_(std::make_unique<Bridge>()) { bridge_->owner = this; }
OaMission::~OaMission() = default;

Object* OaMission::get_host() const { return host_obj_ ? ObjectDB::get_instance(host_obj_) : nullptr; }

bool OaMission::set_game_dir(const String& dir, const String& language) {
    packages_.reset();
    if (dir.is_empty()) return true;
    try {
        auto pk = std::make_shared<oa::formats::PackageSet>(
            oa::formats::PackageSet::open_game_dir(dir.utf8().get_data(), language.utf8().get_data()));
        if (pk->archives().empty()) return false;
        packages_ = pk;
        return true;
    } catch (const std::exception& e) {
        diagnostics_.push_back(String("Resource.up: ") + e.what());
        return false;
    }
}

// Etap 79: nazwy plików archiwum w katalogu `dir` (bez podkatalogów) z rozszerzeniem `ext` — okna edytora domu
// listują Game\Worlds\Dogfights\*.world i User\Save\Levels\*.level (GadFileListbox::ListFiles) [kod: 0x430900, 0x42f770]
PackedStringArray OaMission::list_game_files(const String& dir, const String& ext) const {
    PackedStringArray out;
    if (!packages_) return out;
    auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
    std::string pre = oa::formats::normalize_path(dir.utf8().get_data());
    if (!pre.empty() && pre.back() != '\\') pre += '\\';
    const std::string e = oa::formats::normalize_path(ext.utf8().get_data());
    for (const auto& a : pk->archives())
        for (const auto& en : a->entries()) {
            const std::string p = oa::formats::normalize_path(en.path);
            if (p.rfind(pre, 0) != 0 || p.size() < pre.size() + e.size()) continue;
            if (p.compare(p.size() - e.size(), e.size(), e) != 0) continue;
            if (p.find('\\', pre.size()) != std::string::npos) continue;
            const String n(en.path.substr(pre.size()).c_str());
            if (!out.has(n)) out.push_back(n);
        }
    // Loose files in that folder of the game directory, as the original lists the archive and the disk together.
    namespace fs = std::filesystem;
    const fs::path base = pk->game_dir();
    if (!base.empty()) {
        std::error_code ec;
        fs::path cur = base;
        std::string part;
        bool found = true;
        auto lower = [](std::string v) {
            for (auto& c : v) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
            return v;
        };
        const std::string dir_s = dir.utf8().get_data();
        for (std::size_t i = 0; i <= dir_s.size() && found; ++i) {
            if (i < dir_s.size() && dir_s[i] != '\\' && dir_s[i] != '/') { part += dir_s[i]; continue; }
            if (part.empty()) continue;
            found = false;
            for (const auto& de : fs::directory_iterator(cur, ec)) {
                const auto u = de.path().filename().u8string();
                if (de.is_directory(ec) && lower(std::string(u.begin(), u.end())) == lower(part)) {
                    cur = de.path();
                    found = true;
                    break;
                }
            }
            part.clear();
        }
        if (found && cur != base) {
            for (const auto& de : fs::directory_iterator(cur, ec)) {
                if (!de.is_regular_file(ec)) continue;
                const auto u = de.path().filename().u8string();
                const std::string name(u.begin(), u.end());
                if (name.size() < e.size() || lower(name.substr(name.size() - e.size())) != e) continue;
                bool dup = false;
                for (const String& have : out)
                    if (lower(have.utf8().get_data()) == lower(name)) { dup = true; break; }
                if (!dup) out.push_back(String::utf8(name.c_str()));
            }
        }
    }
    return out;
}

PackedStringArray OaMission::list_missions() const {
    PackedStringArray out;
    if (!packages_) return out;
    auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
    for (const auto& a : pk->archives())
        for (const auto& e : a->entries()) {
            const std::string p = oa::formats::normalize_path(e.path);
            const std::string pre = "game\\missions\\";
            if (p.rfind(pre, 0) == 0 && p.size() > 4 && p.substr(p.size() - 4) == ".afs" &&
                p.find('\\', pre.size()) == std::string::npos)
                out.push_back(String(e.path.substr(pre.size(), e.path.size() - pre.size() - 4).c_str()));
        }
    return out;
}

Dictionary OaMission::world_portals(const String& world_path) const {
    Dictionary out;
    if (!packages_) return out;
    try {
        auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
        auto w = pk->read(world_path.utf8().get_data());
        if (!w) return out;
        const auto c = oa::formats::af_parse(*w);
        const std::string ccf = c.string_of("CCFF").value_or("");
        auto bytes = pk->read(ccf);
        if (!bytes) return out;
        const auto scene = oa::formats::ccf_load(*bytes);
        Dictionary rooms;
        for (const auto& r : scene.rooms) rooms[int64_t(r.id)] = String(r.name.c_str());
        Array portals;
        for (const auto& inst : scene.instances) {
            const auto* m = scene.mesh(inst.mesh);
            const std::string name = m ? m->name : inst.name;
            if (name.find("portal") == std::string::npos && inst.portal_room == 0) continue;
            Dictionary d;
            d["name"] = String(name.c_str());
            d["room"] = int64_t(inst.room);
            d["portal_type"] = int64_t(inst.portal_type);
            d["portal_room"] = int64_t(inst.portal_room);
            if (m) {
                d["position"] = Vector3(m->transform.position.x, m->transform.position.y, m->transform.position.z);
                Vector3 sum;
                for (const auto& v : m->vertices) sum += Vector3(v.position.x, v.position.y, v.position.z);
                if (!m->vertices.empty()) sum /= double(m->vertices.size());
                d["center"] = sum;   // środek wierzchołków (w układzie meshu)
                d["axis_z"] = Vector3(m->transform.rotation.row[2].x, m->transform.rotation.row[2].y, m->transform.rotation.row[2].z);
            }
            portals.push_back(d);
        }
        out["rooms"] = rooms;
        out["portals"] = portals;
    } catch (const std::exception& e) {
        out["error"] = String(e.what());
    }
    return out;
}

// Etap 170: kolejność CcWorld::GetNextGlobalNull (Cc 0x10011840) [kod]: najpierw węzły świata (lista +0x18 świata),
// potem pokoje od listy +0x78 świata (następny +0x24), w każdym lista +0x18 pokoju (następny +0x10c). Wszystkie trzy
// listy dopisują na początek (CcNull::AttachToRoom 0x1000fed0, konstruktor CcRoom 0x10011306…0x10011320), więc kolejność
// to odwrotność wczytania: pokoje od ostatniego w pliku, węzły od ostatniego. Pokój węzła = pole room chunku 0x4200;
// klucz bez pokoju → świat (CcRoom::LoadSceneCcf 0x10028bb3…0x10028bc0). Wynik: name, room ("" = świat), data.
Array OaMission::world_global_nulls(const String& world_path) const {
    Array out;
    if (!packages_) return out;
    try {
        auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
        auto w = pk->read(world_path.utf8().get_data());
        if (!w) return out;
        const auto c = oa::formats::af_parse(*w);
        const std::string ccf = c.string_of("CCFF").value_or("");
        auto bytes = pk->read(ccf);
        if (!bytes) return out;
        const auto scene = oa::formats::ccf_load(*bytes);
        auto emit = [&](const oa::formats::CcfNull& n, const std::string& room) {
            Dictionary d;
            std::string nm = n.name;
            d["name"] = String(nm.c_str());
            d["room"] = String(room.c_str());
            PackedByteArray data;
            data.resize((int64_t)n.data.size());
            for (size_t i = 0; i < n.data.size(); ++i) data[(int64_t)i] = (uint8_t)n.data[i];
            d["data"] = data;
            out.push_back(d);
        };
        const auto& nl = scene.instance_nulls;
        for (size_t i = nl.size(); i-- > 0;)
            if (!scene.room(nl[i].room)) emit(nl[i], "");
        for (size_t r = scene.rooms.size(); r-- > 0;)
            for (size_t i = nl.size(); i-- > 0;)
                if (nl[i].room == scene.rooms[r].id) emit(nl[i], scene.rooms[r].name);
    } catch (const std::exception&) {
    }
    return out;
}

// Etap 37: geometria kolizji świata tak, jak widzi ją Cc.dll. Wielokąty static_bsp i portal_bsp każdego pokoju
// (fragmenty CcBspPoly z pliku), rodzaj powierzchni (CcMaterial +0x5c, chunk 0x2152), portale (CcObject
// portal_type 0 + portal_room) i obiekty z własnym BSP (flagi 0xF0B0/0xF0B1, chunk 0x4101).
// Układ Godota: z → −z, a po odbiciu zamiana v1↔v2, żeby n = e1×e2 dalej wskazywała w głąb bryły.
// Etap 65: hierarchia pliku CCF (modele z czytanych w locie zasobów gry): CcNull („n”) i CcMesh („m”) z nazwą rodzica
// — modele w Godocie są spłaszczone, a obiekty gry (bazy) przełączają poddrzewa węzłów (normal%d / broken%d)
Array OaMission::ccf_tree(const String& ccf_path) const {
    Array out;
    if (!packages_) return out;
    try {
        auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
        auto bytes = pk->read(ccf_path.utf8().get_data());
        if (!bytes) return out;
        const auto scene = oa::formats::ccf_load(*bytes);
        auto name_of = [&](uint32_t id) -> String {
            if (const auto* n = scene.null_node(id)) return String(n->name.c_str());
            if (const auto* m = scene.mesh(id)) return String(m->name.c_str());
            return String();
        };
        for (const auto& n : scene.nulls) {
            Dictionary d;
            d["name"] = String(n.name.c_str());
            d["kind"] = "n";
            d["parent"] = name_of(n.parent);
            out.push_back(d);
        }
        for (const auto& m : scene.meshes) {
            Dictionary d;
            d["name"] = String(m.name.c_str());
            d["kind"] = "m";
            d["parent"] = name_of(m.parent);
            out.push_back(d);
        }
    } catch (const std::exception& e) {
        UtilityFunctions::push_warning(String("ccf_tree: ") + e.what());
    }
    return out;
}

Dictionary OaMission::world_collision(const String& world_path) const {
    Dictionary out;
    if (!packages_) return out;
    try {
        auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
        auto w = pk->read(world_path.utf8().get_data());
        if (!w) return out;
        const auto c = oa::formats::af_parse(*w);
        const std::string ccf = c.string_of("CCFF").value_or("");
        auto bytes = pk->read(ccf);
        if (!bytes) return out;
        const auto scene = oa::formats::ccf_load(*bytes);
        auto G = [](const oa::formats::Vec3& v) { return Vector3(v.x, v.y, -v.z); };
        auto add = [](const oa::formats::Vec3& a, const oa::formats::Vec3& b) {
            return oa::formats::Vec3{a.x + b.x, a.y + b.y, a.z + b.z};
        };
        Array rooms;
        std::vector<uint32_t> room_ids;
        for (const auto& r : scene.rooms) {
            rooms.push_back(String(r.name.c_str()));
            room_ids.push_back(r.id);
        }
        auto room_index = [&](uint32_t id) -> int64_t {
            for (size_t i = 0; i < room_ids.size(); ++i) if (room_ids[i] == id) return int64_t(i);
            return -1;
        };
        auto inst = [&](uint32_t id) -> const oa::formats::CcfInstance* {
            for (const auto& i : scene.instances) if (i.id == id) return &i;
            return nullptr;
        };
        auto surface_of = [&](const oa::formats::CcfInstance* o, uint32_t poly) -> int64_t {
            if (!o) return 0;
            const auto* m = scene.mesh(o->mesh);
            if (!m || poly >= m->triangles.size()) return 0;
            const auto* mat = scene.material(m->triangles[poly].material);
            return mat && mat->surface ? int64_t(*mat->surface) : 0;
        };
        auto pack = [&](const std::vector<oa::formats::CcfBspPoly>& polys, bool portal_bsp) {
            Dictionary d;
            PackedVector3Array tris;
            PackedInt32Array surf, portal, objs;
            for (const auto& p : polys) {
                const auto v1 = add(p.v0, p.e1), v2 = add(v1, p.e3);
                tris.push_back(G(p.v0));
                tris.push_back(G(v2));
                tris.push_back(G(v1));
                const auto* o = inst(p.object);
                surf.push_back(int32_t(surface_of(o, p.polygon)));
                portal.push_back(o && o->portal_type == 0 ? int32_t(room_index(o->portal_room)) : -1);
                int32_t oi = -1;
                for (size_t k = 0; k < scene.instances.size(); ++k)
                    if (&scene.instances[k] == o) { oi = int32_t(k); break; }
                objs.push_back(oi);
            }
            d["tris"] = tris;
            d["surface"] = surf;
            d["portal"] = portal;
            d["object"] = objs;
            (void)portal_bsp;
            return d;
        };
        Array stat, port;
        for (const auto& r : scene.rooms) {
            stat.push_back(pack(r.static_polys, false));
            port.push_back(pack(r.portal_polys, true));
        }
        Array objects;
        for (const auto& o : scene.instances) {
            Dictionary d;
            const auto* m = scene.mesh(o.mesh);
            d["name"] = String(o.name.c_str());
            d["mesh"] = String(m ? m->name.c_str() : "");
            d["room"] = room_index(o.room);
            d["static_bsp"] = o.static_bsp_flag;
            d["collide"] = o.collide_flag;
            d["dynamic_bsp"] = o.has_dynamic_bsp;
            d["portal_type"] = int64_t(o.portal_type);
            d["portal_room"] = room_index(o.portal_room);
            // Etap 60: CcNull-przodkowie (od najbliższego, „/”)  blueprintu (łańcuch rodziców: LOD → mesh → CcNull). IaInteractive
            // przypisuje właściciela całemu poddrzewu swojego węzła (AfEngine: GetNullByName, potem vtable+0x50(uid, 1))
            {
                String owner, chain;   // chain (Etap 64): wszyscy przodkowie od najbliższego — „n:nazwa” CcNull, „m:nazwa” mesh
                uint32_t pid = m ? m->parent : 0;
                for (int guard = 0; pid != 0 && guard < 32; ++guard) {
                    if (const auto* nn = scene.null_node(pid)) {
                        owner += (owner.is_empty() ? "" : "/") + String(nn->name.c_str());
                        chain += (chain.is_empty() ? "n:" : "/n:") + String(nn->name.c_str());
                        pid = nn->parent;
                        continue;
                    }
                    const auto* pm = scene.mesh(pid);
                    if (!pm) break;
                    chain += (chain.is_empty() ? "m:" : "/m:") + String(pm->name.c_str());
                    pid = pm->parent;
                }
                d["null"] = owner;
                d["chain"] = chain;
            }
            // trójkąty obiektu w świecie: v·R·skala + t (wektory wierszowe, jak w konwersji ccf2gltf)
            if (m && o.has_dynamic_bsp && o.collide_flag && !o.static_bsp_flag) {
                PackedVector3Array tris;
                PackedInt32Array surf;
                const auto& T = m->transform;
                auto X = [&](const oa::formats::Vec3& v) {
                    oa::formats::Vec3 r;
                    r.x = T.scale * (v.x * T.rotation.row[0].x + v.y * T.rotation.row[1].x + v.z * T.rotation.row[2].x) + T.position.x;
                    r.y = T.scale * (v.x * T.rotation.row[0].y + v.y * T.rotation.row[1].y + v.z * T.rotation.row[2].y) + T.position.y;
                    r.z = T.scale * (v.x * T.rotation.row[0].z + v.y * T.rotation.row[1].z + v.z * T.rotation.row[2].z) + T.position.z;
                    return r;
                };
                for (size_t k = 0; k < m->triangles.size(); ++k) {
                    const auto& t = m->triangles[k];
                    if (t.v[0] >= m->vertices.size() || t.v[1] >= m->vertices.size() || t.v[2] >= m->vertices.size()) continue;
                    tris.push_back(G(X(m->vertices[t.v[0]].position)));
                    tris.push_back(G(X(m->vertices[t.v[2]].position)));
                    tris.push_back(G(X(m->vertices[t.v[1]].position)));
                    const auto* mat = scene.material(t.material);
                    surf.push_back(mat && mat->surface ? int32_t(*mat->surface) : 0);
                }
                d["tris"] = tris;
                d["surface"] = surf;
            }
            objects.push_back(d);
        }
        out["rooms"] = rooms;
        out["static"] = stat;
        out["portal_bsp"] = port;
        out["objects"] = objects;
    } catch (const std::exception& e) {
        out["error"] = String(e.what());
    }
    return out;
}

bool OaMission::load_script(const String& path, const PackedStringArray& include_dirs, const Dictionary& predefs) {
    vm_.reset();
    procs_.clear();
    program_.reset();
    diagnostics_.clear();
    afs::CompileOptions opt;
    for (int64_t i = 0; i < include_dirs.size(); ++i) opt.include_dirs.push_back(include_dirs[i].utf8().get_data());
    const Array keys = predefs.keys();
    for (int64_t i = 0; i < keys.size(); ++i)
        opt.predefs[String(keys[i]).utf8().get_data()] = String(predefs[keys[i]]).utf8().get_data();
    if (packages_) {
        // ścieżki z #include składane z '/' — PackageSet normalizuje separatory i wielkość liter
        auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
        opt.read_file = [pk](const std::string& p) -> std::optional<std::string> {
            auto data = pk->read(p);
            if (data) return std::string(data->begin(), data->end());
            // Etap 79: poziomy zapisane w edytorze domu leżą poza archiwum (user://Save/Levels) — katalog
            // podany bezwzględnie w include_dirs czytany z dysku (silnik: pliki User\ też są na dysku) [projekt własny]
            if (!p.empty() && p[0] == '/') {
                std::ifstream f(p, std::ios::binary);
                if (f) return std::string(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
            }
            return std::nullopt;
        };
    }
    afs::CompileResult r = afs::compile_file(path.utf8().get_data(), opt);
    for (const auto& d : r.diagnostics) diagnostics_.push_back(from_cp1252(d.to_string()));
    if (!r.ok()) return false;
    program_ = std::move(r.program);
    main_object_ = String();
    const std::string main = path.utf8().get_data();
    for (const auto& o : program_->objects)
        if (o->file == main) main_object_ = String(o->name.c_str());
    if (main_object_.is_empty() && !program_->objects.empty())
        main_object_ = String(program_->objects.back()->name.c_str());
    vm_ = std::make_unique<afs::Vm>(*program_, *bridge_);
    return true;
}

int OaMission::spawn(const String& object, const String& process) {
    if (!vm_) return 0;
    afs::Process* p = vm_->spawn(object.utf8().get_data(), process.utf8().get_data());
    if (!p) return 0;
    procs_[p->id] = p;
    return p->id;
}

bool OaMission::has_event(int pid, const String& event) const {
    auto it = procs_.find(pid);
    return it != procs_.end() && it->second->object->find_event(event.utf8().get_data()) != nullptr;
}

bool OaMission::fire_event(int pid, const String& event, const Array& args) {
    auto it = procs_.find(pid);
    if (!vm_ || it == procs_.end()) return false;
    const afs::Event* ev = it->second->object->find_event(event.utf8().get_data());
    if (!ev) return false;
    std::vector<afs::Value> a;
    for (int64_t i = 0; i < args.size() && i < int64_t(ev->params.size()); ++i)
        a.push_back(from_variant(args[i], ev->params[size_t(i)].type));
    return vm_->fire_event(*it->second, event.utf8().get_data(), a, true);
}

void OaMission::refresh(double dt) {
    if (vm_) vm_->refresh(float(dt));
}

Dictionary OaMission::get_stats() const {
    Dictionary d;
    if (!vm_) return d;
    d["threads"] = int64_t(vm_->thread_count());
    d["instructions"] = int64_t(vm_->stats().instructions);
    d["builtin_calls"] = int64_t(vm_->stats().builtin_calls);
    d["processes"] = int64_t(vm_->processes().size());
    return d;
}

Basis OaMission::game_basis(const Vector3& angles) {
    // Ta sama konwencja co level2godot (to_godot): kąty z pliku → macierz wierszowa → odbicie Z.
    const oa::formats::Mat3 m = oa::formats::level_rotation({float(angles.x), float(angles.y), float(angles.z)});
    float a[3][3];
    for (int i = 0; i < 3; ++i) {
        a[0][i] = m.row[i].x;
        a[1][i] = m.row[i].y;
        a[2][i] = m.row[i].z;
    }
    Basis b;
    for (int r = 0; r < 3; ++r)
        for (int c = 0; c < 3; ++c) b.rows[r][c] = ((r == 2) != (c == 2)) ? -a[r][c] : a[r][c];
    return b;
}

Vector3 OaMission::game_position(const Vector3& p) { return Vector3(p.x, p.y, -p.z); }

PackedByteArray OaMission::read_game_file(const String& path) const {
    PackedByteArray out;
    if (!packages_) return out;
    auto pk = std::static_pointer_cast<oa::formats::PackageSet>(packages_);
    auto data = pk->read(path.utf8().get_data());
    if (!data) return out;
    out.resize(int64_t(data->size()));
    for (size_t i = 0; i < data->size(); ++i) out.set(int64_t(i), uint8_t((*data)[i]));
    return out;
}

Ref<Image> OaMission::gti_image(const PackedByteArray& data) {
    Ref<Image> img;
    if (data.is_empty()) return img;
    std::vector<uint8_t> buf(size_t(data.size()));
    for (int64_t i = 0; i < data.size(); ++i) buf[size_t(i)] = data[i];
    try {
        auto r = oa::formats::gti_decode(std::span<const uint8_t>(buf.data(), buf.size()));
        PackedByteArray px;
        px.resize(int64_t(r.rgba.size()));
        std::memcpy(px.ptrw(), r.rgba.data(), r.rgba.size());
        img = Image::create_from_data(int32_t(r.width), int32_t(r.height), false, Image::FORMAT_RGBA8, px);
    } catch (const std::exception& e) {
        UtilityFunctions::push_warning(String("gti_image: ") + e.what());
    }
    return img;
}

void OaMission::_bind_methods() {
    ClassDB::bind_static_method("OaMission", D_METHOD("gti_image", "data"), &OaMission::gti_image);
    ClassDB::bind_static_method("OaMission", D_METHOD("game_basis", "angles"), &OaMission::game_basis);
    ClassDB::bind_static_method("OaMission", D_METHOD("game_position", "position"), &OaMission::game_position);
    ClassDB::bind_method(D_METHOD("load_script", "path", "include_dirs", "predefs"), &OaMission::load_script);
    ClassDB::bind_method(D_METHOD("get_diagnostics"), &OaMission::get_diagnostics);
    ClassDB::bind_method(D_METHOD("set_game_dir", "dir", "language"), &OaMission::set_game_dir);
    ClassDB::bind_method(D_METHOD("list_missions"), &OaMission::list_missions);
    ClassDB::bind_method(D_METHOD("list_game_files", "dir", "ext"), &OaMission::list_game_files);
    ClassDB::bind_method(D_METHOD("read_game_file", "path"), &OaMission::read_game_file);
    ClassDB::bind_method(D_METHOD("world_portals", "world_path"), &OaMission::world_portals);
    ClassDB::bind_method(D_METHOD("world_global_nulls", "world_path"), &OaMission::world_global_nulls);
    ClassDB::bind_method(D_METHOD("world_collision", "world_path"), &OaMission::world_collision);
    ClassDB::bind_method(D_METHOD("ccf_tree", "ccf_path"), &OaMission::ccf_tree);
    ClassDB::bind_method(D_METHOD("get_main_object"), &OaMission::get_main_object);
    ClassDB::bind_method(D_METHOD("spawn", "object", "process"), &OaMission::spawn);
    ClassDB::bind_method(D_METHOD("fire_event", "pid", "event", "args"), &OaMission::fire_event, DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("has_event", "pid", "event"), &OaMission::has_event);
    ClassDB::bind_method(D_METHOD("refresh", "dt"), &OaMission::refresh);
    ClassDB::bind_method(D_METHOD("set_host", "host"), &OaMission::set_host);
    ClassDB::bind_method(D_METHOD("get_host"), &OaMission::get_host);
    ClassDB::bind_method(D_METHOD("get_stats"), &OaMission::get_stats);
}

}  // namespace openairfix
