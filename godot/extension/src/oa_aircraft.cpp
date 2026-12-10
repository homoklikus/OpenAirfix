#include <cstdlib>
#include "oa_aircraft.h"

#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/classes/os.hpp>

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/physics_shape_query_parameters3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <algorithm>
#include <vector>
#include <godot_cpp/core/object.hpp>
#include <cmath>

using namespace godot;

namespace openairfix {

namespace {
constexpr double kGravity = 0.5456;      // ciężar −0.5456·m [kod]
constexpr double kDampLong = 0.994;
      // pęd podłużny na krok [kod]
constexpr double kDampLatBase = 0.93;    // pęd poprzeczny: 0.93 + 0.01·control [kod]
constexpr double kDampAngular = 0.91;    // moment pędu na krok [kod]
// Etap 289 (E8) [rozszerzenie]: śmigłowiec — stałe własne (strojone na zawis i lot w pokojach, nie z gry)
constexpr double kHeliPitch = 0.012;
constexpr double kHeliYaw = 0.02;
constexpr double kHeliBank = 0.004;
constexpr double kHeliLevel = 0.02;
constexpr double kHeliDampH = 0.995;
constexpr double kHeliDampV = 0.99;
// Etap 303 [rozszerzenie]: śmigłowiec „jak dron” (projekt własny)
constexpr double kDroneVz = 1.6;        // prędkość wznoszenia przy pełnym wychyleniu (j./s, ×prędkość typu)
constexpr double kDroneVGain = 3.0;     // wzmocnienie regulatora prędkości pionowej
constexpr double kDroneTilt = 0.55;     // tg największego pochylenia tarczy (≈ 29°)
constexpr double kDroneVh = 2.4;        // prędkość pozioma przy pełnym wychyleniu (j./s, ×prędkość typu)
constexpr double kDroneHGain = 1.2;     // regulator prędkości poziomej (siła na j./s błędu, ×m)
constexpr double kDroneTiltGain = 0.22; // pochylenie tarczy na j./s błędu prędkości (wygląd i część siły)
constexpr double kDroneAtt = 0.06;      // moment ustawiający tarczę (×m)
constexpr double kDroneAttD = 0.02;     // tłumienie obrotu poza pionem (×m)
constexpr double kDroneYawRate = 1.8;   // prędkość obrotu przy pełnym wychyleniu (rad/s)
constexpr double kDroneYawGain = 0.02;  // wzmocnienie obrotu (×m)
constexpr double kElevator = 0.008;      // [kod]
constexpr double kAileron = 0.014;       // [kod]
constexpr double kGroundSide = 0.02;     // siła boczna na ziemi [kod]

// Bryła prostopadłościenna o pełnych wymiarach x × y × z.
Vector3 box_inertia(double m, double x, double y, double z) {
    return Vector3(m / 12.0 * (y * y + z * z), m / 12.0 * (x * x + z * z), m / 12.0 * (x * x + y * y));
}
}  // namespace

void OaAircraft::set_mass(double v) {
    mass_ = v > 1 ? v : 1;
    // Rozkład masy z konstruktora pojazdu: dwa bloki po 0.375·m i punkt 0.125·m w nosie [kod].
    // Wymiary bloków to pełne wymiary: CcRigidBody::AddMassiveBlock (Cc.dll 0x1002a750) dodaje m·(y² + z²)·(1/12)
    // itd. z wymiarami tak, jak podaje je konstruktor (0.2, 0.055, 0.05) i (0.05, 0.055, 0.15) [kod, Etap 39].
    Vector3 i = box_inertia(0.375 * mass_, 0.2, 0.055, 0.05) + box_inertia(0.375 * mass_, 0.05, 0.055, 0.15);
    const double nose = 0.125 * mass_ * 0.1 * 0.1;
    i.x += nose;
    i.y += nose;
    inv_inertia_ = Vector3(1.0 / i.x, 1.0 / i.y, 1.0 / i.z);
}

void OaAircraft::set_throttle(double v) {
    throttle_ = std::clamp(v, 0.0, 1.0);
    if (throttle_ != 0.0) rest_ms_ = 0;   // 0x1001e4ab: +0x444 ≠ 0 budzi pojazd
}

double OaAircraft::get_forward_speed() const {
    return get_global_transform().basis.get_column(2).normalized().dot(get_velocity());
}

void OaAircraft::reset_motion() {
    momentum_ = ang_momentum_ = force_ = torque_ = Vector3();
    rpm_ = throttle_ = slip_ = 0;
    engine_starting_ = engine_running_ = false;
    engine_start_t_ = 0;
    engine_check_ = 0;
    accum_ = 0;
    probe_counter_ = 1000;
    cache_dirty_ = true;
    shot_down_ = false;
    rest_ms_ = 1999;   // jak konstruktor AfVehicle (0x1001aa5b)
}

// Diagnostyka kontaktów (Etap 37): OA_COLLDBG="t0,t1[,x,y,z,r]" — czas symulacji samolotu [s] i opcjonalnie kula.
// Wyłączona bez zmiennej środowiska; tylko wypisuje, nie zmienia stanu.
bool OaAircraft::dbg_active(const Vector3& p) const {
    if (!dbg_parsed_) {
        dbg_parsed_ = true;
        OS* os = OS::get_singleton();
        if (os && os->has_environment("OA_COLLDBG")) {
            const PackedStringArray a = os->get_environment("OA_COLLDBG").split(",");
            if (a.size() >= 2) {
                dbg_t0_ = a[0].to_float();
                dbg_t1_ = a[1].to_float();
                dbg_on_ = true;
            }
            if (a.size() >= 6) {
                dbg_c_ = Vector3(a[2].to_float(), a[3].to_float(), a[4].to_float());
                dbg_r_ = a[5].to_float();
            }
        }
    }
    if (!dbg_on_ || sim_time_ < dbg_t0_ || sim_time_ > dbg_t1_) return false;
    return dbg_r_ <= 0.0 || p.distance_to(dbg_c_) <= dbg_r_;
}

void OaAircraft::_ready() {
    if (inv_inertia_ == Vector3()) set_mass(mass_);
}

Vector3 OaAircraft::omega(const Basis& r) const {
    const Vector3 lb = r.xform_inv(ang_momentum_);  // L w układzie samolotu (r ortonormalna)
    return r.xform(Vector3(lb.x * inv_inertia_.x, lb.y * inv_inertia_.y, lb.z * inv_inertia_.z));
}

void OaAircraft::_physics_process(double delta) {
    if (Engine::get_singleton()->is_editor_hint() || !simulate_) return;
    step(delta);
}

void OaAircraft::step(double delta) {
    if (inv_inertia_ == Vector3()) set_mass(mass_);
    accum_ += delta;
    const double step = 1.0 / tick_rate_;
    int n = 0;
    while (accum_ >= step && n < 8) {
        tick(step);
        accum_ -= step;
        ++n;
    }
    if (n == 8) accum_ = 0;
}


// ---------------------------------------------------------------------------------------------------------------
// Zderzenie OBB z wielokątami świata według Cc.dll (Etap 36) [kod]:
//   PhCollidedPolyList::GetCollision(PhOBB&, bool)        0x10030260 — test SAT trójkąt–OBB (13 osi), z usuwaniem
//   PhCollidedPolyList::GetCollisionAndBestFree(PhOBB&)   0x10032e10 — dla każdego trójkąta oś najmniejszego wnikania,
//                                                          wybór trójkąta o NAJWIĘKSZEJ takiej głębokości
//   CcConstraint::AddPlane / AttemptMove                  0x10025ed0 / 0x10025f40, CcConstraintPlane::Overrides 0x10026230
//   pętla AirCraft.type 0x10007ec1…0x10008177
// Trójkąt: v0, e1 = v1 − v0, e2 = v2 − v0, n = e1 × e2 (zwrócona W GŁĄB bryły — wypchnięcie idzie w stronę −n).
// W Godocie normalna przednia ściany to −(e1 × e2) (Face3::get_plane), a promienie z pokoju trafiają przednie ściany,
// więc kolejność wierzchołków z siatek konwersji daje tę samą orientację co BSP.
namespace {
struct TriBody {
    uint64_t id = 0;
    int room = -1;              // Etap 37: pokój obiektu (−1 = nieznany, sprawdzany zawsze)
    std::vector<int> surface;   // rodzaj powierzchni na trójkąt (CcMaterial +0x5c), puste = 0
    std::vector<Vector3> v;     // 3 na trójkąt, układ lokalny ciała
    AABB box;
    double cell = 1.0;
    int nx = 1, ny = 1, nz = 1;
    std::vector<std::vector<int>> cells;
    // Etap 38: ciało aktora (pojazdu) — dynamiczny BSP modelu z AfVehicle::SetSkin (AfEngine 0x1001b58e:
    // CreateDynamicBsp(1) na węźle modelu +0x3d0). Włączone tylko przy zdrowiu > 0 (EnableBsp 0x10020550).
    bool actor = false;
    bool enabled = true;
};
std::vector<TriBody> g_bodies;
// NfActor::DetectCollisions wyłącza na czas zbierania własny BSP aktora (vtable +0x3c / +0x38) [kod, Etap 38]
uint64_t g_skip_body = 0;
std::vector<uint32_t> g_stamp;
uint32_t g_stamp_val = 0;

struct WTri {
    Vector3 v0, e1, e2, n;
    int src = -1, idx = -1;      // Etap 37: źródło (pokój ≥ 0 albo −2 − ciało) i indeks trójkąta — diagnostyka
    int surface = 0, portal = -1;   // rodzaj powierzchni; pokój docelowy, gdy wielokąt jest portalem
    // wyniki BestFree
    double depth = 0;
    Vector3 axis, contact;
};

struct Obb {
    Vector3 c, u[3];
    double h[3];
};

inline double sgn1(double x) { return x > 0.0 ? 1.0 : -1.0; }   // „≤ 0 → −1” jak w kodzie

// Pełny test SAT (GetCollision). Zwraca true, gdy trójkąt nachodzi na OBB.
bool tri_overlaps(const Obb& b, const WTri& t) {
    const Vector3 d = t.v0 - b.c;
    {
        const double p = t.n.dot(d);
        const double r = std::abs(t.n.dot(b.u[0])) * b.h[0] + std::abs(t.n.dot(b.u[2])) * b.h[2] +
                         std::abs(t.n.dot(b.u[1])) * b.h[1] + 1e-6;
        if (p > r || p < -r) return false;
    }
    for (int i = 0; i < 3; ++i) {
        const double p0 = b.u[i].dot(d), p1 = p0 + b.u[i].dot(t.e1), p2 = p0 + b.u[i].dot(t.e2);
        const double mn = std::min({p0, p1, p2}), mx = std::max({p0, p1, p2});
        if (mn > b.h[i] || mx < -b.h[i]) return false;
    }
    const Vector3 e[3] = {t.e1, t.e2, t.e2 - t.e1};
    for (int a = 0; a < 3; ++a) {
        const int j = (a + 1) % 3, k = (a + 2) % 3;
        for (int q = 0; q < 3; ++q) {
            const Vector3 L = b.u[a].cross(e[q]);
            const double r = std::abs(L.dot(b.u[j])) * b.h[j] + std::abs(L.dot(b.u[k])) * b.h[k] + 1e-6;
            const double p0 = L.dot(d);
            const double p1 = p0 + L.dot(q == 0 ? t.e2 : t.e1);   // dwa wierzchołki dają tę samą wartość
            const double mn = std::min(p0, p1), mx = std::max(p0, p1);
            if (mn > r || mx < -r) return false;
        }
    }
    return true;
}

// GetCollisionAndBestFree dla jednego trójkąta: oś najmniejszego wnikania (kolejność osi jak w kodzie:
// n, u0..u2, u0×e1, u0×e2, u0×e3, u1×e1, …, u2×e3), głębokość, punkt kontaktu. false = trójkąt rozdzielony.
bool tri_best_axis(const Obb& b, WTri& t) {
    // Etap 99: n = e1×e2 z danych (CcBspPoly +0x8, wpis listy +0x38 — 0x1003ac8a), w głąb bryły; ładowanie
    // zachowuje ten zwrot (zamiana v1↔v2 po odbiciu z). Hipoteza z Etapu 98 (zwrot przeciwny) obalona na danych.
    const Vector3& tn = t.n;
    const Vector3 d = t.v0 - b.c;
    double best;
    Vector3 axis;
    int which = 0;
    bool neg = false;
    {
        const double p = tn.dot(d);
        const double r = std::abs(tn.dot(b.u[0])) * b.h[0] + std::abs(tn.dot(b.u[2])) * b.h[2] +
                         std::abs(tn.dot(b.u[1])) * b.h[1] + 1e-6;
        if (p > r || p < -r) return false;
        const double il = 1.0 / tn.length();
        best = (r - p) * il;
        axis = tn * il;
    }
    int vmin[3], vmax[3];
    for (int i = 0; i < 3; ++i) {
        const double pv[3] = {b.u[i].dot(d), b.u[i].dot(d) + b.u[i].dot(t.e1), b.u[i].dot(d) + b.u[i].dot(t.e2)};
        int imn = 0, imx = 0;
        for (int q = 1; q < 3; ++q) {
            if (pv[q] < pv[imn]) imn = q;
            if (pv[q] > pv[imx]) imx = q;
        }
        vmin[i] = imn;
        vmax[i] = imx;
        const double mn = pv[imn], mx = pv[imx];
        if (mn > b.h[i] || mx < -b.h[i]) return false;
        const double dpos = b.h[i] - mn, dneg = mx + b.h[i];
        if (dneg <= dpos) {
            if (dneg < best) { best = dneg; axis = -b.u[i]; which = 1 + i; neg = true; }
        } else if (dpos < best) {
            best = dpos; axis = b.u[i]; which = 1 + i; neg = false;
        }
    }
    const Vector3 e[3] = {t.e1, t.e2, t.e2 - t.e1};
    Vector3 Ls[13];
    for (int a = 0; a < 3; ++a) {
        const int j = (a + 1) % 3, k = (a + 2) % 3;
        for (int q = 0; q < 3; ++q) {
            const Vector3 L = b.u[a].cross(e[q]);
            Ls[4 + a * 3 + q] = L;
            const double r = std::abs(L.dot(b.u[j])) * b.h[j] + std::abs(L.dot(b.u[k])) * b.h[k] + 1e-6;
            const double p0 = L.dot(d);
            const double p1 = p0 + L.dot(q == 0 ? t.e2 : t.e1);
            const double mn = std::min(p0, p1), mx = std::max(p0, p1);
            if (mn > r || mx < -r) return false;
            const double l2 = L.length_squared();
            if (l2 < 1e-12) continue;   // krawędź równoległa do osi bryły [zabezpieczenie prototypu]
            const double il = 1.0 / std::sqrt(l2);
            const double dneg = (mx + r) * il, dpos = (r - mn) * il;
            if ((mx + r) <= (r - mn)) {
                if (dneg < best) { best = dneg; axis = -L * il; which = 4 + a * 3 + q; neg = true; }
            } else if (dpos < best) {
                best = dpos; axis = L * il; which = 4 + a * 3 + q; neg = false;
            }
        }
    }
    // punkt kontaktu (case 0…12)
    Vector3 cp;
    if (which == 0) {
        cp = b.c;
        for (int i = 0; i < 3; ++i) cp += b.u[i] * (sgn1(b.u[i].dot(tn)) * b.h[i]);
    } else if (which <= 3) {
        const int vi = neg ? vmax[which - 1] : vmin[which - 1];
        cp = t.v0 + (vi == 1 ? t.e1 : (vi == 2 ? t.e2 : Vector3()));
    } else {
        const int a = (which - 4) / 3, q = (which - 4) % 3;
        const int j = a == 0 ? 1 : 0, k = a == 2 ? 1 : 2;   // pozostałe osie bryły w kolejności kodu
        const Vector3 L = Ls[which];
        const double sj = (neg ? -1.0 : 1.0) * sgn1(b.u[j].dot(L));
        const double sk = (neg ? -1.0 : 1.0) * sgn1(b.u[k].dot(L));
        const Vector3 B = b.u[j] * (sj * b.h[j]) + b.u[k] * (sk * b.h[k]);
        const Vector3 kk = b.u[a].cross(L);
        const double den = e[q].dot(kk);
        const double tt = std::abs(den) > 1e-12 ? kk.dot(d - B) / den : 0.0;
        cp = t.v0 - e[q] * tt;   // w kodzie zawsze od v0, także dla krawędzi e2 − e1
    }
    t.depth = best;
    t.axis = axis;
    t.contact = cp;
    return true;
}

// CcConstraint::AttemptMove [kod 0x10025f40]
Vector3 attempt_move(const std::vector<Vector3>& planes, const Vector3& m) {
    auto overrides = [&](const Vector3& A, const Vector3& B) {   // CcConstraintPlane::Overrides(A, B, m)
        const double f = m.dot(B);
        return (m - B * f).dot(A) < 0.0;
    };
    std::vector<int> viol;   // kolejność łańcucha w kodzie: odwrotna do listy
    for (int i = 0; i < (int)planes.size(); ++i)
        if (m.dot(planes[i]) < 0.0) viol.insert(viol.begin(), i);
    if (viol.empty()) return m;
    int p0 = viol[0];
    int p6 = -1;
    for (size_t idx = 1; idx < viol.size(); ++idx) {
        const int p4 = viol[idx];
        const bool b2 = overrides(planes[p4], planes[p0]);
        const bool b3 = overrides(planes[p0], planes[p4]);
        int nxt = p6;
        if (b2) {
            if (b3) {
                nxt = p4;
                if (p6 >= 0) {
                    const bool c2 = overrides(planes[p4], planes[p6]);
                    const bool c3 = overrides(planes[p6], planes[p4]);
                    nxt = p6;
                    if (c2) {
                        nxt = p4;
                        if (c3) return Vector3();
                    }
                }
            } else {
                p0 = p4;
                if (p6 >= 0) {
                    const bool c2 = overrides(planes[p4], planes[p6]);
                    const bool c3 = overrides(planes[p6], planes[p4]);
                    if (c2 && !c3) nxt = -1;
                }
            }
        }
        p6 = nxt;
    }
    if (p6 >= 0) {
        Vector3 dir = planes[p0].cross(planes[p6]);
        const double l2 = dir.length_squared();
        if (l2 < 0.0001) return Vector3();
        dir /= std::sqrt(l2);
        return dir * dir.dot(m);
    }
    return m - planes[p0] * m.dot(planes[p0]);
}

void gather_tris(const Obb& b, std::vector<WTri>& out, const std::vector<int>* rooms = nullptr) {
    if (!rooms) out.clear();
    Vector3 ext;
    for (int i = 0; i < 3; ++i) ext += Vector3(std::abs(b.u[i].x), std::abs(b.u[i].y), std::abs(b.u[i].z)) * b.h[i];
    const AABB wbox(b.c - ext, ext * 2.0);
    for (size_t bi = 0; bi < g_bodies.size(); ++bi) {
        auto& body = g_bodies[bi];
        if (!body.enabled || (g_skip_body && body.id == g_skip_body)) continue;
        if (rooms && body.room >= 0 && std::find(rooms->begin(), rooms->end(), body.room) == rooms->end()) continue;
        Object* o = ObjectDB::get_instance(body.id);
        Node3D* n = Object::cast_to<Node3D>(o);
        if (!n || !n->is_inside_tree()) continue;
        const Transform3D T = n->get_global_transform();
        const Transform3D inv = T.affine_inverse();
        AABB lb = inv.xform(wbox);
        if (!lb.intersects(body.box)) continue;
        const Vector3 lo = (lb.position - body.box.position) / body.cell;
        const Vector3 hi = (lb.position + lb.size - body.box.position) / body.cell;
        const int x0 = std::max(0, (int)std::floor(lo.x)), x1 = std::min(body.nx - 1, (int)std::floor(hi.x));
        const int y0 = std::max(0, (int)std::floor(lo.y)), y1 = std::min(body.ny - 1, (int)std::floor(hi.y));
        const int z0 = std::max(0, (int)std::floor(lo.z)), z1 = std::min(body.nz - 1, (int)std::floor(hi.z));
        ++g_stamp_val;
        for (int x = x0; x <= x1; ++x)
            for (int y = y0; y <= y1; ++y)
                for (int z = z0; z <= z1; ++z)
                    for (int ti : body.cells[(x * body.ny + y) * body.nz + z]) {
                        const size_t key = ti;   // stempel liczony osobno dla każdego ciała
                        if (g_stamp.size() < body.v.size() / 3) g_stamp.resize(body.v.size() / 3, 0);
                        if (g_stamp[key] == g_stamp_val) continue;
                        g_stamp[key] = g_stamp_val;
                        WTri t;
                        t.v0 = T.xform(body.v[ti * 3]);
                        t.e1 = T.xform(body.v[ti * 3 + 1]) - t.v0;
                        t.e2 = T.xform(body.v[ti * 3 + 2]) - t.v0;
                        t.n = t.e1.cross(t.e2);
                        if (t.n.length_squared() < 1e-14) continue;
                        t.src = -2 - int(bi);
                        t.idx = ti;
                        t.surface = ti < (int)body.surface.size() ? body.surface[ti] : 0;
                        if (tri_overlaps(b, t)) out.push_back(t);
                    }
    }
}

// ---------------------------------------------------------------------------------------------------------------
// Etap 37: świat kolizji jak w Cc.dll — pokoje z wielokątami static_bsp i portal_bsp, obiekty z własnym BSP.
//   PhOBB::GetBspCollision 0x100399e0 / TraceBspNode 0x10039db0: od pokoju bryły; wielokąt portalu (CcObject
//     portal_type 0) nie jest przeszkodą — gdy OBB go nachodzi (pełny SAT), dołączany jest pokój docelowy;
//     obiekty dynamiczne pokoju (CcObject +0x198, BSP +0x15c) po wstępnym teście kul. Bez filtra materiałów.
//   PhLine::GetBspCollision 0x10038bd0 / TraceBspNode 0x100391d0: najbliższe trafienie, jednostronne
//     (kierunek·normalna ≥ 0, początek przed płaszczyzną, koniec za nią, tolerancja 1e-6), opcjonalnie dwustronne
//     (+0x37); trafienie w portal → dalszy odcinek od punktu trafienia w pokoju docelowym, t = t₁ + (1 − t₁)·t₂.
//   PhLine::GetPortalBspCollision 0x10039070 + CcRoom::TracePortals 0x100216c0: zmiana pokoju środka po
//     przecięciu wielokąta portal_bsp pokoju (CcPosition::SetPosAndTracePortals 0x1000d4e0).
struct WRoom {
    std::string name;
    std::vector<WTri> stat, portals;
    AABB box;
    double cell = 2.0;
    int nx = 1, ny = 1, nz = 1;
    std::vector<std::vector<int>> cells;
};
std::vector<WRoom> g_rooms;
std::vector<uint32_t> g_room_stamp;
uint32_t g_room_stamp_val = 0;

void room_build(WRoom& r) {
    if (r.stat.empty()) return;
    r.box = AABB(r.stat[0].v0, Vector3());
    for (const auto& t : r.stat) {
        r.box.expand_to(t.v0);
        r.box.expand_to(t.v0 + t.e1);
        r.box.expand_to(t.v0 + t.e2);
    }
    r.box.grow_by(0.01);
    const Vector3 s = r.box.size;
    r.cell = std::max(0.5, std::cbrt(s.x * s.y * s.z / std::max<double>(1.0, r.stat.size() / 4.0)));
    r.nx = std::max(1, (int)std::ceil(s.x / r.cell));
    r.ny = std::max(1, (int)std::ceil(s.y / r.cell));
    r.nz = std::max(1, (int)std::ceil(s.z / r.cell));
    r.cells.assign((size_t)r.nx * r.ny * r.nz, {});
    for (int i = 0; i < (int)r.stat.size(); ++i) {
        const WTri& t = r.stat[i];
        AABB tb(t.v0, Vector3());
        tb.expand_to(t.v0 + t.e1);
        tb.expand_to(t.v0 + t.e2);
        const Vector3 lo = (tb.position - r.box.position) / r.cell, hi = (tb.position + tb.size - r.box.position) / r.cell;
        for (int x = std::max(0, (int)lo.x); x <= std::min(r.nx - 1, (int)hi.x); ++x)
            for (int y = std::max(0, (int)lo.y); y <= std::min(r.ny - 1, (int)hi.y); ++y)
                for (int z = std::max(0, (int)lo.z); z <= std::min(r.nz - 1, (int)hi.z); ++z)
                    r.cells[(x * r.ny + y) * r.nz + z].push_back(i);
    }
}

template <class F>
void room_query(const WRoom& r, const AABB& q, F f) {
    if (r.stat.empty() || !q.intersects(r.box)) return;
    if (g_room_stamp.size() < r.stat.size()) g_room_stamp.resize(r.stat.size(), 0);
    ++g_room_stamp_val;
    const Vector3 lo = (q.position - r.box.position) / r.cell, hi = (q.position + q.size - r.box.position) / r.cell;
    const int x0 = std::max(0, (int)std::floor(lo.x)), x1 = std::min(r.nx - 1, (int)std::floor(hi.x));
    const int y0 = std::max(0, (int)std::floor(lo.y)), y1 = std::min(r.ny - 1, (int)std::floor(hi.y));
    const int z0 = std::max(0, (int)std::floor(lo.z)), z1 = std::min(r.nz - 1, (int)std::floor(hi.z));
    for (int x = x0; x <= x1; ++x)
        for (int y = y0; y <= y1; ++y)
            for (int z = z0; z <= z1; ++z)
                for (int i : r.cells[(x * r.ny + y) * r.nz + z]) {
                    if (g_room_stamp[i] == g_room_stamp_val) continue;
                    g_room_stamp[i] = g_room_stamp_val;
                    f(i);
                }
}

AABB obb_aabb(const Obb& b) {
    Vector3 ext;
    for (int i = 0; i < 3; ++i) ext += Vector3(std::abs(b.u[i].x), std::abs(b.u[i].y), std::abs(b.u[i].z)) * b.h[i];
    return AABB(b.c - ext, ext * 2.0);
}

// PhOBB::GetBspCollision: lista trójkątów nachodzących na OBB z pokoju startowego i pokoi za nachodzonymi portalami.
// rooms_out = przetworzone pokoje (PhCollidedRoom).
void collect_obb(const Obb& b, int room, bool use_static, bool use_dynamic, std::vector<WTri>& out,
                 std::vector<int>& rooms_out) {
    out.clear();
    rooms_out.clear();
    if (room < 0 || room >= (int)g_rooms.size()) return;
    rooms_out.push_back(room);
    const AABB q = obb_aabb(b);
    for (size_t k = 0; k < rooms_out.size(); ++k) {
        const WRoom& r = g_rooms[rooms_out[k]];
        if (use_static) {
            room_query(r, q, [&](int i) {
                const WTri& t = r.stat[i];
                if (t.portal >= 0) {
                    if (std::find(rooms_out.begin(), rooms_out.end(), t.portal) != rooms_out.end()) return;
                    if (tri_overlaps(b, t)) rooms_out.push_back(t.portal);
                    return;
                }
                if (tri_overlaps(b, t)) out.push_back(t);
            });
        }
    }
    if (use_dynamic) gather_tris(b, out, &rooms_out);
}

struct LineHit {
    bool hit = false;
    double t = 1e30;
    Vector3 normal;
    int surface = 0, portal = -1, src = -1, idx = -1, room = -1;
    bool back = false;           // Etap 170: PhLine +0x50 — trafienie od tyłu w trybie dwustronnym (Cc 0x10039417)
    uint64_t actor = 0;          // Etap 58: trafiony dynamiczny BSP aktora (węzeł) — tylko przy g_ray_actors
};
// Etap 58: odcinek pocisku (NfProjectile::DetectCollisions, AfEngine 0x10035ef0…0x100361de) [kod]:
//   PhLine::GetBspCollision trafia też dynamiczne BSP aktorów (CcObject +0x19c = UID aktora → zderzenie z aktorem),
//   własny BSP strzelającego wyłączony na czas testu (vtable +0x3c / +0x38 aktora 0x10035f2f / 0x10036097),
//   wielokąty o materiale 8 pomijane (0x10035f77, pętla GetBspCollision dalej).
bool g_ray_actors = false;
int g_ray_skip_surface = -1;

// test odcinka a→b z trójkątem jak PhLine::TraceBspNode (normalna = n/|n|, w głąb bryły)
bool line_tri(const Vector3& a, const Vector3& b, const WTri& t, bool two_sided, double& tt) {
    const Vector3 d = b - a;
    const double nl = t.n.length();
    if (nl < 1e-12) return false;
    const Vector3 un = t.n / nl;
    double sa = (a - t.v0).dot(un), sb = (b - t.v0).dot(un);
    if (d.dot(un) < 0.0) {
        if (!two_sided) return false;
        sa = -sa;
        sb = -sb;
    }
    if (!(sa <= 1e-6 && sb >= -1e-6)) return false;
    const double den = sa - sb;
    tt = std::abs(den) < 1e-12 ? 0.0 : sa / den;
    const Vector3 p = a + d * tt;
    // punkt w trójkącie (współrzędne barycentryczne względem e1, e2)
    const Vector3 w = p - t.v0;
    const double d11 = t.e1.dot(t.e1), d12 = t.e1.dot(t.e2), d22 = t.e2.dot(t.e2);
    const double w1 = w.dot(t.e1), w2 = w.dot(t.e2);
    const double det = d11 * d22 - d12 * d12;
    if (std::abs(det) < 1e-18) return false;
    const double u = (d22 * w1 - d12 * w2) / det, v = (d11 * w2 - d12 * w1) / det;
    const double eps = 1e-7;
    return u >= -eps && v >= -eps && u + v <= 1.0 + eps;
}

LineHit trace_line(const Vector3& a, const Vector3& b, int room, bool follow, bool use_static, bool use_dynamic,
                   bool two_sided, int depth = 0) {
    LineHit h;
    if (room < 0 || room >= (int)g_rooms.size() || depth > 8) return h;
    h.room = room;
    const WRoom& r = g_rooms[room];
    AABB q(a, Vector3());
    q.expand_to(b);
    q.grow_by(1e-3);
    if (use_static) {
        room_query(r, q, [&](int i) {
            double tt;
            if (r.stat[i].surface == g_ray_skip_surface) return;
            if (line_tri(a, b, r.stat[i], two_sided, tt) && tt < h.t) {
                h.hit = true;
                h.t = tt;
                h.normal = r.stat[i].n.normalized();
                h.surface = r.stat[i].surface;
                h.portal = r.stat[i].portal;
                h.back = (b - a).dot(r.stat[i].n) < 0.0;
                h.src = r.stat[i].src;   // Etap 60: indeks z world_add_room (room_build może zmienić kolejność)
                h.idx = r.stat[i].idx;
                h.actor = 0;
            }
        });
    }
    if (use_dynamic) {
        for (size_t bi = 0; bi < g_bodies.size(); ++bi) {
            const auto& body = g_bodies[bi];
            // ciała aktorów: w zderzeniu bryły (DetectCollisions) i w odcinku pocisku (g_ray_actors, Etap 58);
            // w pozostałych promieniach i sondach pomijane [Etap 38]
            if ((body.actor && !g_ray_actors) || !body.enabled) continue;
            if (g_skip_body && body.id == g_skip_body) continue;
            if (body.room >= 0 && body.room != room) continue;
            Node3D* n = Object::cast_to<Node3D>(ObjectDB::get_instance(body.id));
            if (!n || !n->is_inside_tree()) continue;
            const Transform3D T = n->get_global_transform();
            if (!T.affine_inverse().xform(q).intersects(body.box)) continue;
            for (int ti = 0; ti < (int)body.v.size() / 3; ++ti) {
                WTri t;
                t.v0 = T.xform(body.v[ti * 3]);
                t.e1 = T.xform(body.v[ti * 3 + 1]) - t.v0;
                t.e2 = T.xform(body.v[ti * 3 + 2]) - t.v0;
                t.n = t.e1.cross(t.e2);
                double tt;
                if ((ti < (int)body.surface.size() ? body.surface[ti] : 0) != g_ray_skip_surface && line_tri(a, b, t, two_sided, tt) && tt < h.t) {
                    h.hit = true;
                    h.t = tt;
                    h.normal = t.n.normalized();
                    h.surface = ti < (int)body.surface.size() ? body.surface[ti] : 0;
                    h.portal = -1;
                    h.src = -2 - int(bi);
                    h.actor = body.actor ? body.id : 0;
                    h.idx = ti;
                }
            }
        }
    }
    if (h.hit && h.portal >= 0 && follow) {
        const Vector3 p = a + (b - a) * h.t;
        LineHit h2 = trace_line(p, b, h.portal, follow, use_static, use_dynamic, two_sided, depth + 1);
        if (!h2.hit) return LineHit{false, 1e30, Vector3(), 0, -1, -1, -1, h.portal};
        h2.t = h.t + (1.0 - h.t) * h2.t;
        return h2;
    }
    return h;
}

// PhLine::GetPortalBspCollision z CcRoom::TracePortals: pokój końca odcinka a→b
int trace_portals(const Vector3& a, const Vector3& b, int room, int depth = 0) {
    if (room < 0 || room >= (int)g_rooms.size() || depth > 8) return room;
    const WRoom& r = g_rooms[room];
    double best = 1e30;
    int target = -1;
    for (const auto& t : r.portals) {
        double tt;
        if (line_tri(a, b, t, false, tt) && tt < best) {
            best = tt;
            target = t.portal;
        }
    }
    if (target < 0 || target == room) return room;
    return trace_portals(a + (b - a) * best, b, target, depth + 1);
}

}  // namespace

void OaAircraft::probe_ground(Vector3& force, Vector3& torque, const Basis& r) {
    // Sondy PhLine według AirCraft.type 0x10004ea8…0x10005ee5 [kod, Etap 36]. Wszystkie odcinki zaczynają się
    // w punkcie bryły (stałe w kodzie, bez skali typu) i kończą 0.12 niżej w układzie samolotu albo poziomo.
    // Siła s = (1 − t)·m, t = ułamek odcinka do trafienia (PhLine +0x38), działa wzdłuż osi „w górę” SAMOLOTU
    // (wiersz 1 macierzy z kwaternionu), nie wzdłuż normalnej; moment = p × F (CcRigidBody::ApplyForce 0x1002ace0).
    // Licznik +0x5e4: sondy liczone, gdy licznik ≥ 50 (wtedy −50); każde trafienie ustawia 50, więc przy kontakcie
    // sondy działają co krok, a w powietrzu co 51 kroków. Flaga ziemi +0x464 zmienia się tylko przy liczeniu sond.
    // Układ: w oryginale +X = prawe skrzydło, u nas +X = lewe — punkty mają zmieniony znak X.
    // Etap 37: w świecie kolizji z danych BSP odcinki idą przez PhLine pokoju samolotu, trafienie w wodę (15)
    // jest pomijane; siódma sonda (nos w locie odwróconym) — niżej.
    contact_ = 0;
    if (!collisions_) {
        on_ground_ = false;
        return;
    }
    if (probe_counter_ < 50) {
        ++probe_counter_;
        return;
    }
    probe_counter_ -= 50;
    on_ground_ = false;
    Ref<World3D> w = get_world_3d();
    if (w.is_null()) return;
    PhysicsDirectSpaceState3D* space = w->get_direct_space_state();
    if (!space) return;
    const Vector3 c = get_global_position();
    const Vector3 up = r.get_column(1).normalized();
    const double m = mass_;
    const bool world = !g_rooms.empty() && room_ >= 0;
    Vector3 hit_n;   // normalna trafienia w głąb bryły (PhLine +0x40)
    auto line = [&](const Vector3& a_local, const Vector3& b_local, double& t) -> bool {
        const Vector3 a = c + r.xform(a_local), b = c + r.xform(b_local);
        if (world) {
            // PhLine z pokojem samolotu, domyślne flagi (portale, statyczne, dynamiczne, jednostronnie);
            // trafienie w wodę (15) pomijane w kodzie sond (0x10004fb4…) [kod]
            const LineHit lh = trace_line(a, b, room_, true, true, true, false);
            if (lh.hit && dbg_active(c))
                UtilityFunctions::print(String("sonda t=%.3f ") % Array::make(sim_time_), a_local, "→", b_local, " t=", lh.t,
                                        " źródło=", lh.src, " pokój_samolotu=", room_, " indeks=", lh.idx, " pow=", lh.surface, " n=", lh.normal);
            if (!lh.hit || lh.surface == 15) return false;
            t = lh.t;
            hit_n = lh.normal;
            return t < 1.0;
        }
        Ref<PhysicsRayQueryParameters3D> q = PhysicsRayQueryParameters3D::create(a, b, collision_mask_);
        const Dictionary hit = space->intersect_ray(q);
        if (hit.is_empty()) return false;
        const Vector3 hp = hit["position"];
        const double len = (b - a).length();
        t = len > 1e-9 ? (hp - a).length() / len : 0.0;
        hit_n = -Vector3(hit["normal"]);   // Godot: normalna przedniej ściany (na zewnątrz)
        return t < 1.0;
    };
    auto apply_at = [&](const Vector3& p_local, const Vector3& f) {
        force += f;
        torque += r.xform(p_local).cross(f);
    };
    double g = 0, t = 0;
    const Vector3 dn(0, -0.12, 0);
    // 1. środek: siła bez momentu (ApplyForceOnly)
    if (line(Vector3(), dn, t)) {
        force += up * ((1.0 - t) * m);
        probe_counter_ = 50;
        on_ground_ = true;
        g = (1.0 - t) * 0.5;
    }
    // 2–3. koła główne (±0.2, 0, 0.2): siła w górę w punkcie początku odcinka
    static const Vector3 wheels[2] = {Vector3(-0.2, 0, 0.2), Vector3(0.2, 0, 0.2)};
    for (const Vector3& p : wheels) {
        if (!line(p, p + dn, t)) continue;
        apply_at(p, up * ((1.0 - t) * m));
        probe_counter_ = 50;
        on_ground_ = true;
        g = (1.0 - t + g) * 0.5;
    }
    // 4. ogon (0, 0, −0.2). W kodzie wywołanie ApplyForce ma ZAMIENIONE argumenty i odwrócony znak
    // (0x100056b6…0x100056e8: pierwszy argument = R·p, drugi = −s·góra): siłą staje się sam wektor R·p
    // (0.2 j. do tyłu), a moment (−s·góra) × R·p = R·p × (s·góra) — jak podparcie ogona, ale bez siły pionowej [kod]
    auto swapped = [&](const Vector3& p_local, double s) {
        const Vector3 rp = r.xform(p_local);
        force += rp;
        torque += (up * -s).cross(rp);
    };
    {
        const Vector3 p(0, 0, -0.2);
        if (line(p, p + dn, t)) {
            swapped(p, (1.0 - t) * m);
            probe_counter_ = 50;
            on_ground_ = true;
            g = (1.0 - t + g) * 0.5;
        }
    }
    // 5–6. skośne odcinki ze środka do przodu-w bok (±0.6, 0, 0.6): ściana przy skrzydle. Trafienie: moment jak
    // od siły s·góra w punkcie (±0.2, 0, 0.2) po stronie odcinka — prawy (0x100058c0…) z tą samą zamianą argumentów
    // co ogon, lewy (0x10005ab5…) zwykle. Flaga ziemi bez zmian.
    // Etap 39→40: mnożenie (1 − |góra_i|)·t przy trafieniu dotyczy pól +0x42c…+0x434, a nie pędu. To współczynniki
    // odległości kamery zza samolotu: konstruktor AfVehicle 0x1001aaf5…0x1001ab1f (+0x41c…+0x424 = przesunięcie
    // kamery, +0x428 = 0.7, +0x42c…+0x434 = 1), użycie przy ustawianiu kamery (+0x22c, CcCamera) w
    // AfVehicle::ProcessEvent 0x1001c743…0x1001c7bf, powrót do 1 o 0.25/s (AirCraft 0x10003dcf…). Prototyp do
    // Etapu 39 gasił tym pęd, przez co samolot hamował przed ścianą bez kontaktu bryły [kod].
    auto wall_hit = [&]() { probe_counter_ = 50; };
    bool wall_right = false;
    if (line(Vector3(), Vector3(-0.6, 0, 0.6), t)) {   // prawy w oryginale (0.6, 0, 0.6)
        swapped(Vector3(-0.2, 0, 0.2), (1.0 - t) * m);
        wall_hit();
        wall_right = true;
    }
    bool wall_any = false;
    if (line(Vector3(), Vector3(0.6, 0, 0.6), t)) {    // lewy w oryginale (−0.6, 0, 0.6)
        apply_at(Vector3(0.2, 0, 0.2), up * ((1.0 - t) * m));
        wall_hit();
        wall_any = true;
    }
    // 7. grzbiet w locie odwróconym (0x10005ba3…0x10005edc) [kod, Etap 37; odcinek poprawiony w Etapie 95]: tylko gdy
    // sondy 5 i 6 nie trafiły (bajt [esp+0x73], ustawiany na 1 w 0x10005774, zerowany przez trafienia 5 i 6) i oś
    // „góra” bryły ma składową pionową < 0 ([esp+0x84]). Odcinek ze środka do (0, 0.75, 0) bryły — wzdłuż osi „góra”,
    // czyli przy locie odwróconym w stronę ziemi: [esp+0x10] = 0, [esp+0x14] = 0.75 (zapis [esp+0x18] PO push edx
    // w 0x10005c16), [esp+0x18] = 0. Etap 37 odczytał (0, 0, 0.75) bez poprawki na push.
    // Trafienie (nie woda): s' = (n·v)·(1 − t)·m·12, n = normalna trafienia (w głąb), v = prędkość (+0x2f4).
    // Gdy s' > 0: ApplyForce(−s'·góra, 0.2·przód) (zwykła kolejność argumentów), ApplyTorqueOnly(0.5·s'·przód),
    // licznik +0x5e4 = 50 (mnożenie +0x42c… dotyczy kamery, nie pędu — Etap 40). Flaga ziemi bez zmian.
    // Moment podany wprost jako wektor: po odbiciu osi Z świata (lewo- → prawoskrętny) zmienia znak.
    if (!wall_any && !wall_right && up.y < 0.0 && line(Vector3(), Vector3(0, 0.75, 0), t)) {
        const Vector3 v = momentum_ / body_mass();
        const double s7 = hit_n.dot(v) * (1.0 - t) * m * 12.0;
        if (s7 > 0.0) {
            const Vector3 fwd = r.get_column(2).normalized();
            apply_at(Vector3(0, 0, 0.2), up * -s7);
            torque += fwd * (-0.5 * s7);
            wall_hit();
        }
    }
    if (on_ground_) contact_ = std::clamp(g, 0.0, 1.0);
}

void OaAircraft::register_actor_body(Node3D* node, const PackedVector3Array& faces) {
    register_collision_body(node, faces, -1, PackedInt32Array());
    if (!g_bodies.empty() && node && g_bodies.back().id == node->get_instance_id()) g_bodies.back().actor = true;
}

void OaAircraft::set_actor_body_enabled(Node3D* node, bool on) {
    if (!node) return;
    for (auto& b : g_bodies)
        if (b.actor && b.id == node->get_instance_id()) b.enabled = on;
}

void OaAircraft::set_collision_body_enabled(Node3D* node, bool on) {
    if (!node) return;
    for (auto& b : g_bodies)
        if (b.id == node->get_instance_id()) b.enabled = on;
}

void OaAircraft::register_collision_body(Node3D* node, const PackedVector3Array& faces, int room,
                                         const PackedInt32Array& surfaces) {
    if (!node || faces.size() < 3) return;
    TriBody body;
    body.id = node->get_instance_id();
    body.room = room;
    for (int64_t i = 0; i < surfaces.size(); ++i) body.surface.push_back(surfaces[i]);
    body.v.resize(faces.size() / 3 * 3);
    for (int64_t i = 0; i < (int64_t)body.v.size(); ++i) body.v[i] = faces[i];
    body.box = AABB(body.v[0], Vector3());
    for (const auto& p : body.v) body.box.expand_to(p);
    body.box.grow_by(0.01);
    const Vector3 s = body.box.size;
    body.cell = std::max(0.5, std::cbrt(s.x * s.y * s.z / std::max<double>(1.0, body.v.size() / 3.0 / 4.0)));
    body.nx = std::max(1, (int)std::ceil(s.x / body.cell));
    body.ny = std::max(1, (int)std::ceil(s.y / body.cell));
    body.nz = std::max(1, (int)std::ceil(s.z / body.cell));
    body.cells.assign((size_t)body.nx * body.ny * body.nz, {});
    for (int ti = 0; ti < (int)body.v.size() / 3; ++ti) {
        AABB tb(body.v[ti * 3], Vector3());
        tb.expand_to(body.v[ti * 3 + 1]);
        tb.expand_to(body.v[ti * 3 + 2]);
        const Vector3 lo = (tb.position - body.box.position) / body.cell;
        const Vector3 hi = (tb.position + tb.size - body.box.position) / body.cell;
        for (int x = std::max(0, (int)lo.x); x <= std::min(body.nx - 1, (int)hi.x); ++x)
            for (int y = std::max(0, (int)lo.y); y <= std::min(body.ny - 1, (int)hi.y); ++y)
                for (int z = std::max(0, (int)lo.z); z <= std::min(body.nz - 1, (int)hi.z); ++z)
                    body.cells[(x * body.ny + y) * body.nz + z].push_back(ti);
    }
    g_bodies.push_back(std::move(body));
}

void OaAircraft::clear_collision_bodies() {
    g_bodies.clear();
    g_rooms.clear();
}

// Etap 37: pokoje świata kolizji (dane z OaMission::world_collision): trójkąty static_bsp w układzie Godota
// (n = e1×e2 w głąb bryły), rodzaj powierzchni i pokój docelowy portalu (−1 = zwykły wielokąt).
int OaAircraft::world_add_room(const String& name, const PackedVector3Array& tris, const PackedInt32Array& surface,
                               const PackedInt32Array& portal) {
    WRoom r;
    r.name = name.utf8().get_data();
    for (int64_t i = 0; i + 2 < tris.size(); i += 3) {
        WTri t;
        t.v0 = tris[i];
        t.e1 = tris[i + 1] - t.v0;
        t.e2 = tris[i + 2] - t.v0;
        t.n = t.e1.cross(t.e2);
        t.src = (int)g_rooms.size();
        t.idx = int(i / 3);
        t.surface = i / 3 < surface.size() ? surface[i / 3] : 0;
        t.portal = i / 3 < portal.size() ? portal[i / 3] : -1;
        r.stat.push_back(t);
    }
    room_build(r);
    g_rooms.push_back(std::move(r));
    return (int)g_rooms.size() - 1;
}

void OaAircraft::world_set_room_portals(int room, const PackedVector3Array& tris, const PackedInt32Array& target) {
    if (room < 0 || room >= (int)g_rooms.size()) return;
    auto& v = g_rooms[room].portals;
    v.clear();
    for (int64_t i = 0; i + 2 < tris.size(); i += 3) {
        WTri t;
        t.v0 = tris[i];
        t.e1 = tris[i + 1] - t.v0;
        t.e2 = tris[i + 2] - t.v0;
        t.n = t.e1.cross(t.e2);
        t.portal = i / 3 < target.size() ? target[i / 3] : -1;
        v.push_back(t);
    }
}

int OaAircraft::world_room_count() { return (int)g_rooms.size(); }

// Etap 92: węzeł ciała dynamicznego z wyniku odcinka (source = −2 − indeks ciała) — odpowiednik obiektu trafionego
// wielokąta PhLine (Cc 0x1007c204 w imporcie AfEngine) do porównania z właścicielem (+0x19c).
Object* OaAircraft::world_body_node(int source) {
    const int bi = -2 - source;
    if (source > -2 || bi >= (int)g_bodies.size()) return nullptr;
    return ObjectDB::get_instance(g_bodies[bi].id);
}

// Etap 90/91: wielokąty światła z mapą (CcObject::AddVisiblePolygonsToRenderList, Cc 0x1001fdd0, lista +0x12c
// świateł z materiałem LightMap) [kod]: dla wielokąta o normalnej n̂ i świetle L o promieniu R (+0x150):
// d = |(v0 − L)·n̂|, gdy d < R: r = √(R² − d²), T = (v1 − v0)/|v1 − v0|/r, B = T × n̂,
// u_i = ((v_i − L)·T + 1)/2, v_i = ((v_i − L)·B + 1)/2; wielokąt pomijany, gdy wszystkie u < 0 albo > 1
// (tak samo v); trzecia współrzędna sin(d/R), w RenderLayerPolys (0x1001eb20) alfa = (1 − sin(d/R))·1.
// Port: trójkąty statyczne pokoju (BSP), bez portali; wynik — wierzchołki, uv, alfa (po trzy na trójkąt).
Dictionary OaAircraft::world_light_polys(int room, const Vector3& center, double radius) {
    PackedVector3Array vs;
    PackedVector2Array uvs;
    PackedFloat32Array al;
    Dictionary d;
    if (room >= 0 && room < (int)g_rooms.size() && radius > 0.0) {
        const WRoom& r = g_rooms[room];
        const AABB q(center - Vector3(radius, radius, radius), Vector3(radius, radius, radius) * 2.0);
        room_query(r, q, [&](int i) {
            const WTri& t = r.stat[i];
            if (t.portal >= 0) return;
            Vector3 n = t.e1.cross(t.e2);
            const double nl = n.length();
            const double el = t.e1.length();
            if (nl < 1e-12 || el < 1e-12) return;
            n /= nl;
            const Vector3 p0 = t.v0 - center;
            const double dist = std::abs(p0.dot(n));
            if (dist >= radius) return;
            const double rr = std::sqrt(radius * radius - dist * dist);
            if (rr < 1e-9) return;
            const Vector3 T = t.e1 / (el * rr);
            const Vector3 B = T.cross(n);
            const Vector3 p[3] = {p0, p0 + t.e1, p0 + t.e2};
            double u[3], v[3];
            for (int k = 0; k < 3; ++k) {
                u[k] = (p[k].dot(T) + 1.0) * 0.5;
                v[k] = (p[k].dot(B) + 1.0) * 0.5;
            }
            if ((u[0] < 0 && u[1] < 0 && u[2] < 0) || (u[0] > 1 && u[1] > 1 && u[2] > 1)) return;
            if ((v[0] < 0 && v[1] < 0 && v[2] < 0) || (v[0] > 1 && v[1] > 1 && v[2] > 1)) return;
            const float a = (float)(1.0 - std::sin(dist / radius));
            for (int k = 0; k < 3; ++k) {
                vs.push_back(p[k] + center);
                uvs.push_back(Vector2((real_t)u[k], (real_t)v[k]));
                al.push_back(a);
            }
        });
    }
    d["v"] = vs;
    d["uv"] = uvs;
    d["a"] = al;
    return d;
}

// Etap 230 (R78): ta sama warstwa dla trójkątów siatki rysowanej (po trzy wierzchołki w świecie, kolor materiału
// color2 jednej powierzchni) — wynik {v, uv, c}: c = kolor materiału z alfą (1 − sin(d/R)) [kod, jak wyżej].
Dictionary OaAircraft::light_polys_tris(const PackedVector3Array& tris, const Color& col, const Vector3& center, double radius) {
    PackedVector3Array vs;
    PackedVector2Array uvs;
    PackedColorArray cs;
    const int64_t n = tris.size() / 3;
    for (int64_t i = 0; i < n; ++i) {
        const Vector3 v0 = tris[i * 3];
        const Vector3 e1 = tris[i * 3 + 1] - v0;
        const Vector3 e2 = tris[i * 3 + 2] - v0;
        Vector3 nn = e1.cross(e2);
        const double nl = nn.length();
        const double el = e1.length();
        if (nl < 1e-12 || el < 1e-12) continue;
        nn /= nl;
        const Vector3 p0 = v0 - center;
        const double dist = std::abs(p0.dot(nn));
        if (dist >= radius) continue;
        const double rr = std::sqrt(radius * radius - dist * dist);
        if (rr < 1e-9) continue;
        const Vector3 T = e1 / (el * rr);
        const Vector3 B = T.cross(nn);
        const Vector3 p[3] = {p0, p0 + e1, p0 + e2};
        double u[3], v[3];
        for (int k = 0; k < 3; ++k) {
            u[k] = (p[k].dot(T) + 1.0) * 0.5;
            v[k] = (p[k].dot(B) + 1.0) * 0.5;
        }
        if ((u[0] < 0 && u[1] < 0 && u[2] < 0) || (u[0] > 1 && u[1] > 1 && u[2] > 1)) continue;
        if ((v[0] < 0 && v[1] < 0 && v[2] < 0) || (v[0] > 1 && v[1] > 1 && v[2] > 1)) continue;
        const float a = (float)(1.0 - std::sin(dist / radius));
        for (int k = 0; k < 3; ++k) {
            vs.push_back(p[k] + center);
            uvs.push_back(Vector2((real_t)u[k], (real_t)v[k]));
            cs.push_back(Color(col.r, col.g, col.b, a));
        }
    }
    Dictionary d;
    d["v"] = vs;
    d["uv"] = uvs;
    d["c"] = cs;
    return d;
}

int OaAircraft::world_room_index(const String& name) {
    const std::string n = name.utf8().get_data();
    for (size_t i = 0; i < g_rooms.size(); ++i) if (g_rooms[i].name == n) return (int)i;
    return -1;
}

String OaAircraft::world_room_name(int room) {
    return room >= 0 && room < (int)g_rooms.size() ? String(g_rooms[room].name.c_str()) : String();
}

// Odcinek jak PhLine::GetBspCollision: {hit, t, normal, surface, portal, room (pokój trafienia), source, index}
Dictionary OaAircraft::trace_world(const Vector3& from, const Vector3& to, int room, bool two_sided, bool follow_portals) {
    Dictionary d;
    const LineHit h = trace_line(from, to, room, follow_portals, true, true, two_sided);
    d["hit"] = h.hit;
    d["t"] = h.hit ? h.t : 1.0;
    d["normal"] = h.normal;
    d["surface"] = h.surface;
    d["portal"] = h.portal;
    d["room"] = h.room;
    d["source"] = h.src;
    d["index"] = h.idx;
    return d;
}

Dictionary OaAircraft::trace_projectile(const Vector3& from, const Vector3& to, int room, Node3D* shooter) {
    struct Scope {
        explicit Scope(uint64_t id) { g_ray_actors = true; g_ray_skip_surface = 8; g_skip_body = id; }
        ~Scope() { g_ray_actors = false; g_ray_skip_surface = -1; g_skip_body = 0; }
    } scope(shooter ? shooter->get_instance_id() : 0);
    const LineHit h = trace_line(from, to, room, true, true, true, true);
    Dictionary d;
    d["hit"] = h.hit;
    d["t"] = h.hit ? h.t : 1.0;
    d["normal"] = h.normal;
    d["surface"] = h.surface;
    d["room"] = h.room;
    d["actor"] = h.hit && h.actor ? Variant(ObjectDB::get_instance(h.actor)) : Variant();
    d["source"] = h.src;   // Etap 60: pokój trafionego wielokąta statycznego (≥ 0) albo −2 − ciało
    d["index"] = h.idx;    // indeks trójkąta w pokoju / ciele
    return d;
}

// Etap 59: PhLine z flagami jak w kodzie (Cc.dll, konstruktor 0x10038bb0: +0x34 portale, +0x35 obiekty dynamiczne,
// +0x36 BSP statyczne = 1, +0x37 dwustronnie = 0; GetBspCollision 0x10038bd0). Obiekty dynamiczne obejmują ciała
// aktorów (dynamiczny BSP pojazdów, AfVehicle::SetSkin) z pominięciem własnego; bez filtra materiałów.
Dictionary OaAircraft::trace_line_flags(const Vector3& from, const Vector3& to, int room, Node3D* self, bool use_static,
                                        bool use_dynamic, bool follow_portals, bool two_sided) {
    struct Scope {
        Scope(uint64_t id, bool act) { g_ray_actors = act; g_skip_body = id; }
        ~Scope() { g_ray_actors = false; g_skip_body = 0; }
    } scope(self ? self->get_instance_id() : 0, use_dynamic);
    const LineHit h = trace_line(from, to, room, follow_portals, use_static, use_dynamic, two_sided);
    Dictionary d;
    d["hit"] = h.hit;
    d["t"] = h.hit ? h.t : 1.0;
    d["normal"] = h.normal;
    d["surface"] = h.surface;
    d["room"] = h.room;
    d["actor"] = h.hit && h.actor ? Variant(ObjectDB::get_instance(h.actor)) : Variant();
    d["source"] = h.src;   // Etap 60: pokój trafionego wielokąta statycznego (≥ 0) albo −2 − ciało
    d["index"] = h.idx;    // indeks trójkąta w pokoju / ciele
    return d;
}

int OaAircraft::world_trace_portals(const Vector3& from, const Vector3& to, int room) {
    return trace_portals(from, to, room);
}

// Etap 58: WaterUnit.type 0x100025a0…0x10002b25 (procedura zderzenia pojazdu, wywoływana z listą wielokątów
// PhCollidedPolyList zebraną przez NfActor::DetectCollisions) [kod]:
//   1. CalcAuxiliary; PhOBB z kwaternionu +0x284, środek = położenie +0x278 + R·przesunięcie (+0x334),
//      półwymiary +0x340 (0x100025c2…0x1000281e);
//   2. z listy usuwane są wielokąty o materiale 15 (woda) — tylko 15, nie 8 jak w samolocie (0x1000282d…0x1000286f);
//   3. CcConstraint; dopóki GetCollisionAndBestFree(OBB) daje wielokąt: AttemptMove(−głębokość·oś) przesuwa środek,
//      AddPlane(−oś) (0x10002886…0x10002967);
//   4. punkt styku r = styk wielokąta (+0x74) − środek + R·przesunięcie, czyli względem położenia bryły;
//      w wodzie (+0x465): CalcAuxiliary i StaticCollision(r, −normalna, e = 0.1) (0x3dcccccd, 0x100029f0…0x10002a57);
//      poza wodą: ResetForceAndTorque, pęd i moment pędu := 0 (0x10002a5f…0x10002a89);
//   5. +0x414 := −5; GetCollision(OBB, true) — zostają wciąż nachodzące (0x10002a8f…0x10002abc);
//   6. położenie := środek − R·przesunięcie (0x10002ac2…0x10002b04).
// Konwencja normalnej i odbicia jak w collide_obb_cc (AirCraft.type 0x100080f9…, ta sama budowa wywołania).
Dictionary OaAircraft::water_unit_collide(Node3D* self, const Vector3& pos, const Basis& r, const Vector3& offset,
                                          const Vector3& half, int room, const Vector3& momentum,
                                          const Vector3& ang_momentum, const Vector3& inv_inertia, double mass,
                                          bool in_water) {
    return vehicle_collide(self, pos, r, offset, half, room, momentum, ang_momentum, inv_inertia, mass, false,
                           in_water ? 0.1 : -1.0);
}

// Etap 59: ta sama pętla dla pojazdu naziemnego — GroundUnit.type 0x10003a90…0x10003ff0 [kod]: usuwa wielokąty
// o materiale 15 i 8 (0x10003d4c / 0x10003d5e), zawsze StaticCollision(r, −normalna, e = 0.01) (0x3c23d70a,
// 0x10003f11…0x10003f52), +0x414 := −5. restitution < 0 — zerowanie pędu (WaterUnit poza wodą).
Dictionary OaAircraft::vehicle_collide(Node3D* self, const Vector3& pos, const Basis& r, const Vector3& offset,
                                       const Vector3& half, int room, const Vector3& momentum,
                                       const Vector3& ang_momentum, const Vector3& inv_inertia, double mass,
                                       bool skip_barrier, double restitution) {
    const bool in_water = restitution >= 0.0;
    Dictionary d;
    Vector3 p = momentum, L = ang_momentum;
    const Vector3 roff = r.xform(offset);
    Obb b;
    b.c = pos + roff;
    b.u[0] = r.get_column(0);
    b.u[1] = r.get_column(1);
    b.u[2] = r.get_column(2);
    b.h[0] = half.x;
    b.h[1] = half.y;
    b.h[2] = half.z;
    std::vector<WTri> list;
    std::vector<int> rooms;
    struct SkipSelf {
        explicit SkipSelf(uint64_t id) { g_skip_body = id; }
        ~SkipSelf() { g_skip_body = 0; }
    } skip_self(self ? self->get_instance_id() : 0);
    if (!g_rooms.empty() && room >= 0) collect_obb(b, room, true, true, list, rooms);
    else gather_tris(b, list);
    list.erase(std::remove_if(list.begin(), list.end(),
                              [&](const WTri& t) { return t.surface == 15 || (skip_barrier && t.surface == 8); }),
               list.end());
    auto inv_i = [&](const Vector3& x) {
        const Vector3 l = r.xform_inv(x);
        return r.xform(Vector3(l.x * inv_inertia.x, l.y * inv_inertia.y, l.z * inv_inertia.z));
    };
    std::vector<Vector3> planes;
    int hits = 0;
    while (!list.empty()) {
        int bi = -1;
        double bd = 0;
        for (int i = 0; i < (int)list.size(); ++i) {
            if (!tri_best_axis(b, list[i])) continue;
            if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
        }
        if (bi < 0) break;
        const WTri t = list[bi];
        const Vector3 mv = attempt_move(planes, -t.axis * t.depth);
        b.c += mv;
        const Vector3 pn = -t.axis;
        bool dup = false;
        for (const auto& q : planes) if (q.dot(pn) > 0.999) { dup = true; break; }
        if (!dup) planes.insert(planes.begin(), pn);
        ++hits;
        if (in_water) {
            const Vector3 rr = t.contact - (b.c - roff);
            const Vector3 v = p / mass;
            const Vector3 wv = inv_i(L);
            const double vrel = (v + wv.cross(rr)).dot(pn);
            if (vrel < 0) {
                const double kden = 1.0 / mass + pn.dot(inv_i(rr.cross(pn)).cross(rr));
                const double j = -(1.0 + restitution) * vrel / kden;
                p += pn * j;
                L += rr.cross(pn * j);
            }
        } else {
            p = Vector3();
            L = Vector3();
        }
        list.erase(list.begin() + bi);
        std::vector<WTri> keep;
        for (const auto& q : list)
            if (tri_overlaps(b, q)) keep.push_back(q);
        list.swap(keep);
        if (hits > 256) break;   // zabezpieczenie prototypu
    }
    d["pos"] = b.c - roff;
    d["momentum"] = p;
    d["ang_momentum"] = L;
    d["hits"] = hits;
    d["reset"] = hits > 0 && !in_water;
    return d;
}

// Etap 46: AfPickup::Update, część ruchu [kod AfEngine]:
//   1. PhLine pos → pos + v·dt w pokoju (+0x84), static i dynamic (+0x34/+0x35 = 1), jednostronnie (+0x37 = 0);
//      trafienie → koniec := pos + (koniec − pos)·t (0x10018037…).
//   2. CcPosition::SetPosAndTracePortals(koniec, 0.01) (0x100180b8) — zmiana pokoju przez portale.
//   3. PhSphere w nowym położeniu, promień 0.3 (0x3e99999a), PhSphere::GetBspCollision + GetPolyList; dopóki
//      GetCollisionAndBestFree daje wielokąt: korekta −głębokość·oś przez CcConstraint::AttemptMove, AddPlane,
//      v := RotateByVector(oś, π)·(−0.58, −0.64, −0.58) (stałe 0x1007da90/0x1007da8c), czyli odbicie
//      v − 2(v·n)n z tłumieniem; GetCollision(sphere, true) — zostają wciąż nachodzące.
//   4. SetPosAndTracePortals(środek kuli, 0.01) (0x100182a7).
// Wybór wielokąta i głębokość: najbliższy punkt trójkąta do środka kuli, wejście gdy |d płaszczyzny| ≤ r
// (PhCollidedPolyList::GetCollisionAndBestFree(PhSphere) Cc 0x10036150 — dalsze testy krawędzi odtworzone
// jako najbliższy punkt; [kod częściowo]). Największa głębokość jak w wersji OBB.
static Vector3 closest_on_tri(const Vector3& p, const WTri& t) {
    const Vector3 a = t.v0, b = t.v0 + t.e1, c = t.v0 + t.e2;
    const Vector3 ab = b - a, ac = c - a, ap = p - a;
    const double d1 = ab.dot(ap), d2 = ac.dot(ap);
    if (d1 <= 0 && d2 <= 0) return a;
    const Vector3 bp = p - b;
    const double d3 = ab.dot(bp), d4 = ac.dot(bp);
    if (d3 >= 0 && d4 <= d3) return b;
    const double vc = d1 * d4 - d3 * d2;
    if (vc <= 0 && d1 >= 0 && d3 <= 0) return a + ab * (d1 / (d1 - d3));
    const Vector3 cp = p - c;
    const double d5 = ab.dot(cp), d6 = ac.dot(cp);
    if (d6 >= 0 && d5 <= d6) return c;
    const double vb = d5 * d2 - d1 * d6;
    if (vb <= 0 && d2 >= 0 && d6 <= 0) return a + ac * (d2 / (d2 - d6));
    const double va = d3 * d6 - d5 * d4;
    if (va <= 0 && (d4 - d3) >= 0 && (d5 - d6) >= 0) return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)));
    const double den = 1.0 / (va + vb + vc);
    return a + ab * (vb * den) + ac * (vc * den);
}

