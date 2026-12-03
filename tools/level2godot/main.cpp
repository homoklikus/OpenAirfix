// level2godot — rozstawienie obiektów poziomu Airfix Dogfighter (*.level) jako scena Godota (.tscn) + JSON.
//
// Wymaga wcześniej skonwertowanych modeli (ccf2gltf) w <projekt godot>/converted/{worlds,static,dynamic,units,aircrafts}.
// Punkt zaczepienia obiektu = korzeń z pola MESH w .object (potwierdzone: docs/FILE_FORMATS.md, Etap 5).

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include <json.hpp>

#include "openairfix/formats/level.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace fs = std::filesystem;
using json = nlohmann::json;
using namespace oa::formats;

namespace {

constexpr const char* kVersion = "0.2.0";

[[noreturn]] void usage(int code) {
    std::cerr << "level2godot " << kVersion << R"( — scena Godota z poziomu Airfix Dogfighter

Użycie:
  level2godot --game <katalog_gry> --godot <katalog projektu godot> --level <ścieżka .level w archiwum> -o <wynik.tscn>
  level2godot --game <katalog_gry> --godot <katalog projektu godot> --batch <katalog w archiwum> --out-dir <katalog w projekcie>

Dla każdej sceny zapisywany jest też <wynik>.json (położenia w układzie gry i Godota, obiekty interaktywne).
Modele są szukane w <godot>/converted/<kategoria>/<nazwa>.glb (bez rozróżniania wielkości liter).
)";
    std::exit(code);
}

std::string lower(std::string s) { for (char& c : s) if (c >= 'A' && c <= 'Z') c = char(c - 'A' + 'a'); return s; }

std::string tscn_str(const std::string& s) {   // napis w pliku .tscn
    std::string o = "\"";
    for (char c : s) { if (c == '\\' || c == '"') o += '\\'; o += c; }
    return o + "\"";
}

std::string node_name(std::string s) {          // dozwolone znaki nazwy węzła
    for (char& c : s) if (c == '.' || c == ':' || c == '@' || c == '/' || c == '"' || c == '%' || c == '\\') c = '_';
    return s.empty() ? std::string("_") : s;
}

std::string hexs(const std::vector<uint8_t>& v) {
    std::string o; char b[4];
    for (uint8_t x : v) { std::snprintf(b, sizeof b, "%02x", x); o += b; }
    return o;
}

// Indeks skonwertowanych modeli: "<kategoria>/<nazwa małymi>" -> ścieżka res://
struct ModelIndex {
    std::map<std::string, std::string> res;
    explicit ModelIndex(const fs::path& godot) {
        const fs::path conv = godot / "converted";
        if (!fs::exists(conv)) return;
        for (const auto& e : fs::recursive_directory_iterator(conv)) {
            if (!e.is_regular_file() || lower(e.path().extension().string()) != ".glb") continue;
            const auto rel = fs::relative(e.path(), godot).generic_string();
            const std::string cat = lower(e.path().parent_path().filename().string());
            res.emplace(cat + "/" + lower(e.path().stem().string()), "res://" + rel);
        }
    }
    // "Game\Objects\Static\bed_kid.object" -> kategoria "static"; "Game\Worlds[\Dogfights]\x.world" -> "worlds"
    std::string find(const std::string& archive_path) const {
        std::string p = archive_path;
        std::replace(p.begin(), p.end(), '\\', '/');
        const fs::path fp(p);
        const std::string stem = lower(fp.stem().string());
        const std::string l = lower(p);
        std::string cat;
        if (l.rfind("game/worlds/", 0) == 0) cat = "worlds";
        else if (l.rfind("game/objects/", 0) == 0) cat = lower(fp.parent_path().filename().string());
        auto it = res.find(cat + "/" + stem);
        return it == res.end() ? std::string() : it->second;
    }
};

