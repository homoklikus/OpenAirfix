// ccf2gltf — konwersja modelu silnika UDS CC (*.ccf) z Airfix Dogfighter do glTF 2.0 (GLB).
//
// Czyta bezpośrednio z archiwów gry (Resource.up), bez rozpakowywania.
// Konwencje i ograniczenia: docs/FILE_FORMATS.md (sekcja CcFf) i docs/CONVERSION_PLAN.md.

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <optional>
#include <set>
#include <string>
#include <tuple>
#include <vector>

#define TINYGLTF_IMPLEMENTATION
#define TINYGLTF_NO_EXTERNAL_IMAGE
#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include <tiny_gltf.h>

#include "openairfix/formats/af_chunks.hpp"
#include "openairfix/formats/ccf_scene.hpp"
#include "openairfix/formats/ccf_vertex_paint.hpp"
#include "openairfix/formats/gt_image.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace fs = std::filesystem;
using json = nlohmann::json;
using namespace oa::formats;

namespace {

constexpr const char* kVersion = "0.7.4";

struct Options {
    fs::path game_dir;
    std::string object_path;   // np. Game\Objects\AirCrafts\AcSpitfire.object
    std::string ccf_path;      // alternatywnie bezpośrednio .ccf
    std::string texture_dir;   // wymagane przy --ccf
    std::vector<std::string> texture_path_before;   // 0.7.0 (Etap 176): katalogi szukane PRZED texture_dir (GtTextureGroup)
    std::string skin;          // podkatalog wariantu malowania (np. BrownBlue); pusty = z .object
    bool all_lods = false;
    bool keep_portals = false;    // domy: portale widoczności (portal_bsp) są domyślnie pomijane
    bool prelit = true;           // domy: kolory narożników (cc_poly_paint) jako COLOR_0 + materiał bez oświetlenia
    bool vertex_paint = true;     // domy (0.6.0): kolory narożników przeliczone jak przy wczytaniu misji (VertexPaint(true))
    bool file_colors = false;     // 0.6.9 (Etap 175): edytor — kolory z pliku (edytor nie woła VertexPaint), flagi jak w misji
    std::string frame = "actor";  // "actor": względem węzła thirdperson (układ aktora); "scene": surowy układ pliku
    std::string root;             // 0.7.4 (Etap 259): korzeń eksportu zamiast MESH z .object (np. „destroyed” — plan
                                  // zniszczonego modelu, AfVehicle +0x3d8 / skórka +0x2c)
    fs::path out;
    fs::path report;
    std::string batch_dir;        // tryb wsadowy: katalog w archiwum z plikami .object
    fs::path out_dir;
};

[[noreturn]] void usage(int code) {
    std::cerr <<
R"(ccf2gltf )" << kVersion << R"( — konwersja modelu CCF (Airfix Dogfighter) do GLB

Użycie:
  ccf2gltf --game <katalog_gry> --object <ścieżka .object lub .world w archiwum> -o <wynik.glb> [opcje]
  ccf2gltf --game <katalog_gry> --ccf <ścieżka .ccf> --textures <katalog tekstur> -o <wynik.glb> [opcje]
  ccf2gltf --game <katalog_gry> --batch <katalog .object w archiwum> --out-dir <katalog> [opcje]

Opcje:
  --skin <nazwa>      wariant malowania: podkatalog obok katalogu tekstur (np. BrownBlue, GreyGreen)
  --all-lods          eksportuj także niższe poziomy szczegółowości (domyślnie: tylko najwyższy)
  --keep-portals      zachowaj portale widoczności domu (wskazywane przez portal_bsp pokoi)
  --no-prelit         nie używaj wypalonych kolorów narożników (cc_poly_paint) — zwykłe oświetlenie
  --no-vertex-paint   domy: kolory narożników z pliku zamiast przeliczonych jak gra przy wczytaniu misji
  --texture-path-before <k1;k2>  katalogi tekstur szukane przed --textures (jak lista ścieżek GtTextureGroup:
                      Cc 0x10046c30 sprawdza katalogi w kolejności dodania, nowy na końcu — 0x10046e00)
  --file-colors       domy dla edytora: kolory z pliku (edytor nie maluje świata), ccf_runtime_lit jak w misji
                      (CcWorld::VertexPaint(true): światła pokoi z cieniami BSP)
  --frame actor|scene układ wynikowy: actor (domyślnie) = względem węzła 'thirdperson' z .object (MESH),
                      nos samolotu w +Z glTF; scene = surowy układ pliku CCF (diagnostyka)
  --root <węzeł>      korzeń eksportu zamiast MESH z .object / „thirdperson” (np. destroyed — plan modelu
                      zniszczonego; układ aktora względem tego węzła)
  --report <plik>     raport diagnostyczny JSON (domyślnie: <wynik>.report.json)

Przykład:
  ccf2gltf --game "/gry/Airfix Dogfighter" --object "Game\Objects\AirCrafts\AcSpitfire.object" -o spitfire.glb
  ccf2gltf --game "/gry/Airfix Dogfighter" --batch "Game\Objects\AirCrafts" --out-dir aircraft/
)";
    std::exit(code);
}

Options parse_args(int argc, char** argv) {
    Options o;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        auto next = [&]() -> std::string { if (i + 1 >= argc) usage(2); return argv[++i]; };
        if (a == "--game") o.game_dir = next();
        else if (a == "--object") o.object_path = next();
        else if (a == "--ccf") o.ccf_path = next();
        else if (a == "--textures") o.texture_dir = next();
        else if (a == "--texture-path-before") {   // katalogi rozdzielone ';' — kolejność listy ścieżek grupy tekstur
            std::string v = next(), cur;
            for (char ch : v + ";") { if (ch == ';') { if (!cur.empty()) o.texture_path_before.push_back(cur); cur.clear(); } else cur += ch; }
        }
        else if (a == "--skin") o.skin = next();
        else if (a == "--all-lods") o.all_lods = true;
        else if (a == "--keep-portals") o.keep_portals = true;
        else if (a == "--no-prelit") o.prelit = false;
        else if (a == "--no-vertex-paint") o.vertex_paint = false;
        else if (a == "--file-colors") o.file_colors = true;
        else if (a == "--frame") { o.frame = next(); if (o.frame != "actor" && o.frame != "scene") usage(2); }
        else if (a == "--batch") o.batch_dir = next();
        else if (a == "--out-dir") o.out_dir = next();
        else if (a == "-o" || a == "--out") o.out = next();
        else if (a == "--report") o.report = next();
        else if (a == "--root") o.root = next();
        else if (a == "-h" || a == "--help") usage(0);
        else { std::cerr << "nieznany argument: " << a << "\n"; usage(2); }
    }
    if (!o.batch_dir.empty()) {
        if (o.game_dir.empty() || o.out_dir.empty() || !o.object_path.empty() || !o.ccf_path.empty()) usage(2);
        return o;
    }
    if (o.game_dir.empty() || o.out.empty() || (o.object_path.empty() == o.ccf_path.empty())) usage(2);
    if (!o.ccf_path.empty() && o.texture_dir.empty()) usage(2);
    if (o.report.empty()) o.report = fs::path(o.out.string() + ".report.json");
    return o;
}

// ---------------------------------------------------------------- konwersja układu współrzędnych
// Gra: układ lewoskrętny. W układzie aktora (węzeł 'thirdperson') każdy samolot ma nos w -Z,
// lewą stronę w +X, górę w +Y (potwierdzone na 14/14 samolotach, docs/FILE_FORMATS.md).
// glTF: prawoskrętny, +Y góra, +Z przód zasobu, +X = lewa strona zasobu.
// Odbicie osi Z: p' = S p, n' = S n, R' = S R S, gdzie S = diag(1, 1, -1)
// => nos w +Z, lewa strona w +X — zgodnie z konwencją glTF.
Vec3 mirror(Vec3 v) { return {v.x, v.y, -v.z}; }