// PhCollidedPolyList::GetCollisionAndBestFree(PhSphere) (Cc 0x10036150…0x10036d36) [kod, Etap 47]:
//   wielokąt wchodzi, gdy |d płaszczyzny| ≤ r; rzut środka na płaszczyznę wewnątrz trójkąta (testy krawędzi
//   0x100365ca…0x100365fb) → głębokość r − |d|, oś = −normalna wielokąta Cc (u nas n̂, „w głąb bryły”), także gdy
//   środek jest za płaszczyzną. Poza trójkątem: najbliższy punkt krawędzi (0x1003672d…, 0x10036a91…) albo
//   wierzchołka (0x10036b42…, |v − c|² = |v − P|² + d²) musi leżeć bliżej niż r; głębokość r − odległość,
//   oś = punkt − środek BEZ normalizacji (CcCoord3d::operator− 0x10010a50), czyli długości r − głębokość.
//   Wybór: największa głębokość (+0x20), punkt styku +0x74.
static bool sphere_tri(const Vector3& c, double r, WTri& t) {
    const Vector3 n = t.n.normalized();
    const double dp = (c - t.v0).dot(n);
    if (std::abs(dp) > r) return false;
    const Vector3 p = c - n * dp;   // rzut środka na płaszczyznę
    const Vector3 q = closest_on_tri(c, t);
    if (q.distance_squared_to(p) < 1e-12) {
        t.axis = n;
        t.depth = r - std::abs(dp);
        t.contact = p;
        return true;
    }
    const Vector3 d = q - c;
    const double l2 = d.length_squared();
    if (l2 >= r * r) return false;
    t.axis = d;   // bez normalizacji, jak w kodzie
    t.depth = r - std::sqrt(l2);
    t.contact = q;
    return true;
}