// Transformacja z układu gry do Godota/glTF: odbicie osi Z (jak ccf2gltf): p' = S p, A' = S A S.
// A — macierz kolumnowa z wierszy level_rotation (świat = v·M).
struct GodotXf { float b[3][3]; Vec3 o; };   // b[wiersz][kolumna]

GodotXf to_godot(const LevelObject& ob) {
    const Mat3 m = level_rotation(ob.angles);
    float a[3][3];   // a[wiersz][kolumna] macierzy kolumnowej: kolumna i = wiersz i z pliku
    for (int i = 0; i < 3; ++i) {
        const Vec3 r = m.row[i];
        a[0][i] = r.x; a[1][i] = r.y; a[2][i] = r.z;
    }
    GodotXf x;
    for (int r = 0; r < 3; ++r)
        for (int c = 0; c < 3; ++c) x.b[r][c] = ((r == 2) != (c == 2)) ? -a[r][c] : a[r][c];
    x.o = {ob.position.x, ob.position.y, -ob.position.z};
    return x;
}

std::string xf_str(const GodotXf& x) {
    char buf[256];
    auto f = [](float v) { return std::fabs(v) < 1e-7f ? 0.0f : v; };
    std::snprintf(buf, sizeof buf, "Transform3D(%.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g, %.6g)",
                  f(x.b[0][0]), f(x.b[0][1]), f(x.b[0][2]), f(x.b[1][0]), f(x.b[1][1]), f(x.b[1][2]),
                  f(x.b[2][0]), f(x.b[2][1]), f(x.b[2][2]), f(x.o.x), f(x.o.y), f(x.o.z));
    return buf;
}