Vec3 sub(Vec3 a, Vec3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
Vec3 add(Vec3 a, Vec3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
Vec3 cross(Vec3 a, Vec3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
float dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
float len(Vec3 a) { return std::sqrt(dot(a, a)); }
Vec3 norm(Vec3 a) { float l = len(a); return l > 0 ? Vec3{a.x / l, a.y / l, a.z / l} : a; }
bool finite(Vec3 a) { return std::isfinite(a.x) && std::isfinite(a.y) && std::isfinite(a.z); }
// Normalna z pliku jest używana tylko, gdy jest skończona i niezerowa (pliki oryginalne zawierają NaN,
// np. śmigło AcStuka) — w przeciwnym razie liczona z sąsiednich trójkątów.
bool usable_normal(const std::optional<Vec3>& n) { return n && finite(*n) && len(*n) > 1e-6f; }

// Macierz kolumnowa 3x3 (c[col][row]).
struct M3 { float c[3][3]; };

// Konwencja D3D (wektory wierszowe): v_świat = v_lok * M, wiersze pliku = obrazy osi lokalnych.
// Dla macierzy diagonalnych (wszystkie meshe Spitfire'a) konwencja nie ma znaczenia.
M3 to_column_matrix(const Mat3& file) {
    M3 m{};
    for (int i = 0; i < 3; ++i) {
        const Vec3 r = file.row[i];
        m.c[i][0] = r.x; m.c[i][1] = r.y; m.c[i][2] = r.z;
    }
    return m;
}

M3 mirror_matrix(const M3& a) {      // S A S
    M3 m = a;
    for (int col = 0; col < 3; ++col)
        for (int row = 0; row < 3; ++row)
            if ((col == 2) != (row == 2)) m.c[col][row] = -m.c[col][row];
    return m;
}

float det(const M3& m) {
    auto e = [&](int r, int c) { return m.c[c][r]; };
    return e(0,0)*(e(1,1)*e(2,2)-e(1,2)*e(2,1)) - e(0,1)*(e(1,0)*e(2,2)-e(1,2)*e(2,0)) + e(0,2)*(e(1,0)*e(2,1)-e(1,1)*e(2,0));
}

bool is_diagonal(const Mat3& m) {
    const float eps = 1e-4f;
    return std::fabs(m.row[0].y) < eps && std::fabs(m.row[0].z) < eps && std::fabs(m.row[1].x) < eps &&
           std::fabs(m.row[1].z) < eps && std::fabs(m.row[2].x) < eps && std::fabs(m.row[2].y) < eps;
}

std::array<double, 4> quat_from(const M3& m) {   // (x, y, z, w)
    auto e = [&](int r, int c) { return double(m.c[c][r]); };
    double tr = e(0,0) + e(1,1) + e(2,2), x, y, z, w;
    if (tr > 0) { double s = std::sqrt(tr + 1.0) * 2; w = 0.25 * s; x = (e(2,1) - e(1,2)) / s; y = (e(0,2) - e(2,0)) / s; z = (e(1,0) - e(0,1)) / s; }
    else if (e(0,0) > e(1,1) && e(0,0) > e(2,2)) { double s = std::sqrt(1.0 + e(0,0) - e(1,1) - e(2,2)) * 2; w = (e(2,1) - e(1,2)) / s; x = 0.25 * s; y = (e(0,1) + e(1,0)) / s; z = (e(0,2) + e(2,0)) / s; }
    else if (e(1,1) > e(2,2)) { double s = std::sqrt(1.0 + e(1,1) - e(0,0) - e(2,2)) * 2; w = (e(0,2) - e(2,0)) / s; x = (e(0,1) + e(1,0)) / s; y = 0.25 * s; z = (e(1,2) + e(2,1)) / s; }
    else { double s = std::sqrt(1.0 + e(2,2) - e(0,0) - e(1,1)) * 2; w = (e(1,0) - e(0,1)) / s; x = (e(0,2) + e(2,0)) / s; y = (e(1,2) + e(2,1)) / s; z = 0.25 * s; }
    double l = std::sqrt(x*x + y*y + z*z + w*w);
    return {x / l, y / l, z / l, w / l};
}

Vec3 apply(const M3& m, Vec3 v) {
    return {m.c[0][0]*v.x + m.c[1][0]*v.y + m.c[2][0]*v.z,
            m.c[0][1]*v.x + m.c[1][1]*v.y + m.c[2][1]*v.z,
            m.c[0][2]*v.x + m.c[1][2]*v.y + m.c[2][2]*v.z};
}

json vec_json(Vec3 v) { return json::array({v.x, v.y, v.z}); }
json mat_json(const Mat3& m) { return json::array({vec_json(m.row[0]), vec_json(m.row[1]), vec_json(m.row[2])}); }
std::string hex(uint32_t v) { char b[16]; std::snprintf(b, sizeof b, "0x%08x", v); return b; }

// ---------------------------------------------------------------- budowanie glTF
struct GltfBuilder {
    tinygltf::Model model;
    std::vector<unsigned char>& buf;
    explicit GltfBuilder() : buf((model.buffers.emplace_back(), model.buffers.back().data)) {}

    int view(const void* data, size_t bytes, int target) {
        while (buf.size() % 4) buf.push_back(0);
        tinygltf::BufferView bv;
        bv.buffer = 0;
        bv.byteOffset = buf.size();
        bv.byteLength = bytes;
        if (target) bv.target = target;
        const auto* p = static_cast<const unsigned char*>(data);
        buf.insert(buf.end(), p, p + bytes);
        model.bufferViews.push_back(bv);
        return int(model.bufferViews.size() - 1);
    }

    int accessor_vec(const std::vector<float>& data, int comps, bool minmax) {
        tinygltf::Accessor a;
        a.bufferView = view(data.data(), data.size() * sizeof(float), TINYGLTF_TARGET_ARRAY_BUFFER);
        a.componentType = TINYGLTF_COMPONENT_TYPE_FLOAT;
        a.count = data.size() / comps;
        a.type = comps == 3 ? TINYGLTF_TYPE_VEC3 : TINYGLTF_TYPE_VEC2;
        if (minmax) {
            a.minValues.assign(comps, 1e30); a.maxValues.assign(comps, -1e30);
            for (size_t i = 0; i < data.size(); ++i) {
                a.minValues[i % comps] = std::min(a.minValues[i % comps], double(data[i]));
                a.maxValues[i % comps] = std::max(a.maxValues[i % comps], double(data[i]));
            }
        }
        model.accessors.push_back(a);
        return int(model.accessors.size() - 1);
    }

    int accessor_indices(const std::vector<uint32_t>& idx, uint32_t vertex_count) {
        tinygltf::Accessor a;
        if (vertex_count <= 0xFFFF) {
            std::vector<uint16_t> s(idx.begin(), idx.end());
            a.bufferView = view(s.data(), s.size() * 2, TINYGLTF_TARGET_ELEMENT_ARRAY_BUFFER);
            a.componentType = TINYGLTF_COMPONENT_TYPE_UNSIGNED_SHORT;
        } else {
            a.bufferView = view(idx.data(), idx.size() * 4, TINYGLTF_TARGET_ELEMENT_ARRAY_BUFFER);
            a.componentType = TINYGLTF_COMPONENT_TYPE_UNSIGNED_INT;
        }
        a.count = idx.size();
        a.type = TINYGLTF_TYPE_SCALAR;
        model.accessors.push_back(a);
        return int(model.accessors.size() - 1);
    }
};

struct AlphaCoverage { size_t texels = 0, translucent = 0; int min_alpha = 255; bool binary = true; };

// Próbkuje kanał alfa w środkach tekseli leżących wewnątrz trójkątów UV (zawijanie REPEAT).
AlphaCoverage alpha_coverage(const RgbaImage& img, const std::vector<std::array<std::array<float, 2>, 3>>& tris) {
    AlphaCoverage c;
    const int W = int(img.width), H = int(img.height);
    for (const auto& t : tris) {
        float x[3], y[3];
        for (int k = 0; k < 3; ++k) { x[k] = t[k][0] * W; y[k] = t[k][1] * H; }
        const int x0 = int(std::floor(std::min({x[0], x[1], x[2]}))), x1 = int(std::ceil(std::max({x[0], x[1], x[2]})));
        const int y0 = int(std::floor(std::min({y[0], y[1], y[2]}))), y1 = int(std::ceil(std::max({y[0], y[1], y[2]})));
        const float area = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0]);
        auto sample = [&](int px, int py) {
            const int sx = ((px % W) + W) % W, sy = ((py % H) + H) % H;
            const int a = img.rgba[(size_t(sy) * W + sx) * 4 + 3];
            ++c.texels;
            c.min_alpha = std::min(c.min_alpha, a);
            if (a < 255) { ++c.translucent; if (a != 0) c.binary = false; }
        };
        bool any = false;
        if (std::fabs(area) > 1e-6f)
            for (int py = y0; py < y1; ++py)
                for (int px = x0; px < x1; ++px) {
                    const float cx = px + 0.5f, cy = py + 0.5f;
                    const float w0 = (x[1] - cx) * (y[2] - cy) - (x[2] - cx) * (y[1] - cy);
                    const float w1 = (x[2] - cx) * (y[0] - cy) - (x[0] - cx) * (y[2] - cy);
                    const float w2 = (x[0] - cx) * (y[1] - cy) - (x[1] - cx) * (y[0] - cy);
                    if ((w0 >= 0 && w1 >= 0 && w2 >= 0) || (w0 <= 0 && w1 <= 0 && w2 <= 0)) { sample(px, py); any = true; }
                }
        if (!any)   // trójkąt mniejszy niż teksel: próbka w środku ciężkości
            sample(int(std::floor((x[0] + x[1] + x[2]) / 3)), int(std::floor((y[0] + y[1] + y[2]) / 3)));
    }
    return c;
}

M3 transpose(const M3& a) {
    M3 m{};
    for (int c = 0; c < 3; ++c) for (int r = 0; r < 3; ++r) m.c[c][r] = a.c[r][c];
    return m;
}

M3 mul(const M3& a, const M3& b) {   // a*b (macierze kolumnowe)
    M3 m{};
    for (int c = 0; c < 3; ++c)
        for (int r = 0; r < 3; ++r) {
            float v = 0;
            for (int k = 0; k < 3; ++k) v += a.c[k][r] * b.c[c][k];
            m.c[c][r] = v;
        }
    return m;
}

// Transformacja węzła po konwersji: x' = a * x + t (macierz kolumnowa, przestrzeń glTF).
struct Xf { M3 a; Vec3 t; float scale = 1.0f; };

// Układ wynikowy. Transformacje w CCF są absolutne (przestrzeń sceny pliku). W trybie "actor"
// wyrażamy je względem węzła thirdperson: x_aktor = A_tp^T (x_scena - t_tp).
struct Frame {
    bool actor = false;
    M3 tp_inv{};      // A_tp^T
    Vec3 tp_t{};
    Xf convert(const CcfTransform& t) const {
        M3 a = to_column_matrix(t.rotation);
        Vec3 p = t.position;
        if (actor) { a = mul(tp_inv, a); p = apply(tp_inv, sub(p, tp_t)); }
        return {mirror_matrix(a), mirror(p), t.scale};
    }
};

void set_trs(tinygltf::Node& node, const Xf& x) {
    const Vec3 p = x.t;
    if (std::fabs(p.x) > 1e-7f || std::fabs(p.y) > 1e-7f || std::fabs(p.z) > 1e-7f) node.translation = {p.x, p.y, p.z};
    const auto q = quat_from(x.a);
    if (std::fabs(q[3]) < 0.999999) node.rotation = {q[0], q[1], q[2], q[3]};
    if (x.scale != 1.0f) node.scale = {x.scale, x.scale, x.scale};
}

// Warianty malowania: podkatalogi katalogu modelu (rodzica TEXU), które zawierają pliki .gti.
std::vector<std::string> find_skins(const PackageSet& pk, const std::string& tex_dir) {
    std::string d = normalize_path(tex_dir);
    while (!d.empty() && d.back() == '\\') d.pop_back();
    const auto cut = d.find_last_of('\\');
    if (cut == std::string::npos) return {};
    const std::string model_dir = d.substr(0, cut + 1), texu = d.substr(cut + 1);
    std::set<std::string> out;
    for (const auto& a : pk.archives())
        for (const auto& e : a->entries()) {
            const std::string p = normalize_path(e.path);
            if (p.rfind(model_dir, 0) != 0 || p.size() < 4 || p.compare(p.size() - 4, 4, ".gti") != 0) continue;
            const std::string rest = p.substr(model_dir.size());
            const auto sl = rest.find('\\');
            if (sl == std::string::npos || rest.find('\\', sl + 1) != std::string::npos) continue;
            const std::string sub = rest.substr(0, sl);
            if (sub == texu) continue;
            // oryginalna wielkość liter
            const std::string orig = e.path.substr(e.path.size() - rest.size(), sl);
            out.insert(orig);
        }
    return {out.begin(), out.end()};
}


// Konwersja jednego modelu. Rzuca std::runtime_error. Zwraca raport (zapisany też do opt.report).
json convert_one(const Options& opt, const PackageSet& pk) {
    json report;
    report["tool"] = std::string("ccf2gltf ") + kVersion;
    std::vector<std::string> warnings;
    report["packages"] = json::array();
    for (const auto& a : pk.archives()) report["packages"].push_back(a->file().filename().string());

    // --- źródło: .object (CCFF + TEXU) albo bezpośrednio .ccf
    std::string ccf_path = opt.ccf_path, tex_dir = opt.texture_dir, model_name;
    if (!opt.object_path.empty()) {
        auto obj = pk.read(opt.object_path);
        if (!obj) throw std::runtime_error("brak w archiwach: " + opt.object_path);
        AfContainer c = af_parse(*obj);
        ccf_path = c.string_of("CCFF").value_or("");
        tex_dir = c.string_of("TEXU").value_or("");
        report["object"] = {{"path", opt.object_path}, {"root", c.root_tag}, {"CCFF", ccf_path}, {"TEXU", tex_dir},
                            {"TYPE", c.string_of("TYPE").value_or("")}, {"MESH", c.string_of("MESH").value_or("")}};
        if (ccf_path.empty()) throw std::runtime_error(".object bez chunka CCFF");
    }
    model_name = fs::path(normalize_path(ccf_path)).filename().string();
    {   // nazwa z oryginalną wielkością liter
        std::string p = ccf_path; std::replace(p.begin(), p.end(), '\\', '/');
        model_name = fs::path(p).stem().string();
    }
    if (!opt.skin.empty()) {   // wariant: podkatalog obok katalogu tekstur
        std::string d = tex_dir;
        while (!d.empty() && (d.back() == '\\' || d.back() == '/')) d.pop_back();
        auto cut = d.find_last_of("\\/");
        tex_dir = (cut == std::string::npos ? std::string() : d.substr(0, cut + 1)) + opt.skin + "\\";
    }
    if (!tex_dir.empty() && tex_dir.back() != '\\' && tex_dir.back() != '/') tex_dir += "\\";

    auto ccf_bytes = pk.read(ccf_path);
    if (!ccf_bytes) throw std::runtime_error("brak w archiwach: " + ccf_path);
    CcfScene scene_rw = ccf_load(*ccf_bytes);
    // 0.6.0 (Etap 134): gra przy każdym wczytaniu misji maluje wierzchołki domu od nowa (NfMission::LoadLevel
    // AfEngine 0x1002e842 → CcWorld::VertexPaint(true), Cc.dll 0x10011bb0); kolory z pliku = ten sam wzór bez cieni.
    std::set<uint32_t> runtime_lit;   // 0.6.3: meshe oświetlane przez grę na bieżąco (obiekty niestatyczne w pokojach)
    if (opt.vertex_paint && !scene_rw.rooms.empty() && !scene_rw.lights.empty()) {
        // 0.6.9: przy --file-colors malowana jest kopia — tylko po zbiór obiektów oświetlanych na bieżąco
        CcfScene painted_copy;
        if (opt.file_colors) painted_copy = scene_rw;
        const VertexPaintStats vs = ccf_vertex_paint(opt.file_colors ? painted_copy : scene_rw, true);
        runtime_lit.insert(vs.runtime_lit_meshes.begin(), vs.runtime_lit_meshes.end());
        report["vertex_paint"] = {{"shadows", true}, {"file_colors", opt.file_colors}, {"objects", vs.objects}, {"triangles", vs.triangles},
                                  {"corners_tested", vs.corners_tested}, {"corners_shadowed", vs.corners_shadowed},
                                  {"shared_meshes", vs.shared_meshes}, {"rooms_not_cleared", vs.rooms_not_cleared},
                                  {"frozen_objects", vs.frozen_objects}, {"dynamic_objects", vs.dynamic_objects},
                                  {"runtime_lit_meshes", vs.runtime_lit_meshes.size()}};
    }
    const CcfScene& scene = scene_rw;
    {   // 0.6.7: obiekty z bajtem widoczności 0 (+0x199) — do raportu
        json hid = json::array();
        for (const auto& i : scene.instances) if (!i.visible) hid.push_back(i.name);
        report["instances_hidden"] = hid;
        report["instances_total"] = scene.instances.size();
        json im = json::array();   // kolejność obiektów w pliku (SetRoom przy wczytaniu) → siatka
        for (const auto& i : scene.instances) im.push_back(i.mesh);
        report["instances_mesh_order"] = im;
        json mo = json::array();
        for (const auto& m : scene.meshes) mo.push_back(m.id);
        report["meshes_order"] = mo;
    }
    // 0.5.0 (Etap 67): dane instancji INS3 węzłów CcNull. Rekord „INS3” leży w bloku węzła (znacznik 0x4200, rozmiar
    // u32; zaraz po nim 0xf010 → 0xf020: długość u32 i nazwa); klasa: +4 (0x40 bajtów), parametr: +0x84 (0x20 bajtów).
    // Silnik tworzy obiekt dla węzła-właściciela (AfEngine 0x1002b150) — zapis w extras pozwala grze w Godocie
    // odtworzyć te obiekty bez archiwum gry.
    std::map<std::string, std::pair<std::string, std::string>> ins3_of;
    {
        const auto& d = *ccf_bytes;
        auto u32 = [&](size_t o) { return uint32_t(d[o]) | uint32_t(d[o + 1]) << 8 | uint32_t(d[o + 2]) << 16 | uint32_t(d[o + 3]) << 24; };
        auto cstr = [&](size_t o, size_t n) {
            std::string r;
            for (size_t k = 0; k < n && o + k < d.size() && d[o + k]; ++k) r += char(d[o + k]);
            return r;
        };
        for (size_t i = 0; i + 0xa4 < d.size(); ++i) {
            if (d[i] != 'I' || d[i + 1] != 'N' || d[i + 2] != 'S' || d[i + 3] != '3') continue;
            const size_t lo = i > 0x1000 ? i - 0x1000 : 0;
            for (size_t j = i >= 6 ? i - 6 : 0; j > lo; --j) {
                if (d[j] == 0x00 && d[j + 1] == 0x42 && j + 26 < d.size() && d[j + 6] == 0x10 && d[j + 7] == 0xf0 &&
                    d[j + 12] == 0x20 && d[j + 13] == 0xf0 && j + 6 + u32(j + 2) > i) {
                    const uint32_t n = u32(j + 18);
                    if (n > 0 && n < 0x40) ins3_of[cstr(j + 22, n)] = {cstr(i + 4, 0x40), cstr(i + 0x84, 0x20)};
                    break;
                }
            }
        }
    }
    auto parent_name = [&](uint32_t id) -> std::string {
        if (const CcfNull* pn = scene.null_node(id)) return pn->name;
        if (const CcfMesh* pm = scene.mesh(id)) return pm->name;
        return std::string();
    };
    // --- korzeń obiektu: węzeł (CcNull albo CcMesh) o nazwie z pola MESH w .object.
    //     Samoloty/jednostki: "thirdperson" (CcNull); meble: nazwa meshu. Plik .ccf może zawierać też inne
    //     obiekty — eksportujemy tylko poddrzewo korzenia. Pusty MESH -> "thirdperson" -> jedyny węzeł bez rodzica.
    std::map<uint32_t, uint32_t> parent_of;
    for (const auto& m : scene.meshes) parent_of[m.id] = m.parent;
    for (const auto& n : scene.nulls) parent_of[n.id] = n.parent;
    uint32_t root_id = 0;
    bool root_found = false;
    const CcfTransform* root_tf = nullptr;
    std::string root_name = report.contains("object") ? report["object"]["MESH"].get<std::string>() : std::string();
    std::string root_how = "MESH";
    if (root_name.empty()) { root_name = "thirdperson"; root_how = "default:thirdperson"; }
    if (!opt.root.empty()) { root_name = opt.root; root_how = "option:--root"; }
    auto find_named = [&](const std::string& nm) {
        for (const auto& n : scene.nulls) if (normalize_path(n.name) == normalize_path(nm)) { root_id = n.id; root_tf = &n.transform; return std::string("CcNull"); }
        for (const auto& m : scene.meshes) if (normalize_path(m.name) == normalize_path(nm)) { root_id = m.id; root_tf = &m.transform; return std::string("CcMesh"); }
        return std::string();
    };
    std::string root_kind = find_named(root_name);
    if (root_kind.empty()) {   // jedyny węzeł, którego rodzic nie istnieje w pliku
        std::vector<std::string> tops;
        for (const auto& [id, par] : parent_of) if (!parent_of.count(par)) {
            if (const CcfMesh* m = scene.mesh(id)) tops.push_back(m->name);
            else if (const CcfNull* n = scene.null_node(id)) tops.push_back(n->name);
        }
        if (tops.size() == 1) { root_how = "fallback:single_top_level_node"; root_name = tops[0]; root_kind = find_named(root_name); }
    }
    root_found = !root_kind.empty();
    auto in_subtree = [&](uint32_t id) {
        if (!root_found) return true;
        for (int i = 0; i < 64; ++i) {
            if (id == root_id) return true;
            auto it = parent_of.find(id);
            if (it == parent_of.end()) return false;
            id = it->second;
        }
        return false;
    };

    // --- układ wynikowy: aktor (względem korzenia obiektu) albo scena
    Frame frame;
    {
        json jf = {{"requested", opt.frame}, {"root_node", root_name}, {"root_kind", root_kind}, {"root_selected_by", root_how}};
        if (opt.frame == "actor" && root_found) {
            frame.actor = true;
            frame.tp_inv = transpose(to_column_matrix(root_tf->rotation));
            frame.tp_t = root_tf->position;
            jf["used"] = "actor";
            jf["root_position"] = vec_json(root_tf->position);
            jf["root_rotation_rows"] = mat_json(root_tf->rotation);
        } else {
            jf["used"] = "scene";
            const bool is_house = report.contains("object") && report["object"].value("root", "") == "HOUS";
            if (is_house) jf["note"] = "dom (.world) — układ sceny domu";
            else if (opt.frame == "actor") warnings.push_back("brak korzenia '" + root_name + "' — eksport w układzie sceny");
        }
        if (root_how.rfind("fallback", 0) == 0) warnings.push_back("korzeń wybrany zastępczo: " + root_name + " (" + root_how + ")");
        report["frame"] = jf;
    }
    report["skins"] = find_skins(pk, opt.skin.empty() ? tex_dir : std::string(report.value("object", json::object()).value("TEXU", tex_dir)));

    report["source"] = {{"ccf", ccf_path}, {"bytes", ccf_bytes->size()}, {"texture_dir", tex_dir},
                        {"materials", scene.materials.size()}, {"meshes", scene.meshes.size()},
                        {"nulls", scene.nulls.size()}, {"instance_objects", scene.instance_objects},
                        {"room_chunks", scene.room_chunks}};

    // --- LOD. Mesh podrzędny wobec meshu jest niższym poziomem szczegółowości rodzica, gdy:
    //     (a) nazwa kończy się na "LOD<n>" z n >= 2 albo na samo "LOD" (po odcięciu sufiksu kopii "_<cyfry>"), lub
    //     (b) ma transformację identyczną z rodzicem i mniej trójkątów niż rodzic (np. literówka "rocket2OD2").
    //     Pozostałe meshe podrzędne to części obiektu (np. słupki łóżka) i są eksportowane.
    //     Weryfikacja reguły: docs/FILE_FORMATS.md (Etap 3).
    auto same_transform = [](const CcfTransform& a, const CcfTransform& b) {
        const float e = 1e-4f;
        auto eq = [&](Vec3 x, Vec3 y) { return std::fabs(x.x - y.x) < e && std::fabs(x.y - y.y) < e && std::fabs(x.z - y.z) < e; };
        return eq(a.position, b.position) && eq(a.rotation.row[0], b.rotation.row[0]) &&
               eq(a.rotation.row[1], b.rotation.row[1]) && eq(a.rotation.row[2], b.rotation.row[2]);
    };
    auto lod_suffix = [](const std::string& name) -> int {   // -1 brak, 0 "LOD" bez numeru, n
        std::string s = normalize_path(name);
        {   // sufiks kopii "_<cyfry>" (np. "shell3LOD2_1")
            size_t k = s.size();
            while (k > 0 && std::isdigit(static_cast<unsigned char>(s[k - 1]))) --k;
            if (k > 0 && k < s.size() && s[k - 1] == '_' && k >= 4) {
                const std::string base = s.substr(0, k - 1);
                size_t d2 = base.size();
                while (d2 > 0 && std::isdigit(static_cast<unsigned char>(base[d2 - 1]))) --d2;
                if (d2 >= 3 && base.compare(d2 - 3, 3, "lod") == 0) s = base;
            }
        }
        size_t e = s.size(), d = e;
        while (d > 0 && std::isdigit(static_cast<unsigned char>(s[d - 1]))) --d;
        if (d < 3 || s.compare(d - 3, 3, "lod") != 0) return -1;
        return d == e ? 0 : std::stoi(s.substr(d));
    };
    auto lod_criterion = [&](const CcfMesh& m) -> std::string {   // "" = nie LOD
        const CcfMesh* p = scene.mesh(m.parent);
        if (!p) return {};
        const int n = lod_suffix(m.name);
        if (n == 0 || n >= 2) return "name";
        if (same_transform(m.transform, p->transform) && m.triangles.size() < p->triangles.size()) return "same_transform_fewer_triangles";
        return {};
    };
    auto is_lod_link = [&](const CcfMesh& m) { return !lod_criterion(m).empty(); };
    auto lod_level = [&](const CcfMesh& m) {
        int lvl = 0; const CcfMesh* c = &m;
        while (lvl < 16 && is_lod_link(*c)) { ++lvl; c = scene.mesh(c->parent); }
        return lvl;
    };
    // --- pokoje i portale (tylko domy). Portal = mesh, którego instancja jest wskazywana przez portal_bsp pokoju.
    std::map<uint32_t, std::string> portal_mesh;   // mesh -> pokój, z którego portal_bsp pochodzi odwołanie
    {
        std::map<uint32_t, uint32_t> inst_mesh;
        for (const auto& i : scene.instances) inst_mesh[i.id] = i.mesh;
        json jrooms = json::array();
        for (const auto& r : scene.rooms) {
            json portals = json::array();
            for (uint32_t obj : r.portal_objects) {
                auto it = inst_mesh.find(obj);
                if (it == inst_mesh.end()) { warnings.push_back("pokój " + r.name + ": portal_bsp wskazuje nieznaną instancję " + hex(obj)); continue; }
                portal_mesh[it->second] = r.name;
                if (const CcfMesh* m = scene.mesh(it->second)) portals.push_back(m->name);
            }
            size_t members = 0;
            for (const auto& i : scene.instances) if (i.room == r.id) ++members;
            jrooms.push_back({{"name", r.name}, {"id", hex(r.id)}, {"instances", members},
                              {"static_bsp_objects", r.static_objects.size()}, {"static_bsp_nodes", r.static_bsp_nodes},
                              {"static_bsp_polygons", r.static_bsp_polygons}, {"portals", portals},
                              {"fog", {{"enabled", r.fog}, {"float_1", r.fog_float_1}, {"float_2", r.fog_float_2}, {"color", vec_json(r.fog_color)}}}});
        }
        if (!scene.rooms.empty()) report["rooms"] = jrooms;
    }
    auto room_of_mesh = [&](uint32_t mesh_id) -> std::string {
        for (const CcfInstance* i : scene.instances_of(mesh_id))
            if (const CcfRoom* r = scene.room(i->room)) return r->name;
        return {};
    };
    auto exportable = [&](const CcfMesh& m) {
        if (!opt.keep_portals && portal_mesh.count(m.id)) return false;
        return in_subtree(m.id) && (opt.all_lods || lod_level(m) == 0);
    };

    // --- statystyki źródła (wszystkie meshe)
    size_t src_v = 0, src_t = 0;
    for (const auto& m : scene.meshes) { src_v += m.vertices.size(); src_t += m.triangles.size(); }
    report["source"]["vertices_total"] = src_v;
    report["source"]["triangles_total"] = src_t;

    // --- wybór nawinięcia: zgodność normalnej geometrycznej (po konwersji) z zapisanymi normalnymi
    size_t agree_012 = 0, agree_021 = 0, tested = 0;
    std::map<std::string, std::pair<size_t, size_t>> per_mesh_agree;
    for (const auto& m : scene.meshes)
        for (const auto& t : m.triangles) {
            if (t.v[0] >= m.vertices.size() || t.v[1] >= m.vertices.size() || t.v[2] >= m.vertices.size()) continue;
            const auto &a = m.vertices[t.v[0]], &b = m.vertices[t.v[1]], &c = m.vertices[t.v[2]];
            if (!usable_normal(a.normal) || !usable_normal(b.normal) || !usable_normal(c.normal)) continue;
            Vec3 pa = mirror(a.position), pb = mirror(b.position), pc = mirror(c.position);
            Vec3 g = cross(sub(pb, pa), sub(pc, pa));
            if (len(g) < 1e-12f) continue;
            Vec3 n = add(add(mirror(*a.normal), mirror(*b.normal)), mirror(*c.normal));
            ++tested;
            if (dot(g, n) > 0) { ++agree_012; ++per_mesh_agree[m.name].first; }
            else { ++agree_021; ++per_mesh_agree[m.name].second; }
        }
    const bool swap_winding = agree_021 > agree_012;
    report["winding"] = {{"tested_triangles", tested}, {"agree_as_stored_after_mirror", agree_012},
                         {"agree_reversed_after_mirror", agree_021},
                         {"chosen", swap_winding ? "reversed (0,2,1)" : "as stored (0,1,2)"},
                         {"agreement_ratio", tested ? double(std::max(agree_012, agree_021)) / tested : 0.0}};
    for (const auto& [name, ag] : per_mesh_agree) {
        const size_t dis = swap_winding ? ag.first : ag.second;
        if (dis) report["winding"]["disagreeing_by_mesh"][name] = dis;
    }

    // --- materiały i tekstury
    GltfBuilder gb;
    tinygltf::Model& M = gb.model;
    M.asset.version = "2.0";
    M.asset.generator = std::string("OpenAirfix ccf2gltf ") + kVersion;
    {
        tinygltf::Sampler s;
        s.magFilter = TINYGLTF_TEXTURE_FILTER_LINEAR;
        s.minFilter = TINYGLTF_TEXTURE_FILTER_LINEAR_MIPMAP_LINEAR;
        s.wrapS = s.wrapT = TINYGLTF_TEXTURE_WRAP_REPEAT;
        M.samplers.push_back(s);
    }
    // --- materiały z wypalonym oświetleniem: wszystkie ich trójkąty (w eksportowanych meshach) mają cc_poly_paint
    std::map<uint32_t, std::pair<size_t, size_t>> paint_stats;   // materiał -> (trójkąty, z kolorami)
    for (const auto& m : scene.meshes)
        if (exportable(m))
            for (const auto& t : m.triangles) { auto& ps = paint_stats[t.material]; ++ps.first; if (t.paint_type) ++ps.second; }
    auto prelit_material = [&](uint32_t id) {
        if (!opt.prelit) return false;
        auto it = paint_stats.find(id);
        return it != paint_stats.end() && it->second.second > 0 && it->second.first == it->second.second;
    };
    size_t mixed_paint_materials = 0;
    for (const auto& [id, ps] : paint_stats) if (ps.second > 0 && ps.second < ps.first) ++mixed_paint_materials;
    {
        bool any_unlit = false;
        for (const auto& [id, ps] : paint_stats) any_unlit |= prelit_material(id);
        if (any_unlit) M.extensionsUsed.push_back("KHR_materials_unlit");
        size_t painted = 0, total = 0;
        for (const auto& [id, ps] : paint_stats) { total += ps.first; painted += ps.second; }
        report["prelit"] = {{"enabled", opt.prelit}, {"painted_triangles", painted}, {"triangles", total},
                            {"mixed_materials", mixed_paint_materials}};
        report["portals_excluded"] = opt.keep_portals ? 0 : portal_mesh.size();
    }
    std::set<uint32_t> used_materials;
    for (const auto& m : scene.meshes)
        if (exportable(m))
            for (const auto& t : m.triangles) used_materials.insert(t.material);

    // Trójkąty UV używane przez każdy materiał (do ustalenia trybu alfa z faktycznie próbkowanych pikseli)
    std::map<uint32_t, std::vector<std::array<std::array<float, 2>, 3>>> uv_tris;
    for (const auto& m : scene.meshes)
        if (exportable(m))
            for (const auto& t : m.triangles) if (t.has_uv) uv_tris[t.material].push_back(t.uv);
    std::map<std::string, RgbaImage> decoded;     // nazwa tekstury -> obraz
    std::map<std::string, int> texture_index;   // nazwa tekstury -> indeks textures[]
    std::map<uint32_t, int> material_index;     // id materiału CCF -> indeks materials[]
    json jmats = json::array();
    for (const auto& cm : scene.materials) {
        if (!used_materials.count(cm.id)) continue;
        tinygltf::Material gm;
        gm.name = cm.name;
        gm.pbrMetallicRoughness.metallicFactor = 0.0;    // silnik bez PBR: materiał matowy, niemetaliczny
        gm.pbrMetallicRoughness.roughnessFactor = 1.0;
        json jm = {{"id", hex(cm.id)}, {"name", cm.name}, {"texture", cm.texture}};
        // color2 = kolor rozproszenia (w materiałach z teksturą zawsze ~biały; bez tekstury: np. czarne karabiny
        // AuJunker86). Wartości z silnika są w przestrzeni gamma -> glTF wymaga liniowych.
        if (cm.color2) {
            auto lin = [](float c) { c = std::clamp(c, 0.0f, 1.0f); return c <= 0.04045f ? c / 12.92f : std::pow((c + 0.055f) / 1.055f, 2.4f); };
            gm.pbrMetallicRoughness.baseColorFactor = {lin(cm.color2->x), lin(cm.color2->y), lin(cm.color2->z), 1.0};
        }
        if (cm.color1) jm["color1"] = vec_json(*cm.color1);
        if (cm.color2) jm["color2"] = vec_json(*cm.color2);
        if (cm.color_float) jm["color_float"] = *cm.color_float;
        if (!cm.texture.empty()) {
            int ti = -1;
            if (auto it = texture_index.find(cm.texture); it != texture_index.end()) ti = it->second;
            else {
                std::string gti_path = tex_dir + cm.texture + ".gti";
                auto gti = decltype(pk.read(gti_path)){};
                // 0.7.0: GtTextureGroup::Load (Cc 0x10046c30) szuka „%s\%s.gti” w katalogach grupy po kolei
                for (std::string d : opt.texture_path_before) {
                    if (!d.empty() && d.back() != '\\' && d.back() != '/') d += "\\";
                    if ((gti = pk.read(d + cm.texture + ".gti"))) { gti_path = d + cm.texture + ".gti"; break; }
                }
                if (!gti) gti = pk.read(gti_path);
                jm["texture_file"] = gti_path;
                if (!gti) {
                    warnings.push_back("brak tekstury " + gti_path + " (materiał " + cm.name + ")");
                } else {
                    RgbaImage img = gti_decode(*gti);
                    decoded[cm.texture] = img;
                    // PNG kodowany tutaj i zapisany w bufferView (zalecany sposób w GLB, bez data: URI)
                    std::vector<unsigned char> png;
                    stbi_write_png_to_func(
                        [](void* ctx, void* data, int size) {
                            auto* v = static_cast<std::vector<unsigned char>*>(ctx);
                            v->insert(v->end(), static_cast<unsigned char*>(data), static_cast<unsigned char*>(data) + size);
                        },
                        &png, int(img.width), int(img.height), 4, img.rgba.data(), int(img.width) * 4);
                    if (png.empty()) throw std::runtime_error("kodowanie PNG nie powiodło się: " + cm.texture);
                    tinygltf::Image gi;
                    gi.name = cm.texture;
                    gi.mimeType = "image/png";
                    gi.bufferView = gb.view(png.data(), png.size(), 0);
                    M.images.push_back(std::move(gi));
                    tinygltf::Texture gt;
                    gt.source = int(M.images.size() - 1);
                    gt.sampler = 0;
                    gt.name = cm.texture;
                    M.textures.push_back(gt);
                    ti = int(M.textures.size() - 1);
                    texture_index[cm.texture] = ti;
                    report["textures"][cm.texture] = {{"path", gti_path}, {"width", img.width}, {"height", img.height},
                        {"format", img.source_format}, {"has_alpha", img.has_alpha}, {"alpha_binary", img.alpha_binary}};
                }
            }
            if (ti >= 0) {
                gm.pbrMetallicRoughness.baseColorTexture.index = ti;
                // Tryb alfa z pikseli pokrytych przez UV trójkątów tego materiału (tekstury są atlasami:
                // np. spit_bodyri1 zawiera kadłub (alfa 255) i owiewkę kabiny (alfa < 255)).
                const RgbaImage& img = decoded.at(cm.texture);
                const auto cov = alpha_coverage(img, uv_tris[cm.id]);
                jm["alpha_coverage"] = {{"texels", cov.texels}, {"min_alpha", cov.min_alpha},
                                        {"translucent_texels", cov.translucent}, {"binary", cov.binary}};
                // 0.7.2 (Etap 182): mieszanie tylko przy trybie materiału ≠ 0. Tryb = CcMaterial +0x4 (liczba chunka 0x2150,
                // domyślnie 0 — ResetMembers 0x1000bf10); gtDirect3D (wybór materiału 0x10003890) ustawia
                // D3DRS_ALPHABLENDENABLE = (tryb ≠ 0), źródło / cel z trybu (0x10004520 / 0x10004550), a testu alfy
                // (D3DRS_ALPHATESTENABLE) ani klucza koloru nie włącza nigdzie [kod]. Przy trybie 0 alfa tekstury nie ma
                // więc wpływu na obraz (np. rockface01, doorknob_golden w domach). W danych tryby 0 i 3 (3 = SRCALPHA /
                // INVSRCALPHA); MASK dla alfy binarnej przy trybie 3 [uproszczenie: kolejność rysowania].
                // Etap 249 [kod]: wielokąty z mieszaniem idą na listę sortowaną CcLinkSort i są rysowane w trybie głębi 3
                // gtDirect3D (0x10003ccc: test głębi, bez zapisu) — jak BLEND Godota; MASK różni się tylko brzegiem tekseli.
                const uint32_t blend_mode = cm.paint_int.value_or(0);
                jm["blend_mode"] = blend_mode;
                if (cov.min_alpha < 255 && blend_mode != 0) {
                    gm.alphaMode = cov.binary ? "MASK" : "BLEND";
                    if (gm.alphaMode == "MASK") gm.alphaCutoff = 0.5;
                }
                jm["alpha_mode"] = gm.alphaMode;
            } else {
                jm["texture_missing"] = true;
            }
        }
        if (prelit_material(cm.id)) {
            // Oświetlenie wypalone w kolorach narożników — materiał bez dynamicznego oświetlenia (KHR_materials_unlit)
            gm.extensions["KHR_materials_unlit"] = tinygltf::Value(tinygltf::Value::Object{});
            jm["prelit"] = true;
        }
        // Kolory materiału CCF zachowane w extras: color1 = kolor otoczenia (CcMaterial +0x44), color2 = skala światła
        // (+0x50) — Etap 131, docs/FILE_FORMATS.md; używane przez shader pokoju malowania.
        tinygltf::Value::Object ex;
        ex["ccf_id"] = tinygltf::Value(hex(cm.id));
        // 0.6.3: rodzaj malowania (chunk 0x2150: +0x3c / +0x0) — dla oświetlenia na bieżąco obiektów niestatycznych
        if (cm.paint_mode) ex["ccf_paint_mode"] = tinygltf::Value(int(*cm.paint_mode));
        if (cm.paint_corners) ex["ccf_paint_corners"] = tinygltf::Value(int(*cm.paint_corners));
        if (cm.color1) ex["ccf_color1"] = tinygltf::Value(tinygltf::Value::Array{
            tinygltf::Value(double(cm.color1->x)), tinygltf::Value(double(cm.color1->y)), tinygltf::Value(double(cm.color1->z))});
        gm.extras = tinygltf::Value(ex);
        M.materials.push_back(gm);
        material_index[cm.id] = int(M.materials.size() - 1);
        jmats.push_back(jm);
    }
    report["materials"] = jmats;

    // --- węzły
    tinygltf::Scene gs;
    gs.name = model_name;
    tinygltf::Node root;
    root.name = model_name;
    {
        tinygltf::Value::Object ex;
        ex["source_ccf"] = tinygltf::Value(ccf_path);
        ex["coordinate_conversion"] = tinygltf::Value(std::string("mirror Z (LH->RH)"));
        ex["frame"] = tinygltf::Value(std::string(frame.actor ? "actor (thirdperson)" : "scene"));
        root.extras = tinygltf::Value(ex);
    }
    M.nodes.push_back(root);
    const int root_idx = 0;
    gs.nodes.push_back(root_idx);
    int lod_group = -1;

    size_t out_v = 0, out_t = 0, exp_src_v = 0, exp_src_t = 0, nondiag_rot = 0, dropped_total = 0;
    json jmeshes = json::array();
    for (const auto& cm : scene.meshes) {
        const int lvl = lod_level(cm);
        json jm = {{"name", cm.name}, {"id", hex(cm.id)}, {"parent", hex(cm.parent)}, {"lod_level", lvl},
                   {"src_vertices", cm.vertices.size()}, {"src_triangles", cm.triangles.size()},
                   {"position", vec_json(cm.transform.position)}, {"rotation_rows", mat_json(cm.transform.rotation)},
                   {"scale", cm.transform.scale}};
        {   // 0.7.1 (Etap 177): długość normalnych z pliku — PaintObject (Cc 0x10007cb0) używa ich bez normowania
            double sl = 0, mn = 1e9, mx = 0; size_t nn = 0;
            for (const auto& v : cm.vertices) if (v.normal) { const double l = len(*v.normal); sl += l; mn = std::min(mn, l); mx = std::max(mx, l); ++nn; }
            if (nn) jm["normal_len"] = {{"avg", sl / nn}, {"min", mn}, {"max", mx}};
        }
        if (const CcfMesh* pm = scene.mesh(cm.parent)) jm["parent_name"] = pm->name;
        else if (const CcfNull* pn = scene.null_node(cm.parent)) jm["parent_name"] = pn->name;
        const bool inside = in_subtree(cm.id);
        const bool is_portal = portal_mesh.count(cm.id) > 0;
        const bool exported = inside && (opt.all_lods || lvl == 0) && (opt.keep_portals || !is_portal);
        if (is_portal) jm["portal_of_room"] = portal_mesh[cm.id];
        if (const std::string rn = room_of_mesh(cm.id); !rn.empty()) jm["room"] = rn;
        jm["exported"] = exported;
        jm["in_object_subtree"] = inside;
        if (const CcfMesh* pm = scene.mesh(cm.parent)) {
            const std::string crit = lod_criterion(cm);
            jm["role"] = crit.empty() ? "part" : "lod";
            if (!crit.empty()) jm["lod_criterion"] = crit;
            const bool same_tf = same_transform(cm.transform, pm->transform);
            // Do przeglądu: część z transformacją identyczną jak rodzic albo LOD rozpoznany tylko z danych (bez nazwy).
            if (crit.empty() && same_tf) jm["ambiguous"] = "part_with_parent_transform";
            else if (crit == "same_transform_fewer_triangles") jm["ambiguous"] = "lod_without_lod_name";
        } else {
            jm["role"] = cm.id == root_id ? "root" : "top";
        }
        if (!exported) { jmeshes.push_back(jm); continue; }
        if (!is_diagonal(cm.transform.rotation)) ++nondiag_rot;
        const float d = det(to_column_matrix(cm.transform.rotation));
        if (std::fabs(d - 1.0f) > 1e-3f) warnings.push_back(cm.name + ": wyznacznik macierzy obrotu = " + std::to_string(d));

        // Walidacja indeksów, trójkąty zdegenerowane, zakres UV
        size_t bad_idx = 0, degenerate = 0, no_uv = 0, missing_mat = 0;
        float uvmin[2] = {1e30f, 1e30f}, uvmax[2] = {-1e30f, -1e30f};
        // Normalne brakujące w pliku: liczone z sąsiednich trójkątów (ważone polem)
        std::vector<Vec3> computed(cm.vertices.size(), Vec3{});
        std::vector<Vec3> first_face(cm.vertices.size(), Vec3{});   // normalna pierwszego sąsiedniego trójkąta
        size_t missing_normals = 0, invalid_normals = 0, nonfinite_positions = 0, nonfinite_uv = 0;
        for (const auto& v : cm.vertices) {
            if (!v.normal) ++missing_normals;
            else if (!usable_normal(v.normal)) ++invalid_normals;
            if (!finite(v.position)) ++nonfinite_positions;
        }
        for (const auto& t : cm.triangles)
            for (const auto& c : t.uv) if (!std::isfinite(c[0]) || !std::isfinite(c[1])) ++nonfinite_uv;

        auto corner_order = [&](int k) { return swap_winding ? std::array<int,3>{0, 2, 1}[k] : k; };
        for (const auto& t : cm.triangles) {
            if (t.v[0] >= cm.vertices.size() || t.v[1] >= cm.vertices.size() || t.v[2] >= cm.vertices.size()) { ++bad_idx; continue; }
            Vec3 p[3];
            for (int k = 0; k < 3; ++k) p[k] = mirror(cm.vertices[t.v[corner_order(k)]].position);
            Vec3 g = cross(sub(p[1], p[0]), sub(p[2], p[0]));
            if (len(g) < 1e-12f) { ++degenerate; continue; }
            for (int k = 0; k < 3; ++k) {
                const uint32_t vi = t.v[corner_order(k)];
                computed[vi] = add(computed[vi], g);
                if (len(first_face[vi]) == 0) first_face[vi] = norm(g);
            }
        }

        // Prymitywy: jeden na materiał. Wierzchołki rozdzielane wg (indeks źródłowy, UV).
        std::map<uint32_t, std::vector<const CcfTriangle*>> by_mat;
        for (const auto& t : cm.triangles) by_mat[t.material].push_back(&t);
        tinygltf::Mesh gmesh;
        gmesh.name = cm.name;
        size_t mesh_out_v = 0, mesh_out_t = 0, unresolved_normals = 0, cancelled_normals = 0, degenerate_dropped = 0;
        json jprims = json::array();
        for (const auto& [mat_id, tris] : by_mat) {
            const bool with_colors = prelit_material(mat_id);
            // 0.6.5 (Etap 141): materiał z +0x3c = 2 (pierwszy bajt chunka 0x2150) — render gry oświetla wielokąt normalną
            // ściany N = (v2 − v0) × (v1 − v0), znormalizowaną (Cc 0x10019061…0x10019179; tak samo PaintObject 0x10007e9e),
            // a nie normalnymi wierzchołków (+0x3c = 1, 0x10017f1f…). Wierzchołki takich trójkątów dostają normalną ściany.
            const CcfMaterial* pm_src = scene.material(mat_id);
            const bool face_normals = pm_src && pm_src->paint_mode && *pm_src->paint_mode == 2;
            std::map<std::tuple<uint32_t, float, float, float, float, float, float, float, float>, uint32_t> remap;
            std::vector<float> pos, nrm, uv, col;
            std::vector<uint32_t> idx;
            for (const CcfTriangle* t : tris) {
                if (t->v[0] >= cm.vertices.size() || t->v[1] >= cm.vertices.size() || t->v[2] >= cm.vertices.size()) continue;
                {   // trójkąt zdegenerowany (zerowe pole / powtórzony indeks) — niewidoczny, pomijany
                    const Vec3 a = cm.vertices[t->v[0]].position, b = cm.vertices[t->v[1]].position, c = cm.vertices[t->v[2]].position;
                    if (len(cross(sub(b, a), sub(c, a))) < 1e-12f) { ++degenerate_dropped; continue; }
                }
                if (!t->has_uv) ++no_uv;
                for (int k = 0; k < 3; ++k) {
                    const int c = corner_order(k);
                    const uint32_t vi = t->v[c];
                    const float u = t->has_uv ? t->uv[c][0] : 0.f, vv = t->has_uv ? t->uv[c][1] : 0.f;
                    uvmin[0] = std::min(uvmin[0], u); uvmin[1] = std::min(uvmin[1], vv);
                    uvmax[0] = std::max(uvmax[0], u); uvmax[1] = std::max(uvmax[1], vv);
                    Vec3 vc{};
                    if (with_colors) {
                        // 0.6.4 (Etap 139): COLOR_0 = wartości silnika (przestrzeń ekranu, jak D3DCOLOR wierzchołka), bez
                        // przeliczenia na liniowe. Importer glTF Godota nie przelicza COLOR_0, a renderer gl_compatibility
                        // liczy i wyświetla kolory bez konwersji sRGB [pomiar work/pomiary/etap139/godot_kolory.gd] —
                        // liniowe COLOR_0 dawało na ekranie lin(c) (ściany 2–3× za ciemne względem zrzutu z gry w Wine).
                        // [projekt własny: odstępstwo od specyfikacji glTF (COLOR_0 liniowy) na rzecz potoku portu]
                        const Vec3 sc = t->colors[c];
                        vc = {std::clamp(sc.x, 0.0f, 1.0f), std::clamp(sc.y, 0.0f, 1.0f), std::clamp(sc.z, 0.0f, 1.0f)};
                    }
                    Vec3 fn{};
                    if (face_normals) {
                        const Vec3 a = cm.vertices[t->v[0]].position, b = cm.vertices[t->v[1]].position, cc = cm.vertices[t->v[2]].position;
                        fn = norm(mirror(cross(sub(cc, a), sub(b, a))));   // układ gry → glTF (odbicie z)
                    }
                    auto key = std::make_tuple(vi, u, vv, vc.x, vc.y, vc.z, fn.x, fn.y, fn.z);
                    auto it = remap.find(key);
                    if (it == remap.end()) {
                        const auto& src = cm.vertices[vi];
                        const Vec3 p = mirror(src.position);
                        Vec3 n;
                        if (face_normals) n = fn;
                        else if (usable_normal(src.normal)) n = norm(mirror(*src.normal));
                        else {
                            // Suma ważona polem; gdy się znosi (ścianki dwustronne na wspólnych wierzchołkach)
                            // — normalna pierwszego sąsiedniego trójkąta niezdegenerowanego.
                            n = len(computed[vi]) > 1e-6f * std::max(1e-12f, len(first_face[vi])) ? norm(computed[vi]) : first_face[vi];
                            if (len(computed[vi]) <= 1e-9f && len(first_face[vi]) > 0) ++cancelled_normals;
                        }
                        if (len(n) < 0.5f) ++unresolved_normals;   // wierzchołek wyłącznie w trójkątach zdegenerowanych
                        pos.insert(pos.end(), {p.x, p.y, p.z});
                        nrm.insert(nrm.end(), {n.x, n.y, n.z});
                        uv.insert(uv.end(), {u, vv});   // UV: początek w lewym górnym rogu (jak D3D i glTF) — bez odwracania
                        if (with_colors) col.insert(col.end(), {vc.x, vc.y, vc.z});
                        it = remap.emplace(key, uint32_t(remap.size())).first;
                    }
                    idx.push_back(it->second);
                }
            }
            if (idx.empty()) continue;
            tinygltf::Primitive prim;
            prim.mode = TINYGLTF_MODE_TRIANGLES;
            prim.attributes["POSITION"] = gb.accessor_vec(pos, 3, true);
            prim.attributes["NORMAL"] = gb.accessor_vec(nrm, 3, false);
            const auto mi = material_index.find(mat_id);
            const bool textured = mi != material_index.end() &&
                                  M.materials[mi->second].pbrMetallicRoughness.baseColorTexture.index >= 0;
            if (textured) prim.attributes["TEXCOORD_0"] = gb.accessor_vec(uv, 2, false);   // bez tekstury UV są zbędne
            if (with_colors) prim.attributes["COLOR_0"] = gb.accessor_vec(col, 3, false);
            prim.indices = gb.accessor_indices(idx, uint32_t(remap.size()));
            if (mi != material_index.end()) prim.material = mi->second;
            else { ++missing_mat; warnings.push_back(cm.name + ": odwołanie do nieznanego materiału " + hex(mat_id)); }
            gmesh.primitives.push_back(prim);
            const CcfMaterial* srcm = scene.material(mat_id);
            jprims.push_back({{"material", srcm ? srcm->name : hex(mat_id)}, {"triangles", idx.size() / 3},
                              {"vertices", remap.size()}});
            mesh_out_v += remap.size();
            mesh_out_t += idx.size() / 3;
        }
        jm["primitives"] = jprims;
        jm["out_vertices"] = mesh_out_v;
        jm["out_triangles"] = mesh_out_t;
        jm["bad_indices"] = bad_idx;
        jm["degenerate_triangles"] = degenerate;
        jm["degenerate_dropped"] = degenerate_dropped;
        jm["triangles_without_uv"] = no_uv;
        jm["missing_normals_computed"] = missing_normals;
        jm["invalid_normals_replaced"] = invalid_normals;
        jm["unresolved_normals"] = unresolved_normals;
        jm["cancelled_normals_first_face"] = cancelled_normals;
        jm["nonfinite_positions"] = nonfinite_positions;
        jm["nonfinite_uv"] = nonfinite_uv;
        if (invalid_normals) warnings.push_back(cm.name + ": " + std::to_string(invalid_normals) +
                                                " normalnych w pliku nieskończonych/zerowych — przeliczone z geometrii");
        if (unresolved_normals) warnings.push_back(cm.name + ": " + std::to_string(unresolved_normals) + " normalnych nie dało się wyznaczyć");
        if (nonfinite_positions || nonfinite_uv) warnings.push_back(cm.name + ": nieskończone wartości w pozycjach/UV");
        jm["missing_material_refs"] = missing_mat;
        jm["uv_range"] = {{uvmin[0], uvmin[1]}, {uvmax[0], uvmax[1]}};
        if (bad_idx) warnings.push_back(cm.name + ": " + std::to_string(bad_idx) + " trójkątów z indeksem poza zakresem (pominięte)");
        jmeshes.push_back(jm);
        if (gmesh.primitives.empty()) continue;

        M.meshes.push_back(gmesh);
        tinygltf::Node node;
        node.name = cm.name;
        node.mesh = int(M.meshes.size() - 1);
        {
            tinygltf::Value::Object ex;
            if (const std::string rn = room_of_mesh(cm.id); !rn.empty()) {
                ex["room"] = tinygltf::Value(rn);
                if (portal_mesh.count(cm.id)) ex["portal"] = tinygltf::Value(true);
            }
            // 0.5.0: nazwa rodzica z CCF (model w glTF jest spłaszczony; gra przełącza poddrzewa węzłów)
            if (const std::string pn = parent_name(cm.parent); !pn.empty()) ex["ccf_parent"] = tinygltf::Value(pn);
            // 0.6.3 (Etap 137): obiekt niepomalowany przy wczytaniu — gra oświetla go na bieżąco światłami pokoju od farby
            if (runtime_lit.count(cm.id)) ex["ccf_runtime_lit"] = tinygltf::Value(true);
            // 0.6.4 (Etap 139): chunk 0xF0B0 instancji → CcObject +0x19a „statyczny” (loader Cc 0x10028e55…0x10028f8f).
            // Światła poziomu (+0x154) omijają takie obiekty przy oświetlaniu na bieżąco (AddAffectingLights 0x10021150).
            {
                bool st = false;
                for (const CcfInstance* i : scene.instances_of(cm.id)) st |= i->static_bsp_flag;
                if (st) ex["ccf_static"] = tinygltf::Value(true);
                // 0.6.6 (Etap 171): chunk 0xF0B1 → +0x19b (Cc 0x10028fac). FreezeAll wstawia do statycznego BSP pokoju
                // tylko obiekty z +0x19a i +0x19b (0x1002175b…), więc statyczny obiekt bez 0xF0B1 nie zasłania świateł.
                bool col = false;
                for (const CcfInstance* i : scene.instances_of(cm.id)) col |= i->collide_flag;
                if (st && !col) ex["ccf_collide"] = tinygltf::Value(false);
                // 0.6.7 (Etap 173): bajt widoczności obiektu → CcObject +0x199 (loader Cc 0x10028dc3…0x10028dcd; Hide
                // 0x100151e0 zeruje go, render 0x10020d46 pomija obiekty z 0). Ukryte, gdy żadna instancja nie jest widoczna.
                bool vis = scene.instances_of(cm.id).empty();
                for (const CcfInstance* i : scene.instances_of(cm.id)) vis |= i->visible;
                if (!vis) ex["ccf_hidden"] = tinygltf::Value(true);
                // 0.6.8 (Etap 174): numer obiektu w pliku (kolejność CcObject::SetRoom przy wczytaniu, Cc 0x100152b0 —
                // dopisywanie na początek listy pokoju; rysowanie od głowy listy po jej odwróceniu, 0x10020f22) [kod]
                {
                    int ord = -1;
                    for (size_t k = 0; k < scene.instances.size(); ++k)
                        if (scene.instances[k].mesh == cm.id) { ord = int(k); break; }
                    if (ord >= 0) ex["ccf_order"] = tinygltf::Value(ord);
                }
            }
            if (!ex.empty()) node.extras = tinygltf::Value(ex);
        }
        set_trs(node, frame.convert(cm.transform));
        M.nodes.push_back(node);
        const int ni = int(M.nodes.size() - 1);
        if (lvl == 0) M.nodes[root_idx].children.push_back(ni);
        else {
            if (lod_group < 0) {
                tinygltf::Node g; g.name = "LODs"; M.nodes.push_back(g);
                lod_group = int(M.nodes.size() - 1);
                M.nodes[root_idx].children.push_back(lod_group);
            }
            M.nodes[lod_group].children.push_back(ni);
        }
        out_v += mesh_out_v; out_t += mesh_out_t;
        exp_src_v += cm.vertices.size(); exp_src_t += cm.triangles.size(); dropped_total += degenerate_dropped;
    }
    report["meshes"] = jmeshes;
    {
        std::vector<std::string> outside, ambiguous;
        for (const auto& jm : jmeshes) {
            if (!jm.value("in_object_subtree", true)) outside.push_back(jm["name"].get<std::string>());
            if (jm.contains("ambiguous")) ambiguous.push_back(jm["name"].get<std::string>() + " (" + jm["ambiguous"].get<std::string>() + ")");
        }
        report["meshes_outside_object"] = outside;
        report["ambiguous_meshes"] = ambiguous;
    }

    // --- CcNull: puste węzły (punkty montażu broni, śmigło, naklejki, kamera)
    json jnulls = json::array();
    // 0.7.3 (Etap 183): pokój węzła = pole room CcNull z sekcji instancji (CcRoom::LoadSceneCcf 0x10028b98…0x10028bc8:
    // klucz bez pokoju → węzeł dopięty do świata) — GetRoom węzła (+0xf4, Cc 0x1000ecd0), np. AfInteractive::GetRoom
    // (AfEngine 0x10017300) [kod]. Brak pokoju → pole pominięte (port: pokój świata).
    auto null_room = [&](const CcfNull& n) -> std::string {
        for (const auto& in : scene.instance_nulls)
            if (in.name == n.name) { if (const CcfRoom* r = scene.room(in.room)) return r->name; return {}; }
        if (const CcfRoom* r = scene.room(n.room)) return r->name;
        return {};
    };
    size_t nulls_with_room = 0;
    for (const auto& n : scene.nulls) {
        if (!in_subtree(n.id)) continue;
        tinygltf::Node node;
        node.name = n.name;
        set_trs(node, frame.convert(n.transform));
        tinygltf::Value::Object ex;
        ex["ccf_type"] = tinygltf::Value(std::string("CcNull"));
        ex["rotation_convention"] = tinygltf::Value(std::string("D3D row vectors — unverified for non-diagonal matrices"));
        if (const std::string pn = parent_name(n.parent); !pn.empty()) ex["ccf_parent"] = tinygltf::Value(pn);
        if (auto it = ins3_of.find(n.name); it != ins3_of.end()) {
            ex["ins3_class"] = tinygltf::Value(it->second.first);
            ex["ins3_param"] = tinygltf::Value(it->second.second);
        }
        const std::string nroom = null_room(n);
        if (!nroom.empty()) { ex["ccf_room"] = tinygltf::Value(nroom); ++nulls_with_room; }
        node.extras = tinygltf::Value(ex);
        M.nodes.push_back(node);
        M.nodes[root_idx].children.push_back(int(M.nodes.size() - 1));
        jnulls.push_back({{"name", n.name}, {"id", hex(n.id)}, {"parent", hex(n.parent)},
                          {"position", vec_json(n.transform.position)}, {"rotation_rows", mat_json(n.transform.rotation)},
                          {"diagonal_rotation", is_diagonal(n.transform.rotation)}, {"room", nroom}});
    }
    report["nulls"] = jnulls;
    report["nulls_with_room"] = nulls_with_room;
    M.scenes.push_back(gs);
    M.defaultScene = 0;

    // --- obwiednia całego modelu (przestrzeń glTF, po transformacjach węzłów)
    Vec3 bmin{1e30f, 1e30f, 1e30f}, bmax{-1e30f, -1e30f, -1e30f};
    for (const auto& cm : scene.meshes) {
        if (!exportable(cm)) continue;
        const Xf x = frame.convert(cm.transform);
        for (const auto& v : cm.vertices) {
            Vec3 p = add(apply(x.a, mirror(v.position)), x.t);
            bmin = {std::min(bmin.x, p.x), std::min(bmin.y, p.y), std::min(bmin.z, p.z)};
            bmax = {std::max(bmax.x, p.x), std::max(bmax.y, p.y), std::max(bmax.z, p.z)};
        }
    }

    report["output"] = {{"file", opt.out.string()}, {"lods", opt.all_lods ? "all" : "highest"},
                        {"mesh_nodes", M.meshes.size()}, {"null_nodes", scene.nulls.size()},
                        {"source_vertices_exported", exp_src_v}, {"source_triangles_exported", exp_src_t},
                        {"vertices_written", out_v}, {"triangles_written", out_t},
                        {"materials", M.materials.size()}, {"textures", M.textures.size()},
                        {"mesh_nodes_with_nondiagonal_rotation", nondiag_rot},
                        {"bbox_min", vec_json(bmin)}, {"bbox_max", vec_json(bmax)},
                        {"size", vec_json(sub(bmax, bmin))}};
    report["output"]["degenerate_triangles_dropped"] = dropped_total;
    if (exp_src_t != out_t + dropped_total)
        warnings.push_back("liczba trójkątów zapisanych (" + std::to_string(out_t) + ") + pominiętych zdegenerowanych (" +
                           std::to_string(dropped_total) + ") różni się od źródłowych (" + std::to_string(exp_src_t) + ")");
    report["warnings"] = warnings;

    tinygltf::TinyGLTF writer;
    if (!opt.out.parent_path().empty()) fs::create_directories(opt.out.parent_path());
    if (!writer.WriteGltfSceneToFile(&M, opt.out.string(), /*embedImages*/ false, /*embedBuffers*/ true,
                                     /*prettyPrint*/ false, /*writeBinary*/ true))
        throw std::runtime_error("zapis GLB nie powiódł się: " + opt.out.string());
    report["output"]["bytes"] = fs::file_size(opt.out);

    std::ofstream(opt.report) << report.dump(2) << "\n";
    std::cout << "ccf2gltf: " << model_name << " -> " << opt.out.string() << "\n"
              << "  meshe: " << M.meshes.size() << ", trójkąty: " << out_t << " (źródło: " << exp_src_t
              << "), wierzchołki: " << out_v << " (źródło: " << exp_src_v << ")\n"
              << "  materiały: " << M.materials.size() << ", tekstury: " << M.textures.size()
              << ", ostrzeżenia: " << warnings.size() << "\n"
              << "  raport: " << opt.report.string() << "\n";
    for (const auto& w : warnings) std::cout << "  ! " << w << "\n";
    return report;
}

// ---------------------------------------------------------------- tryb wsadowy
json summary_row(const std::string& name, const json& r) {
    const auto& o = r["output"];
    size_t nondiag_nodes = o.value("mesh_nodes_with_nondiagonal_rotation", 0), missing_n = 0, degenerate = 0, bad = 0,
           lod_meshes = 0, missing_tex = 0, invalid_n = 0;
    for (const auto& m : r["meshes"]) {
        if (m.value("lod_level", 0) > 0) ++lod_meshes;
        if (!m.value("exported", false)) continue;
        missing_n += m.value("missing_normals_computed", 0);
        invalid_n += m.value("invalid_normals_replaced", 0);
        degenerate += m.value("degenerate_triangles", 0);
        bad += m.value("bad_indices", 0);
    }
    for (const auto& w : r["warnings"]) if (w.get<std::string>().rfind("brak tekstury", 0) == 0) ++missing_tex;
    json disagree = r["winding"].value("disagreeing_by_mesh", json::object());
    size_t dis = 0;
    for (const auto& [k, v] : disagree.items()) dis += v.get<size_t>();
    return {{"model", name}, {"ok", true},
            {"source_triangles", o["source_triangles_exported"]}, {"triangles", o["triangles_written"]},
            {"source_vertices", o["source_vertices_exported"]}, {"vertices", o["vertices_written"]},
            {"mesh_nodes", o["mesh_nodes"]}, {"lod_meshes_skipped", lod_meshes},
            {"materials", o["materials"]}, {"textures", o["textures"]}, {"missing_textures", missing_tex},
            {"winding_agreement", r["winding"]["agreement_ratio"]}, {"winding_disagreeing", dis},
            {"winding_disagreeing_by_mesh", disagree},
            {"nondiagonal_mesh_rotations", nondiag_nodes}, {"missing_normals_computed", missing_n},
            {"invalid_normals_replaced", invalid_n},
            {"root", r["frame"].value("root_node", "")}, {"root_kind", r["frame"].value("root_kind", "")},
            {"meshes_outside_object", r.value("meshes_outside_object", json::array()).size()},
            {"ambiguous_meshes", r.value("ambiguous_meshes", json::array())},
            {"degenerate_triangles", degenerate}, {"degenerate_dropped", o.value("degenerate_triangles_dropped", 0)},
            {"bad_indices", bad},
            {"frame", r["frame"]["used"]}, {"size", o["size"]}, {"skins", r["skins"]},
            {"warnings", r["warnings"].size()}};
}

int run_batch(const Options& opt, const PackageSet& pk) {
    std::string prefix = normalize_path(opt.batch_dir);
    while (!prefix.empty() && prefix.back() == '\\') prefix.pop_back();
    prefix += '\\';
    std::set<std::string> objects;   // oryginalne ścieżki, bez duplikatów między pakietami
    std::set<std::string> seen;
    for (const auto& a : pk.archives())
        for (const auto& e : a->entries()) {
            const std::string p = normalize_path(e.path);
            if (p.rfind(prefix, 0) != 0 || p.find('\\', prefix.size()) != std::string::npos) continue;
            const bool is_obj = p.size() >= 7 && p.compare(p.size() - 7, 7, ".object") == 0;
            const bool is_world = p.size() >= 6 && p.compare(p.size() - 6, 6, ".world") == 0;
            if (!is_obj && !is_world) continue;
            if (seen.insert(p).second) objects.insert(e.path);
        }
    if (objects.empty()) { std::cerr << "ccf2gltf: brak plików .object/.world w " << opt.batch_dir << "\n"; return 1; }
    fs::create_directories(opt.out_dir);
    json rows = json::array();
    int failed = 0;
    for (const auto& obj : objects) {
        std::string stem = obj.substr(obj.find_last_of('\\') + 1);
        stem = stem.substr(0, stem.find_last_of('.'));
        Options one = opt;
        one.batch_dir.clear();
        one.object_path = obj;
        one.out = opt.out_dir / (stem + ".glb");
        one.report = opt.out_dir / (stem + ".glb.report.json");
        try {
            rows.push_back(summary_row(stem, convert_one(one, pk)));
        } catch (const std::exception& e) {
            ++failed;
            std::cerr << "ccf2gltf: " << stem << ": błąd: " << e.what() << "\n";
            rows.push_back({{"model", stem}, {"ok", false}, {"error", e.what()}});
        }
    }
    json summary = {{"tool", std::string("ccf2gltf ") + kVersion}, {"batch_dir", opt.batch_dir},
                    {"frame", opt.frame}, {"lods", opt.all_lods ? "all" : "highest"},
                    {"models", rows.size()}, {"failed", failed}, {"rows", rows}};
    std::ofstream(opt.out_dir / "summary.json") << summary.dump(2) << "\n";

    // Tabela Markdown do szybkiego przeglądu
    std::ofstream md(opt.out_dir / "summary.md");
    md << "# ccf2gltf — raport zbiorczy\n\nKatalog: `" << opt.batch_dir << "`, układ: " << opt.frame
       << ", LOD: " << (opt.all_lods ? "wszystkie" : "najwyższy") << ", modeli: " << rows.size()
       << ", błędów: " << failed << "\n\n"
       << "| model | trójkąty (źr./zap.) | wierzch. (źr./zap.) | meshe | mat. | tekst. | brak tekst. | nawinięcie | niezgodne | obroty niediag. | normalne uzup. | normalne NaN→przel. | zdegen. | układ (korzeń) | wymiary x·y·z | poza obiektem | niejednoznaczne | malowania |\n"
       << "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n";
    char buf[64];
    for (const auto& r : rows) {
        if (!r["ok"].get<bool>()) { md << "| " << r["model"].get<std::string>() << " | BŁĄD: " << r["error"].get<std::string>() << " |\n"; continue; }
        std::string skins;
        for (const auto& sk : r["skins"]) skins += (skins.empty() ? "" : ", ") + sk.get<std::string>();
        std::snprintf(buf, sizeof buf, "%.1f%%", 100.0 * r["winding_agreement"].get<double>());
        std::string wind = buf;
        std::snprintf(buf, sizeof buf, "%.3f·%.3f·%.3f", r["size"][0].get<double>(), r["size"][1].get<double>(), r["size"][2].get<double>());
        md << "| " << r["model"].get<std::string>() << " | " << r["source_triangles"] << "/" << r["triangles"]
           << " | " << r["source_vertices"] << "/" << r["vertices"] << " | " << r["mesh_nodes"] << " | " << r["materials"]
           << " | " << r["textures"] << " | " << r["missing_textures"] << " | " << wind << " | " << r["winding_disagreeing"]
           << " | " << r["nondiagonal_mesh_rotations"] << " | " << r["missing_normals_computed"] << " | "
           << r["invalid_normals_replaced"] << " | "
           << r["degenerate_triangles"] << " | " << r["frame"].get<std::string>() << " (" << r["root"].get<std::string>() << ")"
           << " | " << buf << " | " << r["meshes_outside_object"] << " | " << r["ambiguous_meshes"].size() << " | " << skins << " |\n";
    }
    std::cout << "ccf2gltf: wsadowo " << rows.size() << " modeli, błędów: " << failed << " -> "
              << (opt.out_dir / "summary.md").string() << "\n";
    return failed ? 2 : 0;
}

} // namespace

int main(int argc, char** argv) try {
    const Options opt = parse_args(argc, argv);
    const PackageSet pk = PackageSet::open_game_dir(opt.game_dir);
    if (!opt.batch_dir.empty()) return run_batch(opt, pk);
    convert_one(opt, pk);
    return 0;
} catch (const std::exception& e) {
    std::cerr << "ccf2gltf: błąd: " << e.what() << "\n";
    return 1;
}