Dictionary OaAircraft::pickup_step(const Vector3& pos, const Vector3& vel, double dt, int room, double radius) {
    Dictionary d;
    Vector3 v = vel;
    Vector3 end = pos + v * dt;
    bool collided = false;
    if (room >= 0 && room < (int)g_rooms.size()) {
        const LineHit h = trace_line(pos, end, room, true, true, true, false);
        if (h.hit && h.t < 1.0) end = pos + (end - pos) * h.t;
        room = trace_portals(pos, end, room);
        Vector3 c = end;
        Obb b;
        b.c = c;
        b.u[0] = Vector3(1, 0, 0);
        b.u[1] = Vector3(0, 1, 0);
        b.u[2] = Vector3(0, 0, 1);
        b.h[0] = b.h[1] = b.h[2] = radius;
        std::vector<WTri> list;
        std::vector<int> rooms;
        collect_obb(b, room, true, true, list, rooms);
        std::vector<Vector3> planes;
        int iter = 0;
        while (!list.empty() && iter++ < 64) {
            int bi = -1;
            double bd = 0;
            for (int i = 0; i < (int)list.size(); ++i) {
                if (!sphere_tri(c, radius, list[i])) continue;
                if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
            }
            if (bi < 0) break;
            const WTri t = list[bi];
            const Vector3 mv = attempt_move(planes, -t.axis * t.depth);
            c += mv;
            // AddPlane(−oś) z surowym wektorem (CcConstraint::AddPlane 0x10025ed0: pomija, gdy iloczyn z istniejącą > 0.999)
            const Vector3 pn = -t.axis;
            bool dup = false;
            for (const auto& p : planes) if (p.dot(pn) > 0.999) { dup = true; break; }
            if (!dup) planes.insert(planes.begin(), pn);
            // RotateByVector (Cc 0x1002b9c0) normalizuje oś
            const Vector3 un = pn.length_squared() > 0.0 ? pn.normalized() : pn;
            v = (v - un * (2.0 * v.dot(un))) * Vector3(0.58, 0.64, 0.58);
            collided = true;
            list.erase(list.begin() + bi);
            std::vector<WTri> keep;
            for (auto& q : list) {
                WTri w = q;
                if (sphere_tri(c, radius, w)) keep.push_back(q);
            }
            list.swap(keep);
        }
        room = trace_portals(end, c, room);
        end = c;
    }
    d["pos"] = end;
    d["v"] = v;
    d["room"] = room;
    d["collided"] = collided;
    return d;
}