json convert_level(const PackageSet& pk, const ModelIndex& models, const std::string& level_path, const fs::path& out_tscn) {
    const auto data = pk.read(level_path);
    if (!data) throw std::runtime_error("brak w archiwach: " + level_path);
    const Level lv = level_parse(*data);
    json rep = {{"tool", std::string("level2godot ") + kVersion}, {"level", level_path}, {"world", lv.world_path},
                {"gccs", lv.gccs}, {"unknown_chunks", lv.unknown_chunks}};

    std::vector<std::string> ext_paths;           // kolejność zasobów zewnętrznych
    std::map<std::string, int> ext_id;
    auto ext = [&](const std::string& res) {
        auto it = ext_id.find(res);
        if (it != ext_id.end()) return it->second;
        ext_paths.push_back(res);
        return ext_id[res] = int(ext_paths.size());
    };
    const std::string world_res = models.find(lv.world_path);
    std::vector<std::string> missing;
    if (world_res.empty()) missing.push_back(lv.world_path);
    else ext(world_res);

    std::ostringstream nodes;
    const std::string root = node_name(fs::path(std::string(level_path).substr(level_path.find_last_of('\\') + 1)).stem().string());
    nodes << "[node name=" << tscn_str(root) << " type=\"Node3D\"]\n"
          << "metadata/source_level = " << tscn_str(level_path) << "\n"
          << "metadata/world = " << tscn_str(lv.world_path) << "\n\n";
    if (!world_res.empty())
        nodes << "[node name=\"House\" parent=\".\" instance=ExtResource(\"" << ext_id[world_res] << "\")]\n\n";

    // Obiekty pogrupowane według pokoi
    std::vector<std::string> room_order;
    std::map<std::string, std::vector<const LevelObject*>> by_room;
    for (const auto& ob : lv.objects) {
        const std::string r = ob.room.empty() ? "_bez_pokoju" : ob.room;
        if (!by_room.count(r)) room_order.push_back(r);
        by_room[r].push_back(&ob);
    }
    nodes << "[node name=\"Rooms\" type=\"Node3D\" parent=\".\"]\n\n";
    json jobjs = json::array();
    size_t placed = 0;
    for (const auto& room : room_order) {
        const std::string rn = node_name(room);
        nodes << "[node name=" << tscn_str(rn) << " type=\"Node3D\" parent=\"Rooms\"]\n\n";
        std::map<std::string, int> used;
        for (const LevelObject* ob : by_room[room]) {
            const std::string res = models.find(ob->object_path);
            const GodotXf x = to_godot(*ob);
            std::string stem = ob->object_path.substr(ob->object_path.find_last_of('\\') + 1);
            stem = stem.substr(0, stem.find_last_of('.'));
            const std::string base = node_name(ob->kind == LevelObject::Kind::Model && !ob->name.empty() ? ob->name + "_" + stem : stem);
            const int n = ++used[base];
            const std::string nn = n == 1 ? base : base + "_" + std::to_string(n);
            json jo = {{"kind", ob->kind == LevelObject::Kind::Model ? "MODL" : "OBJE"}, {"object", ob->object_path},
                       {"room", ob->room}, {"node", "Rooms/" + rn + "/" + nn},
                       {"position_game", {ob->position.x, ob->position.y, ob->position.z}},
                       {"angles", {ob->angles.x, ob->angles.y, ob->angles.z}},
                       {"godot_transform", xf_str(x)}};
            if (ob->kind == LevelObject::Kind::Model) { jo["name"] = ob->name; jo["params"] = hexs(ob->params); }
            if (res.empty()) {
                missing.push_back(ob->object_path);
                jo["missing_model"] = true;
                nodes << "[node name=" << tscn_str(nn) << " type=\"Marker3D\" parent=" << tscn_str("Rooms/" + rn) << "]\n";
            } else {
                nodes << "[node name=" << tscn_str(nn) << " parent=" << tscn_str("Rooms/" + rn)
                      << " instance=ExtResource(\"" << ext(res) << "\")]\n";
                ++placed;
            }
            nodes << "transform = " << xf_str(x) << "\n"
                  << "metadata/level_kind = \"" << (ob->kind == LevelObject::Kind::Model ? "MODL" : "OBJE") << "\"\n"
                  << "metadata/object = " << tscn_str(ob->object_path) << "\n";
            if (ob->kind == LevelObject::Kind::Model)
                nodes << "metadata/level_name = " << tscn_str(ob->name) << "\n"
                      << "metadata/params = " << tscn_str(hexs(ob->params)) << "\n";
            nodes << "\n";
            jobjs.push_back(jo);
        }
    }

    // Obiekty interaktywne: powiązanie klasy zachowania z meshem domu (bez geometrii)
    json jia = json::array();
    if (!lv.interactives.empty()) {
        nodes << "[node name=\"Interactive\" type=\"Node\" parent=\".\"]\n\n";
        std::map<std::string, int> used;
        for (const auto& ia : lv.interactives) {
            const std::string base = node_name(ia.cls + "_" + ia.target);
            const int n = ++used[base];
            const std::string nn = n == 1 ? base : base + "_" + std::to_string(n);
            nodes << "[node name=" << tscn_str(nn) << " type=\"Node\" parent=\"Interactive\"]\n"
                  << "metadata/class = " << tscn_str(ia.cls) << "\n"
                  << "metadata/target = " << tscn_str(ia.target) << "\n"
                  << "metadata/params = " << tscn_str(hexs(ia.params)) << "\n\n";
            jia.push_back({{"class", ia.cls}, {"target", ia.target}, {"params", hexs(ia.params)}});
        }
    }

    std::ostringstream head;
    head << "[gd_scene load_steps=" << ext_paths.size() + 1 << " format=3]\n\n";
    for (size_t i = 0; i < ext_paths.size(); ++i)
        head << "[ext_resource type=\"PackedScene\" path=" << tscn_str(ext_paths[i]) << " id=\"" << i + 1 << "\"]\n";
    head << "\n";
    if (!out_tscn.parent_path().empty()) fs::create_directories(out_tscn.parent_path());
    std::ofstream(out_tscn) << head.str() << nodes.str();

    std::sort(missing.begin(), missing.end());
    missing.erase(std::unique(missing.begin(), missing.end()), missing.end());
    rep["objects"] = jobjs;
    rep["interactives"] = jia;
    rep["summary"] = {{"objects", lv.objects.size()}, {"placed", placed}, {"rooms", room_order.size()},
                      {"interactives", lv.interactives.size()}, {"models", ext_paths.size()}, {"missing", missing}};
    fs::path jp = out_tscn; jp.replace_extension(".json");
    std::ofstream(jp) << rep.dump(2) << "\n";
    return rep;
}

} // namespace

