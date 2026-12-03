#include "openairfix/formats/level.hpp"

#include <cmath>
#include <cstring>
#include <stdexcept>

#include "openairfix/formats/af_chunks.hpp"

namespace oa::formats {
namespace {

struct Reader {
    std::span<const uint8_t> d;
    size_t o = 0;
    float f32() {
        if (o + 4 > d.size()) throw std::runtime_error("level: ucięty chunk");
        float v; std::memcpy(&v, d.data() + o, 4); o += 4; return v;
    }
    uint32_t u32() {
        if (o + 4 > d.size()) throw std::runtime_error("level: ucięty chunk");
        uint32_t v; std::memcpy(&v, d.data() + o, 4); o += 4; return v;
    }
    std::string cstr() {
        size_t e = o;
        while (e < d.size() && d[e] != 0) ++e;
        if (e >= d.size()) throw std::runtime_error("level: napis bez zakończenia");
        std::string s(reinterpret_cast<const char*>(d.data() + o), e - o);
        o = e + 1;
        return s;
    }
    std::vector<uint8_t> rest() { std::vector<uint8_t> v(d.begin() + o, d.end()); o = d.size(); return v; }
};

LevelObject read_placed(std::span<const uint8_t> p, LevelObject::Kind kind) {
    Reader r{p};
    LevelObject ob;
    ob.kind = kind;
    ob.position = {r.f32(), r.f32(), r.f32()};
    ob.angles = {r.f32(), r.f32(), r.f32()};
    ob.room = r.cstr();
    ob.object_path = r.cstr();
    if (kind == LevelObject::Kind::Model) {
        ob.name = r.cstr();
        ob.params = r.rest();
    } else if (r.o != p.size()) {
        throw std::runtime_error("level: nadmiarowe bajty w OBJE");
    }
    return ob;
}

} // namespace

Level level_parse(std::span<const uint8_t> data) {
    const AfContainer c = af_parse(data);
    if (c.root_tag != "FHOU") throw std::runtime_error("level: oczekiwano chunka FHOU, jest " + c.root_tag);
    Level lv;
    for (const auto& ch : c.children) {
        if (ch.tag == "HOUS") {
            Reader r{ch.data};
            lv.world_path = r.cstr();
        } else if (ch.tag == "GCCS") {
            Reader r{ch.data};
            lv.gccs = r.u32();
        } else if (ch.tag == "OBJE") {
            lv.objects.push_back(read_placed(ch.data, LevelObject::Kind::Object));
        } else if (ch.tag == "MODL") {
            lv.objects.push_back(read_placed(ch.data, LevelObject::Kind::Model));
        } else if (ch.tag == "IAOB") {
            Reader r{ch.data};
            LevelInteractive ia;
            ia.cls = r.cstr();
            ia.target = r.cstr();
            ia.params = r.rest();
            lv.interactives.push_back(std::move(ia));
        } else {
            lv.unknown_chunks.push_back(ch.tag);
        }
    }
    return lv;
}

Mat3 level_rotation(const Vec3& a) {
    // Znaki zweryfikowane w Etapie 5 (docs/FILE_FORMATS.md): yaw bez zmiany (meble oparte o ściany),
    // pitch zanegowany (przewrócone meble leżą na podłodze, obrazy opierają się o ścianę),
    // roll zanegowany. Etap 249 [kod]: wszystkie trzy znaki i kolejność z gry — NfMission (AfEngine 0x1002e4…0x1002e652)
    // woła CcAxisRot::Set(a1, a2, a3) węzła (+0xd0/+0xd4/+0xd8), macierz (Cc 0x1000eae1, tryb +0xdc = 0): Z, X, Y mnożone
    // z prawej; RotZ / RotX (0x10002390 / 0x10002290) obracają o −kąt, RotY (0x10002310) o +kąt w konwencji D3D.
    const float cp = std::cos(-a.x), sp = std::sin(-a.x);   // pitch (X)
    const float cy = std::cos(a.y), sy = std::sin(a.y);     // yaw (Y)
    const float cr = std::cos(-a.z), sr = std::sin(-a.z);   // roll (Z)
    // Rz · Rx · Ry dla wektorów wierszowych (kolejność jak D3DXMatrixRotationYawPitchRoll)
    const float rz[3][3] = {{cr, sr, 0}, {-sr, cr, 0}, {0, 0, 1}};
    const float rx[3][3] = {{1, 0, 0}, {0, cp, sp}, {0, -sp, cp}};
    const float ry[3][3] = {{cy, 0, -sy}, {0, 1, 0}, {sy, 0, cy}};
    float t[3][3], m[3][3];
    for (int i = 0; i < 3; ++i)
        for (int j = 0; j < 3; ++j) { t[i][j] = 0; for (int k = 0; k < 3; ++k) t[i][j] += rz[i][k] * rx[k][j]; }
    for (int i = 0; i < 3; ++i)
        for (int j = 0; j < 3; ++j) { m[i][j] = 0; for (int k = 0; k < 3; ++k) m[i][j] += t[i][k] * ry[k][j]; }
    Mat3 out;
    for (int i = 0; i < 3; ++i) out.row[i] = {m[i][0], m[i][1], m[i][2]};
    return out;
}

} // namespace oa::formats