// Etap 275 (R116): kamera pauzy — NfMission::ProcessEvent, zdarzenie 5 przy +0x508 (AfEngine 0x1002b341…0x1002b6b5) [kod]:
//   własny BSP pojazdu gracza wyłączony (vtable +0x3c / +0x38); PhSphere r = 0.4 w położeniu kamery (+0x94), pokój
//   kamery, +0x39 = +0x3a = 1 (statyczne i dynamiczne BSP); z listy usuwane wielokąty, których materiał ma +0x5c = 0 albo
//   8; pętla GetCollisionAndBestFree → AttemptMove(−głębokość·oś), AddPlane(−oś), usunięcie wielokąta, GetCollision.
//   Wynik: nowe położenie (różnicę zmniejsza f w mission_game) i pokój po SetPosAndTracePortals.
Dictionary OaAircraft::pause_camera_push(const Vector3& pos, int room, Object* skip_actor) {
    Dictionary d;
    Vector3 c = pos;
    int out_room = room;
    if (room >= 0 && room < (int)g_rooms.size()) {
        const uint64_t prev_skip = g_skip_body;
        g_skip_body = skip_actor ? skip_actor->get_instance_id() : 0;
        Obb b;
        b.c = c;
        b.u[0] = Vector3(1, 0, 0);
        b.u[1] = Vector3(0, 1, 0);
        b.u[2] = Vector3(0, 0, 1);
        b.h[0] = b.h[1] = b.h[2] = 0.4;
        std::vector<WTri> all, list;
        std::vector<int> rooms;
        collect_obb(b, room, true, true, all, rooms);
        g_skip_body = prev_skip;
        for (const auto& t : all)
            if (t.surface != 0 && t.surface != 8) list.push_back(t);
        std::vector<Vector3> planes;
        int iter = 0;
        while (!list.empty() && iter++ < 64) {
            int bi = -1;
            double bd = 0;
            for (int i = 0; i < (int)list.size(); ++i) {
                if (!sphere_tri(c, 0.4, list[i])) continue;
                if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
            }
            if (bi < 0) break;
            const WTri t = list[bi];
            c += attempt_move(planes, -t.axis * t.depth);
            const Vector3 pn = -t.axis;
            bool dup = false;
            for (const auto& p : planes) if (p.dot(pn) > 0.999) { dup = true; break; }
            if (!dup) planes.insert(planes.begin(), pn);
            list.erase(list.begin() + bi);
            std::vector<WTri> keep;
            for (auto& q : list) {
                WTri w = q;
                if (sphere_tri(c, 0.4, w)) keep.push_back(q);
            }
            list.swap(keep);
        }
        out_room = trace_portals(pos, c, room);
    }
    d["pos"] = c;
    d["room"] = out_room;
    return d;
}