int main(int argc, char** argv) try {
    fs::path game, godot, out, out_dir;
    std::string level, batch;
    bool has_batch = false;
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto next = [&]() -> std::string { if (i + 1 >= argc) usage(2); return argv[++i]; };
        if (a == "--game") game = next();
        else if (a == "--godot") godot = next();
        else if (a == "--level") level = next();
        else if (a == "-o" || a == "--out") out = next();
        else if (a == "--batch") { batch = next(); has_batch = true; }
        else if (a == "--out-dir") out_dir = next();
        else if (a == "-h" || a == "--help") usage(0);
        else { std::cerr << "nieznany argument: " << a << "\n"; usage(2); }
    }
    if (game.empty() || godot.empty()) usage(2);
    const PackageSet pk = PackageSet::open_game_dir(game);
    const ModelIndex models(godot);
    if (models.res.empty()) throw std::runtime_error("brak modeli w " + (godot / "converted").string() + " — najpierw ccf2gltf");

    auto print = [](const json& r) {
        const auto& s = r["summary"];
        std::cout << r["level"].get<std::string>() << ": obiektów " << s["objects"] << ", rozstawionych " << s["placed"]
                  << ", pokoi " << s["rooms"] << ", interaktywnych " << s["interactives"] << ", brak modeli: " << s["missing"].size() << "\n";
        for (const auto& m : s["missing"]) std::cout << "  ! brak modelu: " << m.get<std::string>() << "\n";
    };
    if (!has_batch) {
        if (level.empty() || out.empty()) usage(2);
        print(convert_level(pk, models, level, out));
        return 0;
    }
    if (out_dir.empty()) usage(2);
    std::string prefix = normalize_path(batch);
    while (!prefix.empty() && prefix.back() == '\\') prefix.pop_back();
    prefix += '\\';
    std::set<std::string> levels, seen;
    for (const auto& a : pk.archives())
        for (const auto& e : a->entries()) {
            const std::string p = normalize_path(e.path);
            if (p.rfind(prefix, 0) == 0 && p.find('\\', prefix.size()) == std::string::npos &&
                p.size() > 6 && p.compare(p.size() - 6, 6, ".level") == 0 && seen.insert(p).second)
                levels.insert(e.path);
        }
    json summary = json::array();
    int failed = 0;
    for (const auto& l : levels) {
        std::string stem = l.substr(l.find_last_of('\\') + 1);
        stem = stem.substr(0, stem.find_last_of('.'));
        try {
            const json r = convert_level(pk, models, l, out_dir / (stem + ".tscn"));
            print(r);
            summary.push_back({{"level", l}, {"summary", r["summary"]}});
        } catch (const std::exception& e) {
            ++failed;
            std::cerr << "level2godot: " << l << ": błąd: " << e.what() << "\n";
            summary.push_back({{"level", l}, {"error", e.what()}});
        }
    }
    std::ofstream(out_dir / "levels_summary.json") << json{{"levels", summary}, {"failed", failed}}.dump(2) << "\n";
    std::cout << "level2godot: " << levels.size() << " poziomów, błędów: " << failed << "\n";
    return failed ? 2 : 0;
} catch (const std::exception& e) {
    std::cerr << "level2godot: błąd: " << e.what() << "\n";
    return 1;
}