// Etap 170: ruch kamery swobodnej edytora domu (Dogfighter.exe 0x42a4d0…0x42ab7a) [kod]:
//   kroki s = min(1, 0.4/|m|), t = s, 2s, … ≤ 1; w każdym kroku środek kuli P = kamera + m·t (od położenia startowego,
//   nie od wyniku poprzedniego kroku), pokój kuli zmieniany przez PhLine::GetPortalBspCollision (poprzedni → P), gdy
//   wynik ≠ pokój kamery i pokój ma węzły _aim/_cam (0x42b640);
//   kula PhSphere r = 0.4 (+0x39 = 1, obiekty dynamiczne +0x3a = 0 — Cc 0x10037a08), wielokąty bez materiałów 15 i 8
//   oraz bez portali (portal_type 0) do pokoi z _aim/_cam; wielokąt portalu do pokoju bez nich jest ścianą;
//   pętla GetCollisionAndBestFree → AttemptMove(−głębokość·oś), AddPlane(−oś), GetCollision — jak pickup_step;
//   po kuli odcinek w dół 8 j. (statyczne BSP, dwustronnie, bez portali): trafienie od przodu → dalej; inaczej odcinek
//   28 j.: trafienie od przodu → koniec ruchu w P; brak podłogi albo trafienie od tyłu → powrót do poprzedniego
//   punktu (t − s) i koniec. Koniec ruchu także po zderzeniu kuli. Wynik: pozycja i pokój kuli.
Dictionary OaAircraft::editor_camera_move(const Vector3& pos, const Vector3& m, int room, const PackedByteArray& room_ok) {
    Dictionary d;
    d["pos"] = pos;
    d["room"] = room;
    d["collided"] = false;
    const double mm = m.length_squared();
    if (mm < 9.999999747378752e-06 || room < 0 || room >= (int)g_rooms.size()) return d;
    auto ok = [&](int r) { return r >= 0 && r < room_ok.size() && room_ok[r] != 0; };
    const double radius = 0.4;
    double s = radius / std::sqrt(mm);
    if (s > 1.0) s = 1.0;
    int sroom = room;
    Vector3 c = pos;
    bool collided = false;
    for (double t = s; t <= 1.0 && !collided; t += s) {
        const Vector3 prev = pos + m * (t - s);
        c = pos + m * t;
        const int nr = trace_portals(prev, c, sroom);
        if (nr != sroom && nr != room && ok(nr)) sroom = nr;
        // PhSphere::GetBspCollision w pokoju kuli
        Obb b;
        b.c = c;
        b.u[0] = Vector3(1, 0, 0);
        b.u[1] = Vector3(0, 1, 0);
        b.u[2] = Vector3(0, 0, 1);
        b.h[0] = b.h[1] = b.h[2] = radius;
        std::vector<WTri> list;
        std::vector<int> rooms;
        rooms.push_back(sroom);
        const AABB q = obb_aabb(b);
        for (size_t k = 0; k < rooms.size(); ++k) {
            const WRoom& r = g_rooms[rooms[k]];
            room_query(r, q, [&](int i) {
                const WTri& tr = r.stat[i];
                if (tr.surface == 15 || tr.surface == 8) return;   // 0x42a7d0 / 0x42a7e2
                if (tr.portal >= 0 && ok(tr.portal)) {             // 0x42a7f6…0x42a82e
                    if (std::find(rooms.begin(), rooms.end(), tr.portal) == rooms.end() && tri_overlaps(b, tr))
                        rooms.push_back(tr.portal);
                    return;
                }
                WTri w = tr;
                if (sphere_tri(c, radius, w)) list.push_back(tr);
            });
        }
        std::vector<Vector3> planes;
        int iter = 0;
        while (!list.empty() && iter++ < 64) {
            int bi = -1;
            double bd = 0;
            for (int i = 0; i < (int)list.size(); ++i) {
                if (!sphere_tri(c, radius, list[i])) continue;
                if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
            }
            if (bi < 0) break;
            collided = true;   // 0x42a871
            const WTri tr = list[bi];
            c += attempt_move(planes, -tr.axis * tr.depth);
            const Vector3 pn = -tr.axis;
            bool dup = false;
            for (const auto& p : planes) if (p.dot(pn) > 0.999) { dup = true; break; }
            if (!dup) planes.insert(planes.begin(), pn);
            list.erase(list.begin() + bi);
            std::vector<WTri> keep;
            for (auto& qq : list) {
                WTri w = qq;
                if (sphere_tri(c, radius, w)) keep.push_back(qq);
            }
            list.swap(keep);
        }
        // podłoga pod kulą (0x42a977…0x42aae8)
        LineHit h = trace_line(c, c - Vector3(0, 8.0, 0), sroom, false, true, false, true);
        if (h.hit && !h.back) continue;
        bool floor = false;
        if (!h.back) {
            h = trace_line(c, c - Vector3(0, 28.0, 0), sroom, false, true, false, true);
            floor = h.hit && !h.back;
        }
        if (!floor) {
            c = prev;
            sroom = room;
        }
        collided = true;
    }
    d["pos"] = c;
    d["room"] = sroom;
    d["collided"] = collided;
    return d;
}

// Etap 170: ruch trzymanego obiektu edytora domu (Dogfighter.exe 0x42ce10…0x42d7a6) [kod]:
//   OBB: osie i środek prostopadłościanu obiektu, półwymiary szablonu (+0x40) nie mniejsze niż 0.005;
//   kroki s = min(półwymiar)/|m| (≤ 1; |m| = 0 → 1), punkty P = c₀ + m·t od położenia startowego;
//   odcinek poprzedni → P (bez portali, jednostronnie) trafiający wielokąt portalu (typ 0 z pokojem) → pokój OBB =
//   pokój portalu, a gdy pokój ma _aim/_cam — także pokój kamery (0x42d1bd…0x42d21e);
//   podłoga: odcinek P → P − 8 (z portalami), potem P − 25; brak → powrót do poprzedniego punktu i pokoju (0x42d557);
//   GetBspCollision OBB (statyczne BSP, obiekty dynamiczne gdy `falling` = +0x48d): bez materiałów 15 i 8;
//   wielokąty portali → obiekt nie do postawienia (+0x48c = 0) i usunięte z listy; po nich półwymiary += 0.007
//   (narastająco) i pętla GetCollisionAndBestFree → AttemptMove / AddPlane / GetCollision (koniec ruchu);
//   na końcu OBB z półwymiarami szablonu tylko z obiektami dynamicznymi (+0x49 = 1, +0x4a = 0) — trafienie → +0x48c = 0.
Dictionary OaAircraft::editor_object_move(Node3D* self, const Vector3& center, const Basis& axes, const Vector3& half,
                                          const Vector3& m, int room, const PackedByteArray& room_ok, bool falling) {
    Dictionary d;
    auto ok = [&](int r) { return r >= 0 && r < room_ok.size() && room_ok[r] != 0; };
    struct SkipSelf {
        explicit SkipSelf(uint64_t id) { g_skip_body = id; }
        ~SkipSelf() { g_skip_body = 0; }
    } skip_self(self ? self->get_instance_id() : 0);
    Obb b;
    b.u[0] = axes.get_column(0).normalized();
    b.u[1] = axes.get_column(1).normalized();
    b.u[2] = axes.get_column(2).normalized();
    double h[3] = {std::max((double)half.x, 0.004999999888241291), std::max((double)half.y, 0.004999999888241291),
                   std::max((double)half.z, 0.004999999888241291)};
    const double hmin = std::min(h[0], std::min(h[1], h[2]));
    const double mm = m.length_squared();
    double s = mm == 0.0 ? 1.0 : hmin / std::sqrt(mm);
    if (s > 1.0) s = 1.0;
    bool valid = true, collided = false;
    int oroom = room, cam_room = -1;
    Vector3 c = center;
    const bool world = !g_rooms.empty() && room >= 0 && room < (int)g_rooms.size();
    for (double t = s; t <= 1.0 && !collided; t += s) {
        const Vector3 prev = center + m * (t - s);
        c = center + m * t;
        if (!world) continue;
        const LineHit lh = trace_line(prev, c, oroom, false, true, false, false);
        if (lh.hit && lh.portal >= 0) {
            if (ok(lh.portal)) cam_room = lh.portal;
            oroom = lh.portal;
        }
        LineHit fh = trace_line(c, c - Vector3(0, 8.0, 0), oroom, true, true, false, false);
        if (!fh.hit) fh = trace_line(c, c - Vector3(0, 25.0, 0), oroom, true, true, false, false);
        if (!fh.hit) {
            c = prev;
            if (oroom != room) cam_room = room;
            oroom = room;
            break;
        }
        b.c = c;
        b.h[0] = h[0];
        b.h[1] = h[1];
        b.h[2] = h[2];
        std::vector<WTri> list;
        std::vector<int> rooms;
        rooms.push_back(oroom);
        const AABB q = obb_aabb(b);
        bool any = false;   // GetBspCollision (0x42d309)
        for (size_t k = 0; k < rooms.size(); ++k) {
            const WRoom& r = g_rooms[rooms[k]];
            room_query(r, q, [&](int i) {
                const WTri& tr = r.stat[i];
                if (!tri_overlaps(b, tr)) return;
                any = true;
                if (tr.portal >= 0) {
                    valid = false;   // 0x42d396
                    if (std::find(rooms.begin(), rooms.end(), tr.portal) == rooms.end()) rooms.push_back(tr.portal);
                    return;
                }
                if (tr.surface == 15 || tr.surface == 8) return;
                list.push_back(tr);
            });
        }
        if (falling) {
            const size_t n0 = list.size();
            gather_tris(b, list, &rooms);
            if (list.size() > n0) any = true;
        }
        list.erase(std::remove_if(list.begin(), list.end(), [](const WTri& tr) { return tr.surface == 15 || tr.surface == 8; }),
                   list.end());
        if (!any) continue;
        // 0x42d3b0: półwymiary + 0.007 (zostają do końca ruchu)
        for (double& x : h) x += 0.007000000216066837;
        b.h[0] = h[0];
        b.h[1] = h[1];
        b.h[2] = h[2];
        std::vector<Vector3> planes;
        int iter = 0;
        while (!list.empty() && iter++ < 64) {
            int bi = -1;
            double bd = 0;
            for (int i = 0; i < (int)list.size(); ++i) {
                if (!tri_best_axis(b, list[i])) continue;
                if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
            }
            if (bi < 0) break;
            collided = true;
            const WTri tr = list[bi];
            b.c += attempt_move(planes, -tr.axis * tr.depth);
            const Vector3 pn = -tr.axis;
            bool dup = false;
            for (const auto& p : planes) if (p.dot(pn) > 0.999) { dup = true; break; }
            if (!dup) planes.insert(planes.begin(), pn);
            list.erase(list.begin() + bi);
            std::vector<WTri> keep;
            for (const auto& qq : list)
                if (tri_overlaps(b, qq)) keep.push_back(qq);
            list.swap(keep);
        }
        c = b.c;
    }
    // 0x42d715…0x42d760: kontrola końcowa z obiektami dynamicznymi — tylko gdy obiekt nie spada (argument +0x48d,
    // 0x42d700 → 0x42d767); przy spadaniu obiekty dynamiczne są już w głównej liście kolizji (Etap 264) [kod].
    // Wynik funkcji (0x42d786, bajt [esp+0x13]): kolizja w pętli (0x42d423), bez spadania nadpisany wynikiem kontroli
    // końcowej — w porcie „collided”, kontrola końcowa w „valid”.
    b.c = c;
    b.h[0] = half.x;
    b.h[1] = half.y;
    b.h[2] = half.z;
    if (!falling) {
        std::vector<WTri> dyn;
        std::vector<int> rooms;
        rooms.push_back(oroom);
        gather_tris(b, dyn, world ? &rooms : nullptr);
        for (const auto& tr : dyn)
            if (tri_overlaps(b, tr)) { valid = false; break; }
    }
    d["center"] = c;
    d["room"] = oroom;
    d["cam_room"] = cam_room;
    d["valid"] = valid;
    d["collided"] = collided;
    return d;
}

int OaAircraft::collision_body_count() { return (int)g_bodies.size(); }

// Pętla zderzenia jak w AirCraft.type 0x10007ec1…0x10008177 [kod]. Zwraca false, gdy brak zarejestrowanych ciał
// (wtedy działa dawna odpowiedź przez Godot — testy bez poziomu).
bool OaAircraft::collide_obb_cc(const Basis& r, Vector3& pos) {
    const bool world = !g_rooms.empty() && room_ >= 0;
    if (g_bodies.empty() && !world) return false;
    Obb b;
    b.c = pos;
    b.u[0] = r.get_column(0);
    b.u[1] = r.get_column(1);
    b.u[2] = r.get_column(2);
    b.h[0] = 0.25 * type_scale_;
    b.h[1] = 0.06;
    b.h[2] = 0.25 * type_scale_;
    // Etap 103 — AirCraft GetOBB (vtable +0x50, AirCraft.type 0x10007670…0x100077fb) [kod]: osie OBB (+0x370) to
    // macierz z kwaternionu +0x284…+0x290 obrócona CcMatrixRot::RotateByVector(oś „góra” +0x37c, π/4 = 0x3f490fdb),
    // czyli bryła obrócona o 45° wokół osi pionowej samolotu — narożniki na nosie, ogonie i końcówkach skrzydeł.
    // Półwymiary +0x340 = +0x334 (0) + +0x328 = (typ+0xe0·k, 0.06, to samo) (konstruktor 0x10001edb…0x10001f45);
    // przy h0 = h2 zwrot obrotu nie ma znaczenia. Do Etapu 102 port używał osi samolotu bez obrotu.
    {
        const double c45 = std::sqrt(0.5);
        const Vector3 a0 = b.u[0], a2 = b.u[2];
        b.u[0] = (a0 + a2) * c45;
        b.u[2] = (a2 - a0) * c45;
    }
    std::vector<WTri> list;
    struct SkipSelf {
        explicit SkipSelf(uint64_t id) { g_skip_body = id; }
        ~SkipSelf() { g_skip_body = 0; }
    } skip_self(get_instance_id());
    if (world) {
        // NfActor::DetectCollisions (AfEngine 0x10026640) z buforem (+0x9e = 1 w konstruktorze AirCraft 0x10002257):
        // duży prostopadłościan osiowy (+0xa0) zbiera wielokąty statyczne (portale tak, obiekty dynamiczne nie);
        // zbierany od nowa, gdy OBB z niego wystaje albo przy pierwszym kroku (+0x9d).
        const Vector3 v = momentum_ / body_mass();
        Vector3 ext_b;
        for (int i = 0; i < 3; ++i) ext_b += Vector3(std::abs(b.u[i].x), std::abs(b.u[i].y), std::abs(b.u[i].z)) * b.h[i];
        if (!cache_list_) cache_list_ = std::make_shared<std::vector<WTri>>();
        auto& cache = *static_cast<std::vector<WTri>*>(cache_list_.get());
        const Vector3 dc = b.c - cache_c_;
        if (cache_dirty_ || cache_room_ != room_ || std::abs(dc.x) + ext_b.x >= cache_ext_.x ||
            std::abs(dc.y) + ext_b.y >= cache_ext_.y || std::abs(dc.z) + ext_b.z >= cache_ext_.z) {
            cache_dirty_ = false;
            const double rr0 = std::sqrt(b.h[0] * b.h[0] + b.h[1] * b.h[1] + b.h[2] * b.h[2]) + 0.01;
            cache_ext_ = Vector3(std::abs(v.x) * 0.75 + rr0 * 2.5, rr0 * 1.5 + std::abs(v.y) * 0.5,
                                 std::abs(v.z) * 0.75 + rr0 * 2.5);
            Vector3 off = v;
            const double vl2 = v.length_squared();
            if (vl2 > 0.01) off = v * (cache_ext_.length() / std::sqrt(vl2));
            off.x = std::clamp<double>(off.x, rr0 - cache_ext_.x, cache_ext_.x - rr0);
            off.y = std::clamp<double>(off.y, rr0 - cache_ext_.y, cache_ext_.y - rr0);
            off.z = std::clamp<double>(off.z, rr0 - cache_ext_.z, cache_ext_.z - rr0);
            cache_c_ = b.c + off;
            cache_room_ = room_;
            Obb cb;
            cb.c = cache_c_;
            cb.u[0] = Vector3(1, 0, 0);
            cb.u[1] = Vector3(0, 1, 0);
            cb.u[2] = Vector3(0, 0, 1);
            cb.h[0] = cache_ext_.x;
            cb.h[1] = cache_ext_.y;
            cb.h[2] = cache_ext_.z;
            std::vector<int> rooms;
            collect_obb(cb, room_, true, false, cache, rooms);
            cache_ext_ -= Vector3(0.005, 0.005, 0.005);
        }
        std::vector<int> rooms;
        if (cache.empty()) {
            collect_obb(b, room_, false, true, list, rooms);                // tylko obiekty dynamiczne
        } else if (cache.size() < 32) {
            // pomijanie materiałów 8 i 15 w buforze (0x10026ad6…) i kopia + obiekty dynamiczne bryły
            cache.erase(std::remove_if(cache.begin(), cache.end(),
                                       [](const WTri& t) { return t.surface == 8 || t.surface == 15; }),
                        cache.end());
            std::vector<WTri> dyn;
            collect_obb(b, room_, false, true, dyn, rooms);
            list = cache;
            list.insert(list.end(), dyn.begin(), dyn.end());
        } else {
            collect_obb(b, room_, true, true, list, rooms);                 // pełny test bryły
        }
        // AirCraft.type 0x10007e49…: usunięcie wielokątów o materiale 15 (woda) i 8 (bariera)
        const size_t before = list.size();
        list.erase(std::remove_if(list.begin(), list.end(), [](const WTri& t) { return t.surface == 8 || t.surface == 15; }),
                   list.end());
        if (dbg_active(b.c) && before != list.size())
            UtilityFunctions::print(String("kontakt t=%.3f pominięto %d wielokątów 8/15") % Array::make(sim_time_, int(before - list.size())));
    } else {
        gather_tris(b, list);
    }
    if (dbg_active(b.c) && world) {
        const auto* cl = static_cast<std::vector<WTri>*>(cache_list_.get());
        UtilityFunctions::print(String("lista t=%.3f bufor=%d kandydaci=%d") % Array::make(sim_time_, cl ? int(cl->size()) : -1, int(list.size())));
    }
    if (list.empty()) return true;
    const double m = body_mass();   // masa bryły w impulsie (StaticCollision 0x1002b1d1) [kod, Etap 39]
    auto inv_i = [&](const Vector3& x) {
        const Vector3 l = r.xform_inv(x);
        return r.xform(Vector3(l.x * inv_inertia_.x, l.y * inv_inertia_.y, l.z * inv_inertia_.z));
    };
    const double speed0 = (momentum_ / m).length();
    int dmg_n = 0;
    double dmg_c = 0, dmg_c4 = 0;
    std::vector<Vector3> planes;
    int iter = 0;
    while (!list.empty()) {
        // BestFree: trójkąt o największej (spośród najmniejszych) głębokości; start od 0 (+0x20 = 0)
        int bi = -1;
        double bd = 0;
        for (int i = 0; i < (int)list.size(); ++i) {
            if (!tri_best_axis(b, list[i])) continue;
            if (list[i].depth > bd) { bd = list[i].depth; bi = i; }
        }
        if (bi < 0) break;
        const WTri t = list[bi];
        const Vector3 mv = attempt_move(planes, -t.axis * t.depth);
        b.c += mv;
        // AddPlane(−oś), bez duplikatów cos > 0.999
        const Vector3 pn = -t.axis;
        bool dup = false;
        for (const auto& p : planes) if (p.dot(pn) > 0.999) { dup = true; break; }
        if (!dup) planes.insert(planes.begin(), pn);
        // AirCraft.type 0x10008051 (w pętli kontaktów, po AddPlane i CalcAuxiliary): licznik sond +0x5e4 := 250 —
        // sondy liczone w kolejnych krokach (≥ 50: −50 i sondy), czyli przez ~5 kroków po kontakcie [kod, Etap 100].
        // (+0x414 := −10 w 0x1000805b kasuje zerowanie po DetectCollisions w AfVehicle 0x1001bf2d.)
        probe_counter_ = 250;
        contacts_.push_back(t.contact);
        contacts_.push_back(t.contact + mv);
        contacts_.push_back(Vector3(-1000.0 - iter, t.depth, mv.length()));
        // obrażenia: c = v·oś (składowa prędkości w głąb bryły)
        const Vector3 v = momentum_ / m;
        const double c = v.dot(t.axis);
        last_impact_ = std::max(last_impact_, c);
        // Etap 214: licznik tylko przy właścicielu-graczu (+0x84 ≠ 0, 0x1000804b) [kod]
        if (player_owned_ && c > 0.9 && c * speed0 > 2.0) {
            ++dmg_n;
            dmg_c += c;
            dmg_c4 += c * c * c * c;
        }
        // CcRigidBody::StaticCollision(r, −oś, 0.008)
        const Vector3 rr = t.contact - b.c;
        const Vector3 wv = inv_i(ang_momentum_);
        const double vrel = (v + wv.cross(rr)).dot(pn);
        double jimp = 0;
        if (vrel < 0) {
            const double kden = 1.0 / m + pn.dot(inv_i(rr.cross(pn)).cross(rr));
            const double j = -(1.0 + 0.008) * vrel / kden;
            jimp = j;
            momentum_ += pn * j;
            ang_momentum_ += rr.cross(pn * j);
        }
        if (dbg_active(b.c)) {
            const String srcs = t.src >= 0 ? String("pokój ") + String(g_rooms.size() > (size_t)t.src ? g_rooms[t.src].name.c_str() : "?")
                                           : String("ciało ") + String::num_int64(-2 - t.src);
            UtilityFunctions::print(String("kontakt t=%.3f ") % Array::make(sim_time_), "poz=", b.c - mv, " przód=", r.get_column(2),
                                    " góra=", r.get_column(1), " pokój_samolotu=", room_, " źródło=", srcs, " trójkąt=", t.idx,
                                    " powierzchnia=", t.surface, " normalna=", t.n.normalized(), " głębokość=", t.depth,
                                    " oś=", t.axis, " korekta=", mv, " impuls=", jimp, " v_rel=", vrel,
                                    " r_bryły=", r.xform_inv(rr), " ω_bryły=", r.xform_inv(inv_i(ang_momentum_)));
        }
        // usunięcie trójkąta i GetCollision(OBB, true): zostają tylko wciąż nachodzące
        list.erase(list.begin() + bi);
        std::vector<WTri> keep;
        for (const auto& q : list)
            if (tri_overlaps(b, q)) keep.push_back(q);
        list.swap(keep);
        if (++iter > 256) break;   // zabezpieczenie prototypu (pętla w oryginale bez limitu)
    }
    // Etap 211: współczynnik ciągu +0x568 (0x100081dc…0x100081fe) [kod]: te same kontakty (c > 0.9, c·|v| > 2),
    // poza IsServer; po pętli +0x568 −= (Σc⁴ / n)·0.5. Odbudowa i obcięcie do [0, 1] w kroku fizyki.
    if (dmg_n > 0) thrust_k_ -= dmg_c4 / dmg_n * 0.5;
    if (dmg_n > 0) {
        const double cm = dmg_c / dmg_n;
        if (cm > 0.98) {
            const double x = std::min(speed0 * cm * 0.5, 1.0);
            crash_damage_ += (x - 0.98) * 50.0;   // bez warunku znaku — jak niżej (Etap 277) [kod]
        }
    }
    pos = b.c;
    return true;
}

// Zderzenie bryły z geometrią (AirCraft.type 0x10007920…0x10008503, Cc.dll) [kod; wykrywanie — Godot]:
// OBB o półwymiarach (0.25·skala, 0.06, 0.25·skala) (+0x328, konstruktor 0x10001edb). Dopóki OBB nachodzi na
// wielokąty świata: przesunięcie o głębokość wzdłuż normalnej (CcConstraint::AttemptMove), potem impuls
// CcRigidBody::StaticCollision(punkt, normalna, e = 0.008) — klasyczne zderzenie Baraffa:
//   v_rel = (v + ω×r)·n; gdy v_rel < 0: j = −(1+e)·v_rel / (1/m + n·((I⁻¹(r×n))×r)), impuls j·n w punkcie r.
// Brak tarcia i globalnego hamowania; kontakt poza środkiem obraca samolot. Obrażenia jak w oryginale.
void OaAircraft::collide_obb(const Basis& r, Vector3& pos) {
    Ref<World3D> w = get_world_3d();
    if (w.is_null()) return;
    PhysicsDirectSpaceState3D* space = w->get_direct_space_state();
    if (!space) return;
    if (obb_shape_.is_null()) {
        obb_shape_.instantiate();
    }
    obb_shape_->set_size(Vector3(0.5 * type_scale_, 0.12, 0.5 * type_scale_));
    Ref<PhysicsShapeQueryParameters3D> q;
    q.instantiate();
    q->set_shape(obb_shape_);
    q->set_collision_mask(collision_mask_);
    q->set_margin(0.0);
    const double m = body_mass();   // masa bryły w impulsie (StaticCollision 0x1002b1d1) [kod, Etap 39]
    auto inv_i = [&](const Vector3& x) {
        const Vector3 l = r.xform_inv(x);
        return r.xform(Vector3(l.x * inv_inertia_.x, l.y * inv_inertia_.y, l.z * inv_inertia_.z));
    };
    // obrażenia (0x10007b20…0x1000806d, 0x100083e5…0x10008481) [kod]: |v| liczone raz przed pętlą (+0x2f4 = prędkość),
    // w pętli dla każdego kontaktu c = v·n_wielokąta (składowa prędkości w głąb, NIE cosinus); kontakt liczy się,
    // gdy c > 0.9 i c·|v| > 2. Po pętli, raz na krok: średnie c > 0.98 → x = min(|v|·c̄·0.5, 1), obrażenia (x − 0.98)·50.
    const double speed0 = (momentum_ / m).length();
    int dmg_n = 0;
    double dmg_c = 0, dmg_c4 = 0;
    for (int iter = 0; iter < 4; ++iter) {
        q->set_transform(Transform3D(r, pos));
        const TypedArray<Vector3> pts = space->collide_shape(q, 8);
        if (pts.size() < 2) break;
        // najgłębszy punkt: para (punkt bryły A, punkt świata B); wyjście = B − A
        Vector3 best;
        double depth = 0;
        Vector3 contact;
        for (int64_t k = 0; k + 1 < pts.size(); k += 2) {
            const Vector3 a = pts[k], b = pts[k + 1];
            contacts_.push_back(a);
            contacts_.push_back(b);
            const Vector3 d = b - a;
            if (d.length() > depth) {
                depth = d.length();
                best = d;
                contact = b;
            }
        }
        contacts_.push_back(Vector3(-1000.0 - iter, depth, 0));
        if (depth < 1e-6) break;
        const Vector3 n = best / depth;
        pos += n * (depth + 1e-4);
        // impuls zderzenia (StaticCollision, e = 0.008)
        const Vector3 rr = contact - pos;
        const Vector3 v = momentum_ / m;
        const Vector3 wv = inv_i(ang_momentum_);
        const double vrel = (v + wv.cross(rr)).dot(n);
        contacts_.set(contacts_.size() - 1, Vector3(-1000.0 - iter, depth, vrel));
        if (vrel < 0) {
            const double c = -v.dot(n);
            last_impact_ = std::max(last_impact_, c);
            if (player_owned_ && c > 0.9 && c * speed0 > 2.0) {   // Etap 214: +0x84 [kod]
                ++dmg_n;
                dmg_c += c;
                dmg_c4 += c * c * c * c;
            }
            const double kden = 1.0 / m + n.dot(inv_i(rr.cross(n)).cross(rr));
            const double j = -(1.0 + 0.008) * vrel / kden;
            momentum_ += n * j;
            ang_momentum_ += rr.cross(n * j);
        }
    }
    // Etap 211: współczynnik ciągu +0x568 (0x100081dc…0x100081fe) [kod]: te same kontakty (c > 0.9, c·|v| > 2),
    // poza IsServer; po pętli +0x568 −= (Σc⁴ / n)·0.5. Odbudowa i obcięcie do [0, 1] w kroku fizyki.
    if (dmg_n > 0) thrust_k_ -= dmg_c4 / dmg_n * 0.5;
    if (dmg_n > 0) {
        const double cm = dmg_c / dmg_n;
        if (cm > 0.98) {
            const double x = std::min(speed0 * cm * 0.5, 1.0);
            // Etap 277 [kod]: AirCraft.type 0x10008441… wysyła 0x7d z (x − 0.98)·50 bez sprawdzenia znaku (0x1000d6d0 = 0.98,
            // 0x1000d6cc = 50), a AfVehicle::ProcessEvent case 0x7d robi zdrowie −= wartość (bez górnego limitu) —
            // ujemna wartość nie występuje: do sumy trafiają tylko kontakty z c > 0.9 i c·|v| > 2, więc |v|·c̄·0.5 > 1
            // i x = 1 — zawsze 1 pkt obrażeń na krok [rachunek]
            crash_damage_ += (x - 0.98) * 50.0;
        }
    }
}

// MSVCRT rand(): x = x·214013 + 2531011, wynik (x >> 16) & 0x7fff, ziarno 1 [kod biblioteki]
static uint32_t g_msvcrt_seed = 1;
static int msvcrt_rand() {
    g_msvcrt_seed = g_msvcrt_seed * 214013u + 2531011u;
    return (int)((g_msvcrt_seed >> 16) & 0x7fff);
}
// Etap 220: Dogfighter.exe przy starcie woła srand(timeGetTime()) (0x41609e), a AirCraft.type, AfEngine.dll i exe biorą
// rand() z tego samego MSVCRT.dll (importy rand / srand) [kod] — ciąg odbudowy ciągu +0x568 zależy więc od chwili startu.
// Port: ziarno z --seed (test) albo z zegara (mission_game.gd); ziarno 1 = dotychczasowe zachowanie.
void OaAircraft::msvcrt_srand(int64_t seed) { g_msvcrt_seed = (uint32_t)seed; }
int64_t OaAircraft::msvcrt_rand_next() { return msvcrt_rand(); }

// Etap 58: CcODE::EulerODE (Cc 0x1002a420) = stan += dt · CcRigidBody::Derive(stan) (wpis 0 vtable 0x1004a0c8,
// Cc 0x1002a8a0…0x1002ab15), potem PostODE (wpis 1, 0x1002a890 → normalizacja kwaternionu 0x1002c2c0) [kod]:
//   ẋ = P/m (stary pęd, stan +0x5c — pojazd +0x294), q̇ = ½·ω⊗q z ω = I⁻¹·L (stary moment pędu),
//   Ṗ = siła (+0xd4), L̇ = moment siły (+0xe0) − c·L, c = +0x3c bryły = pojazd +0x274 = typ+0x74 (6.0 —
//   AirCraft.type 0x10002045, GroundUnit.type 0x1000192d, WaterUnit.type 0x10001367).
// Do Etapu 57 prototyp liczył półniejawnie (nowy pęd w ẋ), obrót o dokładny kąt i bez członu −c·L.
static const double ANGULAR_DRAG = 6.0;
static Basis euler_quat_step(const Basis& r, const Vector3& w, double dt) {
    const Quaternion q = r.get_rotation_quaternion();
    const Quaternion wq(w.x, w.y, w.z, 0.0);
    const Quaternion dq = (wq * q) * (0.5 * dt);
    Quaternion n(q.x + dq.x, q.y + dq.y, q.z + dq.z, q.w + dq.w);
    return Basis(n.normalized());
}

void OaAircraft::tick(double dt) {
    // Etap 105 — uśpienie AfVehicle (AfEngine 0x1001ba9a…0x1001bab4) [kod]: licznik spoczynku +0x458/+0x45c ≥ 2000 ms
    // → krok pojazdu bez fizyki (skok do 0x1001c3bc: bez całkowania, wykrywania zderzeń, odcinków i sił). Budzi go
    // tylko niezerowa kontrolka (0x1001e514…0x1001e52b: +0x440 / +0x444 / +0x450 / +0x44c / +0x448 ≠ 0 → licznik 0)
    // albo komunikat 0x1001e552. Do Etapu 104 port czytał ten licznik jako „zestrzelony od 2000 ms” i go nie miał.
    if (rest_ms_ >= 2000) {
        sim_time_ += dt;
        return;
    }
    // 1. całkowanie (EulerODE) sił z poprzedniego kroku
    Transform3D xf = get_global_transform();
    Basis r = xf.basis.orthonormalized();
    const Vector3 v0 = momentum_ / body_mass();
    const Vector3 w = omega(r);
    momentum_ += force_ * dt;
    ang_momentum_ += (torque_ - ang_momentum_ * ANGULAR_DRAG) * dt;
    Vector3 v = momentum_ / body_mass();
    Vector3 pos = xf.origin;

    pos += v0 * dt;
    r = euler_quat_step(r, w, dt);
    last_impact_ = 0;
    contacts_.clear();
    const Vector3 old_pos = xf.origin;
    // Etap 219 — kolejność kroku AfVehicle::ProcessEvent jak w AfEngine [kod]: EulerODE (0x1001baf5) →
    // ResetForceAndTorque / CalcAuxiliary (0x1001bafd / 0x1001bb05) → Physics typu (vtable +0xb4 = AirCraft 0x10003f40:
    // siły, sondy podłoża, flaga +0x464, tłumienie; 0x1001bb49) → odcinek A → DetectCollisions (0x1001befe) →
    // SetPosAndTracePortals (0x1001c115) → … → AfAI::Refresh (0x1001c453). Wcześniej port liczył siły i sondy PO
    // zderzeniach i po zmianie pokoju — po kroku ze stykiem AI widziało już flagę ziemi, której oryginał jeszcze nie miał
    // (pomiar Etapu 219: +0x5e4 = 250 i +0x464 = 0 w tej samej próbce).
    double v2_rest = momentum_.length_squared() / (body_mass() * body_mass());
    set_global_transform(Transform3D(r, pos));
    // 2. wyzeruj siły, 3. policz siły na następny krok (Physics)
    Vector3 force, torque;
    const Vector3 right = r.get_column(0), up = r.get_column(1), fwd = r.get_column(2);
    const Vector3 vb(right.dot(v), up.dot(v), fwd.dot(v));  // prędkość w układzie samolotu
    const double vf = vb.z;
    const double m = mass_;
    const double speed = speed_pct_ * 0.01, control = control_pct_ * 0.01;
    // Czynnik sterów (AirCraft.type 0x100043d4…0x10004409) [kod, Etap 36]: f = (1 + 0.5·max(v_przód, 0))·sterowność,
    // sterowność = pole typu +0xdc = control_pct·0.01 (konstruktor typu 0x10001825). Do Etapu 35 przyjmowano
    // f = clamp(v/2, 0, 3) [dawne założenie] — przy prędkości 0 stery nie działały, a przy 3 j./s były ~2× za słabe.
    const double f = (1.0 + 0.5 * std::max(vf, 0.0)) * control;

    // ciężar; przy małej prędkości przyłożony przed środkiem masy → nos opada [kod]
    Vector3 g(0, -kGravity * m * (shot_down_ ? 8.0 : 1.0), 0);
    force += g;
    // Etap 277 — zestrzelony bez steru wysokości (AirCraft.type 0x100041c5…0x1000434e, przed gałęzią ziemi) [kod]:
    // ciężar ×8 (0x1000d660), a przy +0x448 = 0 para sił wzdłuż osi „góra” bryły: −0.01·m w R·(2, 0, 0) i +0.01·m
    // w R·(−4, 0, 0) (ApplyForce 0x1000d284) — siła wypadkowa 0, moment −0.06·m wokół osi „przód” gry; po odbiciu osi x
    // portu (pseudowektor: det = −1) +0.06·m·fwd. Do Etapu 276 port liczył to tylko w powietrzu, bez warunku steru
    // i z dodatkowym 0.02·m·up (bez źródła w kodzie).
    if (shot_down_ && elevator_ == 0.0) torque += fwd * (0.06 * m);
    // k is kept for the lift below (AirCraft.type 0x10004410…0x10004431: 0.01·(2 − max(v, 0)), 0 below that)
    const double k_low = (vf < 2.0 && !heli_) ? 0.01 * (2.0 - std::max(vf, 0.0)) : 0.0;
    if (k_low > 0.0) torque += (fwd * k_low + up * (0.1 * k_low)).cross(g);
    // silnik
    throttle_ = std::clamp(throttle_ + throttle_in_, 0.0, 1.0);
    // paliwo (AirCraft.type 0x10003bf5…0x10003d1d, ta sama funkcja kroku co rozruch) [kod, Etap 46]:
    // tylko bez AI; puste paliwo → przepustnica nie mniej niż 0.3 (+ rand·stała ≈ 0); paliwo −= przepustnica·0.002;
    // przy zdrowiu < 30 % dodatkowo −(1 − 3.333·zdrowie/max)·0.002; nie mniej niż 0
    // wskazówka HUD (0x10003ba2…0x10003bbc): +0x540 = 0.95·+0x540 + 0.05·przepustnica, w każdym kroku [kod]
    hud_throttle_ = hud_throttle_ * 0.95 + throttle_ * 0.05;
    if (fuel_use_ && !shot_down_) {
        // kolor zegara paliwa (0x10003c09…0x10003c8d): pusty bak → 0xffff0000 + v·0x101, v = (int)(159 + 95·sin(0.08·n)),
        // n++ w każdym kroku; inaczej biały 0xffffffff [kod]
        if (fuel_ == 0.0) {
            const int v = (int)(159.0 + 95.0 * std::sin(0.08 * fuel_blink_++));
            fuel_color_ = (int)(0xffff0000u + (unsigned)v * 0x101u);
        } else {
            fuel_color_ = -1;
        }
        // pusty bak (0x10003c09…0x10003c45): przepustnica > 0.3 → 0.3 + rand()·2.94e-39 (stała 0x1000d5ec to liczba
        // zdenormalizowana, więc w praktyce 0.3) — silnik „krztusi się” na 30 % mocy
        if (fuel_ == 0.0 && throttle_ > 0.3) throttle_ = 0.3;
        fuel_ -= throttle_ * 0.002;
        if (health_ratio_ < 0.3) fuel_ -= (1.0 - 3.33333 * health_ratio_) * 0.002;
        if (fuel_ < 0.0) fuel_ = 0.0;
    }
    // rozruch (AirCraft.type 0x100035b4…0x10003781) [kod]: po ruszeniu obrotów silnik przez 4 s „zapala”,
    // obroty gonią przepustnicę 50× wolniej; stan sprawdzany co 4 kroki; obroty < 0.001 = silnik zgaszony
    if (engine_starting_) engine_start_t_ += dt;
    else engine_start_t_ = 0;
    if (++engine_check_ >= 4) {
        engine_check_ = 0;
        if (rpm_ < 0.001 && (engine_running_ || engine_starting_)) {
            rpm_ = 0;
            engine_running_ = engine_starting_ = false;
        }
        if (rpm_ > 0.001 && !engine_starting_ && !engine_running_) {
            engine_starting_ = true;
            engine_start_t_ = 0;
        }
        if (engine_starting_ && !engine_running_ && engine_start_t_ > 4.0) {
            engine_running_ = true;
            engine_starting_ = false;
        }
    }
    // współczynnik ciągu +0x568 (AirCraft.type 0x10003d36…0x10003da5) [kod]: poniżej 1 rośnie o rand()·dt·(1/32767),
    // potem obcięty do [0, 1]; konstruktor 0x100021fe: 1.0. rand() — LCG MSVCRT, wspólny stan [uproszczenie:
    // kolejność wywołań rand inna niż w oryginale]
    if (thrust_k_ < 1.0) thrust_k_ += msvcrt_rand() * dt * 3.0518509447574615e-05;
    thrust_k_ = thrust_k_ > 1.0 ? 1.0 : (thrust_k_ < 0.0 ? 0.0 : thrust_k_);
    rpm_ += engine_starting_ ? (throttle_ - rpm_) * 0.0004 : (throttle_ - rpm_) * (rpm_ + 0.3) * 0.02;
    if (heli_) {
        // Etap 289 (E8) [rozszerzenie, projekt własny — gra nie ma śmigłowców]: wirnik ciągnie wzdłuż osi „góra”
        // bryły; rpm (te same obroty i rozruch co silnik samolotu) 0.5 przy prędkości typu 100 % = zawis w poziomie.
        // Ster wysokości pochyla tarczę (nos w dół — lot w przód), lotki obracają wokół pionu z lekkim przechyłem,
        // moment prostujący jak wahadło (pochylenie w równowadze ≈ 37° przy pełnym wychyleniu).
        if (drone_ && !shot_down_) {
            // Etap 303 [rozszerzenie]: sterowanie „jak dron” — siła wirnika liczona tak, żeby utrzymać zadaną prędkość
            // pionową (0 = zawis), z kompensacją pochylenia; moc ograniczona obrotami silnika (rozruch jak dotąd)
            const Vector3 v = momentum_ / m;
            const double eng = std::min(1.0, rpm_ / 0.5) * thrust_k_;
            const double vz_t = drone_climb_ * kDroneVz * speed;
            double fy = m * (kGravity + (vz_t - v.y) * kDroneVGain);
            fy = std::max(0.0, std::min(fy, 3.0 * kGravity * m * speed));
            const double upy = std::max(double(up.y), 0.4);
            force += up * (fy / upy * eng);
            // zadany kierunek osi „góra”: przód / prawo w poziomie (prawo = fwd × up, bo +X bryły = lewe skrzydło)
            Vector3 fh(fwd.x, 0, fwd.z), rh;
            if (fh.length_squared() < 1e-6) fh = Vector3(-up.x, 0, -up.z);
            fh = fh.normalized();
            rh = fh.cross(Vector3(0, 1, 0)) * -1.0;   // poziomo w prawo
            // prędkość pozioma zadana drążkami (puszczone — 0: hamowanie); błąd pochyla tarczę i daje siłę wirnika
            const Vector3 vt = (fh * drone_fwd_ + rh * drone_side_) * (kDroneVh * speed);
            const Vector3 err = vt - Vector3(v.x, 0, v.z);
            force += err * (m * kDroneHGain * eng);
            Vector3 tilt = vt * 0.15 + err * kDroneTiltGain;   // przy stałej prędkości tarcza zostaje pochylona (≈ 20°)
            if (tilt.length() > kDroneTilt) tilt = tilt.normalized() * kDroneTilt;
            const Vector3 want = (Vector3(0, 1, 0) + tilt).normalized();
            const Vector3 w = omega(r);
            const Vector3 w_perp = w - up * up.dot(w);
            torque += up.cross(want) * (m * kDroneAtt * control);
            torque -= w_perp * (m * kDroneAttD);
            // obrót wokół pionu: zadana prędkość kątowa (dodatnie = w prawo patrząc z góry; +X bryły = lewe skrzydło)
            const double yr = up.dot(w);
            torque += up * ((drone_yaw_ * kDroneYawRate - yr) * m * kDroneYawGain * control);
        } else {
        if (!shot_down_) force += up * (2.0 * kGravity * m * thrust_k_ * rpm_ * speed);
        torque += right * (-elevator_ * m * control * kHeliPitch);
        torque += up * (-aileron_ * m * control * kHeliYaw);
        torque += fwd * (aileron_ * m * control * kHeliBank);
        torque += up.cross(Vector3(0, 1, 0)) * (m * kHeliLevel);
        }
        if (on_ground_) {
            // na ziemi bez zawisu: koła hamują obrót wokół pionu
            torque += up * (-up.dot(omega(r)) * m * 0.02);
        }
    } else {
        // nośna
        const double lift = std::min(0.7 * std::max(vf, 0.0) * m, 0.2 * m);
        // The lift acts at R·(0, 0, k), the same point ahead of the centre of mass as the weight below 2 units/s
        // (AirCraft.type 0x100044cd…0x100045bc: the arm is built before that stack slot becomes the lift, then
        // ApplyForce(up·lift, R·arm)). Its nose-up moment takes back 0.2/0.5456 of the weight's nose-down one.
        if (lift > 0.05 * m) {
            force += up * lift;
            torque += (fwd * k_low).cross(up * lift);
        }
        // ciąg
        // ciąg 0x100045d1…: +0x568 · rpm · typ+0x78 · masa · 2 [kod]
        force += fwd * (shot_down_ ? 0.5 * speed * m : 2.0 * thrust_k_ * rpm_ * speed * m);
        // ster wysokości: dodatnie = nos w górę
        // Etap 214: pole portu `elevator` = −(+0x448 oryginału) (dodatnie = nos w górę); stery z zapisu pamięci i z sieci
        // trzeba odwracać (tests/_replay.gd, net_game.gd stan 0x1000000) [pomiar: odcinki uników z zapisu 100 Hz]
        torque += right * (-elevator_ * m * f * (shot_down_ ? 0.0008 : kElevator));

        // flaga ziemi z poprzedniego liczenia sond: w oryginale gałęzie 0x100049b1 / 0x10004d3b stoją PRZED sondami
        if (!on_ground_) {
            // lotki: dodatnie = przechył w prawo
            torque += fwd * (aileron_ * m * f * kAileron);
            // Krok 9 oryginału (AirCraft.type 0x100049b1…0x10004d31) [kod, Etap 29]. Układ bryły w fizyce oryginału:
            // ciąg wzdłuż +Z, więc +Z = przód, +X = prawe skrzydło; u nas +X = lewe, stąd zmiany znaków.
            // bank = składowa pionowa osi X bryły (u nas: lewe skrzydło w górę > 0 = przechył w prawo);
            // w oryginale m[1] macierzy orientacji, wygładzana też do +0x558 (5% na krok, poza fizyką).
            const double bank = right.y;
            slip_ += (-bank - slip_) * 0.05;
            // (1) prostowanie przechyłu: moment jak lotki, z wartością bank·0.024
            torque += fwd * (-bank * m * f * 0.024);
            // (2) w przechyle nos w górę: |bank|·m·f·0.014
            torque += right * (-std::abs(bank) * m * f * 0.014);
            // (3) siła bank·m·f·0.03 wzdłuż osi skrzydeł na ogonie (0, 0, −0.75) — samolot skręca w stronę przechyłu
            {
                const Vector3 fs = right * (bank * m * f * 0.03);
                force += fs;
                torque += (fwd * (-0.75 * type_scale_)).cross(fs);
            }
        } else {
            // na ziemi: siła −0.02·m·lotki wzdłuż prawego skrzydła (u nas: +0.02 wzdłuż lewego) przyłożona na ogonie,
            // w punkcie (0, 0, −0.75) bryły (AirCraft.type 0x10004d60…0x10004e0d) [kod]: lotki w prawo → ogon w lewo
            const Vector3 side = right * (kGroundSide * m * aileron_);
            force += side;
            torque += (fwd * (-0.75 * type_scale_)).cross(side);
        }
    }
    probe_ground(force, torque, r);
    // 12. za wysoko / w wodzie (AirCraft.type 0x10005ee5…0x100061b6) [kod, Etap 95]:
    // IsTooHigh (+0x466): +0x5ec += dt, inaczej przy +0x5ec > 0: −= 2·dt; IsInWater (+0x465): +0x5f0 += dt, inaczej 0.
    // +0x5ec > 0: ApplyForce((0, −5ec·m, 0), 0.1·(góra + przód)) i pęd x, z := 0 (+0x294, +0x29c), kamera +0x430 = 0;
    // inaczej +0x5ec = 0. +0x5f0 > 0: ApplyForce((0, +5f0·m, 0), 0.1·(góra + przód)) — wypór w górę świata
    // (Etap 95: zwrot odczytany z kodu). Siły w układzie świata; ramię = suma wierszy 1 i 2 macierzy orientacji.
    {
        if (too_high_) high_t_ += dt;
        else if (high_t_ > 0.0) high_t_ -= 2.0 * dt;
        if (in_water_) water_t_ += dt;
        else water_t_ = 0.0;
        const Vector3 arm = (up + fwd) * 0.1;
        if (high_t_ > 0.0) {
            const Vector3 f(0.0, -high_t_ * m, 0.0);
            force += f;
            torque += arm.cross(f);
            momentum_.x = 0.0;
            momentum_.z = 0.0;
        } else {
            high_t_ = 0.0;
        }
        if (water_t_ > 0.0) {
            const Vector3 f(0.0, water_t_ * m, 0.0);
            force += f;
            torque += arm.cross(f);
        }
    }
    if (dbg_active(pos))   // Etap 214: moment w układzie bryły (prawo = +X portu, góra, przód) i składniki
        UtilityFunctions::print(String("moment t=%.3f bryła=(%.4f, %.4f, %.4f) vf=%.3f f=%.3f bank=%.3f ziemia=%d ster=%.3f lotki=%.3f") %
                                Array::make(sim_time_, right.dot(torque), up.dot(torque), fwd.dot(torque), vf, f, right.y, int(on_ground_),
                                            elevator_, aileron_));
    force_ = force;
    torque_ = torque;

    // tłumienie w układzie samolotu [kod]
    // prędkość do licznika spoczynku: +0x2f4 z CalcAuxiliary po całkowaniu i zderzeniach, sprzed tłumienia
    // (v2_rest: liczone przed Physics — CalcAuxiliary 0x1001bb05 po EulerODE; po zderzeniu przeliczane niżej)
    Vector3 pb(right.dot(momentum_), up.dot(momentum_), fwd.dot(momentum_));
    const double gnd = contact_;
    if (dbg_active(pos))
        UtilityFunctions::print(String("fizyka t=%.3f vf=%.3f obroty=%.3f g=%.3f ziemia=%d ciąg=%.3f siła_z=%.3f nos.y=%.3f") %
                                Array::make(sim_time_, vf, rpm_, gnd, int(on_ground_), 2.0 * rpm_ * speed, fwd.dot(force) / m, fwd.y));
    if (heli_) {
        // Etap 289 [rozszerzenie]: śmigłowiec — tłumienie w układzie świata (poziomo słabe, pionowo silne), na ziemi jak
        // samolot (−0.2·kontakt) przez tarcie kół
        momentum_.x *= kHeliDampH - 0.2 * gnd;
        momentum_.z *= kHeliDampH - 0.2 * gnd;
        momentum_.y *= kHeliDampV;
    } else {
        pb.z *= kDampLong - 0.007 * gnd;
        const double lat = kDampLatBase + 0.01 * control - 0.2 * gnd;
        pb.x *= lat;
        pb.y *= lat;
        momentum_ = right * pb.x + up * pb.y + fwd * pb.z;
    }
    ang_momentum_ *= kDampAngular;

    // AfVehicle::ProcessEvent (AfEngine 0x1001bc29…0x1001bc79): w każdym kroku licznik +0x414 (bez znaku)
    // rośnie o max(1, ftol(|v|²)) (v = GetSpeed, +0x2f4), a gdy był 0 — ustawia się na 1. Samolot wykrywa zderzenia
    // (NfActor::DetectCollisions 0x10026640) i liczy odcinek „przez ścianę” (0x1001bfd3) tylko gdy licznik > 20
    // (0x1001bf0f), potem licznik := 0 (0x1001bf2d); pojazdy naziemne i pływające — w każdym kroku (+0xec/+0xf0) [kod].
    // Przy 3.2 j./s wykrywanie co 3 kroki (36 ms), przy 1 j./s co 21 kroków.
    if (detect_counter_ != 0) {
        const long k = long(v0.length_squared());   // _ftol (0x1007ba46): obcięcie
        detect_counter_ += uint32_t(k > 1 ? k : 1);
    } else {
        detect_counter_ = 1;
    }
    // Etap 102 — odcinek ruchu przed wykrywaniem (AfVehicle::ProcessEvent 0x1001bc7f…0x1001bed2) [kod]: w każdym
    // kroku (gdy NfActor +4→+4 i nie +0xf0) PhLine od początku kroku (+0x20 stosu, 0x1001baba) do +0x278 po
    // całkowaniu, w pokoju sprzed SetPosAndTracePortals, bez portali (+0x34 = 0), z obiektami dynamicznymi
    // (+0x35 = 1), dwustronnie (+0x37 = 1), własny BSP wyłączony (vtable +0x3c / +0x38). Trafienie zwykłego wielokąta
    // (nie obiekt-portal, materiał ≠ 15 i ≠ 8): +0x414 := 0xfffffff6 (0x1001be27 — bez znaku > 20, więc
    // DetectCollisions w tym samym kroku) i +0x278 := start + (+0x278 − start)·t·0.5 (stała 0x1007d1f8 = 0.5).
    // Etap 224 (R70) [kod]: w wodzie (+0x465) i y środka > linia wody +0x468 → poza wodą (0x1001bcac…0x1001bcc9);
    // trafienie wody (materiał 15) w odcinku A → +0x465 = trafienie od przodu (bajt „od tyłu” PhLine = 0) i +0x468 =
    // y środka (+0x27c), bariery (8) → +0x466 = od przodu (0x1001bdb3…0x1001be22) — w każdym kroku, bez cofnięcia.
    // Odcinek B (0x1001c03e…0x1001c0a2) robi to samo w kroku z wykrywaniem — mission_game.gd.
    if (in_water_ && pos.y > water_y_) in_water_ = false;
    seg_pull_ = false;
    if (collisions_ && !g_rooms.empty() && room_ >= 0 && old_pos.distance_squared_to(pos) > 1e-12) {
        struct SkipSelf {
            explicit SkipSelf(uint64_t id) { g_skip_body = id; }
            ~SkipSelf() { g_skip_body = 0; }
        } skip_self(get_instance_id());
        const LineHit h = trace_line(old_pos, pos, room_, false, true, true, true);
        if (h.hit && h.portal < 0 && h.surface == 15) {
            in_water_ = !h.back;
            water_y_ = pos.y;
        } else if (h.hit && h.portal < 0 && h.surface == 8) {
            too_high_ = !h.back;
        }
        if (h.hit && h.portal < 0 && h.surface != 15 && h.surface != 8) {
            if (dbg_active(pos))
                UtilityFunctions::print(String("odcinek A t=%.3f trafienie t=%.4f trójkąt=%d powierzchnia=%d → cofnięcie") %
                                        Array::make(sim_time_, h.t, h.idx, h.surface));
            pos = old_pos + (pos - old_pos) * (h.t * 0.5);
            detect_counter_ = 0xfffffff6u;
            seg_pull_ = true;
        }
    }
    static const bool no_gate = std::getenv("OA_NO_GATE") != nullptr;   // diagnostyka Etapu 107: wykrywanie co krok
    detect_tick_ = detect_counter_ > 20u || no_gate;
    if (detect_tick_) {
        if (collisions_ && !collide_obb_cc(r, pos)) collide_obb(r, pos);
        // odpowiedź na zderzenie woła CalcAuxiliary (AirCraft 0x10008051 i dalej) — prędkość +0x2f4 do licznika spoczynku
        if (!contacts_.is_empty()) v2_rest = momentum_.length_squared() / (body_mass() * body_mass());
        detect_counter_ = 0;
        detect_seg_a_ = old_pos;
        detect_seg_b_ = pos;
        detect_seg_room_ = room_;   // przed SetPosAndTracePortals (0x1001c115)
        ++detect_seq_;
    }
    set_global_transform(Transform3D(r, pos));
    sim_time_ += dt;
    // CcPosition::SetPosAndTracePortals(+0x278, 0.0) (AfVehicle::ProcessEvent 0x1001c115): pokój po przecięciu portalu
    if (!g_rooms.empty() && room_ >= 0) {
        const int nr = trace_portals(old_pos, pos, room_);
        if (nr != room_) {
            if (dbg_active(pos)) UtilityFunctions::print(String("pokój t=%.3f ") % Array::make(sim_time_), world_room_name(room_), " → ", world_room_name(nr));
            room_ = nr;
            cache_dirty_ = true;
        }
    }

    // Etap 105 — licznik spoczynku (AfVehicle::ProcessEvent 0x1001c1cf…0x1001c337, po Physics vtable +0xb0) [kod]:
    // przepustnica +0x444 = 0, jej zmiana +0x440 = 0, +0x450 = 0 (fizyka AirCraft.type jej nie czyta — odwołania
    // +0x450 w 0x10009… to pola całkowite obiektu AI [kod, Etap 277]), lotki +0x44c = 0,
    // ster +0x448 = 0 oraz (na ziemi +0x464 i |v|² < 0.03 (0x1007dc68) albo jednostka pływająca +0xf0 i |v|² < 0.08)
    // → licznik += dt [ms]; inaczej := 0. Od 2000 ms (0x7d0): ResetForceAndTorque, pęd i moment pędu := 0 (0x1001c30d…).
    if (throttle_ == 0.0 && throttle_in_ == 0.0 && aileron_ == 0.0 && elevator_ == 0.0 && on_ground_ && v2_rest < 0.03) {
        rest_ms_ += int64_t(std::llround(dt * 1000.0));
    } else {
        rest_ms_ = 0;
    }
    if (rest_ms_ >= 2000) {
        momentum_ = ang_momentum_ = force_ = torque_ = Vector3();
        if (dbg_active(pos)) UtilityFunctions::print(String("spoczynek t=%.3f — uśpienie (+0x458 ≥ 2000 ms)") % Array::make(sim_time_));
    }
}

void OaAircraft::_bind_methods() {
#define OA_PROP(type, name)                                                                       \
    ClassDB::bind_method(D_METHOD("set_" #name, "v"), &OaAircraft::set_##name);                  \
    ClassDB::bind_method(D_METHOD("get_" #name), &OaAircraft::get_##name);                        \
    ADD_PROPERTY(PropertyInfo(Variant::type, #name), "set_" #name, "get_" #name);
    OA_PROP(FLOAT, speed_pct)
    OA_PROP(FLOAT, control_pct)
    OA_PROP(FLOAT, mass)
    OA_PROP(FLOAT, type_scale)
    OA_PROP(FLOAT, tick_rate)
    OA_PROP(BOOL, simulate)
    OA_PROP(FLOAT, throttle_input)
    OA_PROP(FLOAT, throttle)
    OA_PROP(FLOAT, elevator)
    OA_PROP(FLOAT, aileron)
    OA_PROP(BOOL, shot_down)
    OA_PROP(BOOL, in_water)
    OA_PROP(FLOAT, water_y)
    OA_PROP(BOOL, too_high)
    OA_PROP(FLOAT, fuel)
    OA_PROP(FLOAT, fuel_max)
    OA_PROP(BOOL, fuel_use)
    OA_PROP(FLOAT, health_ratio)
    OA_PROP(INT, collision_mask)
    OA_PROP(BOOL, collisions)
    OA_PROP(INT, detect_counter)
    OA_PROP(BOOL, detect_tick)
    OA_PROP(BOOL, player_owned)
    OA_PROP(BOOL, heli)
    OA_PROP(BOOL, drone)
    OA_PROP(FLOAT, drone_climb)
    OA_PROP(FLOAT, drone_yaw)
    OA_PROP(FLOAT, drone_fwd)
    OA_PROP(FLOAT, drone_side)
#undef OA_PROP
    ClassDB::bind_method(D_METHOD("get_detect_seg_a"), &OaAircraft::get_detect_seg_a);
    ClassDB::bind_method(D_METHOD("get_detect_seg_b"), &OaAircraft::get_detect_seg_b);
    ClassDB::bind_method(D_METHOD("get_detect_seg_room"), &OaAircraft::get_detect_seg_room);
    ClassDB::bind_method(D_METHOD("get_detect_seq"), &OaAircraft::get_detect_seq);
    ClassDB::bind_method(D_METHOD("get_velocity"), &OaAircraft::get_velocity);
    ClassDB::bind_method(D_METHOD("set_velocity", "v"), &OaAircraft::set_velocity);
    ClassDB::bind_method(D_METHOD("get_momentum"), &OaAircraft::get_momentum);
    ClassDB::bind_method(D_METHOD("set_momentum", "v"), &OaAircraft::set_momentum);
    ClassDB::bind_method(D_METHOD("get_ang_momentum"), &OaAircraft::get_ang_momentum);
    ClassDB::bind_method(D_METHOD("set_ang_momentum", "v"), &OaAircraft::set_ang_momentum);
    ClassDB::bind_method(D_METHOD("get_speed"), &OaAircraft::get_speed);
    ClassDB::bind_method(D_METHOD("get_forward_speed"), &OaAircraft::get_forward_speed);
    ClassDB::bind_method(D_METHOD("is_on_ground"), &OaAircraft::is_on_ground);
    ClassDB::bind_method(D_METHOD("is_resting"), &OaAircraft::is_resting);
    ClassDB::bind_method(D_METHOD("get_rpm"), &OaAircraft::get_rpm);
    ClassDB::bind_method(D_METHOD("get_thrust_k"), &OaAircraft::get_thrust_k);
    ClassDB::bind_method(D_METHOD("debug_set_engine", "rpm", "thrust_k", "starting", "running"), &OaAircraft::debug_set_engine);
    ClassDB::bind_method(D_METHOD("debug_set_ground", "on_ground", "probe_counter"), &OaAircraft::debug_set_ground);
    ClassDB::bind_method(D_METHOD("is_engine_running"), &OaAircraft::is_engine_running);
    ClassDB::bind_method(D_METHOD("is_engine_starting"), &OaAircraft::is_engine_starting);
    ClassDB::bind_method(D_METHOD("get_slip"), &OaAircraft::get_slip);
    ClassDB::bind_method(D_METHOD("start_engine"), &OaAircraft::start_engine);
    ClassDB::bind_method(D_METHOD("get_last_impact"), &OaAircraft::get_last_impact);
    ClassDB::bind_method(D_METHOD("get_last_contacts"), &OaAircraft::get_last_contacts);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("register_collision_body", "node", "faces", "room", "surfaces"),
                                &OaAircraft::register_collision_body, DEFVAL(-1), DEFVAL(PackedInt32Array()));
    ClassDB::bind_static_method("OaAircraft", D_METHOD("msvcrt_srand", "seed"), &OaAircraft::msvcrt_srand);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("msvcrt_rand"), &OaAircraft::msvcrt_rand_next);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_add_room", "name", "tris", "surface", "portal"), &OaAircraft::world_add_room);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_set_room_portals", "room", "tris", "target"), &OaAircraft::world_set_room_portals);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_room_count"), &OaAircraft::world_room_count);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_body_node", "source"), &OaAircraft::world_body_node);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_light_polys", "room", "center", "radius"), &OaAircraft::world_light_polys);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("light_polys_tris", "tris", "color", "center", "radius"), &OaAircraft::light_polys_tris);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_room_index", "name"), &OaAircraft::world_room_index);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("set_collision_body_enabled", "node", "on"),
                                &OaAircraft::set_collision_body_enabled);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("editor_object_move", "self", "center", "axes", "half", "move",
                                                        "room", "room_ok", "falling"),
                                &OaAircraft::editor_object_move);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("editor_camera_move", "pos", "move", "room", "room_ok"),
                                &OaAircraft::editor_camera_move);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("pickup_step", "pos", "vel", "dt", "room", "radius"),
                                &OaAircraft::pickup_step, DEFVAL(0.3));
    ClassDB::bind_static_method("OaAircraft", D_METHOD("pause_camera_push", "pos", "room", "skip_actor"),
                                &OaAircraft::pause_camera_push);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_room_name", "room"), &OaAircraft::world_room_name);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("trace_world", "from", "to", "room", "two_sided", "follow_portals"),
                                &OaAircraft::trace_world, DEFVAL(false), DEFVAL(true));
    ClassDB::bind_static_method("OaAircraft", D_METHOD("world_trace_portals", "from", "to", "room"), &OaAircraft::world_trace_portals);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("trace_projectile", "from", "to", "room", "shooter"),
                                &OaAircraft::trace_projectile);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("trace_line_flags", "from", "to", "room", "self", "use_static",
                                "use_dynamic", "follow_portals", "two_sided"), &OaAircraft::trace_line_flags);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("vehicle_collide", "self", "pos", "basis", "offset", "half", "room",
                                                       "momentum", "ang_momentum", "inv_inertia", "mass", "skip_barrier",
                                                       "restitution"),
                                &OaAircraft::vehicle_collide);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("water_unit_collide", "self", "pos", "basis", "offset", "half", "room",
                                                       "momentum", "ang_momentum", "inv_inertia", "mass", "in_water"),
                                &OaAircraft::water_unit_collide);
    ClassDB::bind_method(D_METHOD("set_room", "room"), &OaAircraft::set_room);
    ClassDB::bind_method(D_METHOD("get_room"), &OaAircraft::get_room);
    ClassDB::bind_method(D_METHOD("get_sim_time"), &OaAircraft::get_sim_time);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("clear_collision_bodies"), &OaAircraft::clear_collision_bodies);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("register_actor_body", "node", "faces"), &OaAircraft::register_actor_body);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("set_actor_body_enabled", "node", "on"), &OaAircraft::set_actor_body_enabled);
    ClassDB::bind_static_method("OaAircraft", D_METHOD("collision_body_count"), &OaAircraft::collision_body_count);
    ClassDB::bind_method(D_METHOD("take_crash_damage"), &OaAircraft::take_crash_damage);
    ClassDB::bind_method(D_METHOD("reset_motion"), &OaAircraft::reset_motion);
    ClassDB::bind_method(D_METHOD("apply_impulse", "j", "r"), &OaAircraft::apply_impulse);
    ClassDB::bind_method(D_METHOD("get_box_half"), &OaAircraft::get_box_half);
    ClassDB::bind_method(D_METHOD("add_fuel", "v"), &OaAircraft::add_fuel);
    ClassDB::bind_method(D_METHOD("get_hud_throttle"), &OaAircraft::get_hud_throttle);
    ClassDB::bind_method(D_METHOD("get_fuel_color"), &OaAircraft::get_fuel_color);
    ClassDB::bind_method(D_METHOD("step", "delta"), &OaAircraft::step);
}

}  // namespace openairfix
