// OpenAirfix — model lotu samolotu (docs/FLIGHT_MODEL.md) jako węzeł Godota.
//
// Własna implementacja opisu z analizy AirCraft.type: bryła sztywna całkowana jawnym Eulerem
// ze stałym krokiem, siły liczone na następny krok, tłumienie pędu „na wywołanie”.
// Układ węzła: przód = +Z, góra = +Y, lewe skrzydło = +X (jak modele z ccf2gltf).
#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/box_shape3d.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/quaternion.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <memory>
#include <vector>

namespace openairfix {

class OaAircraft : public godot::Node3D {
    GDCLASS(OaAircraft, godot::Node3D)

public:
    // Parametry typu (AirCraft.type): procenty jak w typeCreate.
    void set_speed_pct(double v) { speed_pct_ = v; }
    double get_speed_pct() const { return speed_pct_; }
    void set_control_pct(double v) { control_pct_ = v; }
    double get_control_pct() const { return control_pct_; }
    void set_mass(double v);
    double get_mass() const { return mass_; }
    void set_type_scale(double v) { type_scale_ = v; }
    double get_type_scale() const { return type_scale_; }
    void set_tick_rate(double v) { tick_rate_ = v > 1 ? v : 1; }
    double get_tick_rate() const { return tick_rate_; }
    void set_simulate(bool v) { simulate_ = v; }
    bool get_simulate() const { return simulate_; }

    // Wejścia (pola AfVehicle +0x440..+0x44c).
    void set_throttle_input(double v) { throttle_in_ = v; if (v != 0.0) rest_ms_ = 0; }   // zmiana przepustnicy na krok
    double get_throttle_input() const { return throttle_in_; }
    void set_throttle(double v);
    double get_throttle() const { return throttle_; }
    void set_elevator(double v) { elevator_ = v; if (v != 0.0) rest_ms_ = 0; }
    double get_elevator() const { return elevator_; }
    void set_aileron(double v) { aileron_ = v; if (v != 0.0) rest_ms_ = 0; }
    double get_aileron() const { return aileron_; }
    // Etap 95: flagi AfVehicle +0x465 (w wodzie) i +0x466 (za wysoko) — ustawiane z odcinka ruchu w kroku pojazdu
    // (AfEngine 0x1001bcac…0x1001be22, w porcie mission_game._check_crashes); siły w kroku fizyki
    void set_in_water(bool v) { in_water_ = v; }
    bool get_in_water() const { return in_water_; }
    void set_water_y(double v) { water_y_ = v; }
    double get_water_y() const { return water_y_; }
    // Etap 99: licznik wykrywania zderzeń samolotu (AfVehicle +0x414) i flaga kroku z wykrywaniem
    void set_detect_counter(int v) { detect_counter_ = uint32_t(v); }
    int get_detect_counter() const { return int(detect_counter_); }
    void set_detect_tick(bool v) { detect_tick_ = v; }
    bool get_detect_tick() const { return detect_tick_; }
    // Etap 214: NfActor +0x84 (gracz-właściciel pojazdu; boty i samoloty skryptu mają 0) — bez niego zderzenia ze światem
    // nie liczą obrażeń ani spadku ciągu +0x568 (AirCraft.type 0x10007b4e, 0x1000804b) [kod + pomiar]
    void set_player_owned(bool v) { player_owned_ = v; }
    bool get_player_owned() const { return player_owned_; }
    // Etap 289 (E8) [rozszerzenie]: tryb śmigłowca — siła wirnika wzdłuż osi „góra”, sterowanie tarczą (ster wysokości
    // pochyla, lotki obracają wokół pionu), samopoziomowanie, tłumienie w układzie świata (docs/ROZSZERZONA.md)
    void set_heli(bool v) { heli_ = v; }
    bool get_heli() const { return heli_; }
    // Etap 303 (E10, pkt 20) [rozszerzenie]: śmigłowiec gracza „jak dron” — wznoszenie (prędkość pionowa, zawis po
    // puszczeniu), obrót wokół pionu, lot w przód / w bok (pochylenie tarczy do zadanego kąta, samopoziomowanie
    // i hamowanie po puszczeniu). Wejścia −1…1; tryb tylko z heli = true.
    void set_drone(bool v) { drone_ = v; }
    bool get_drone() const { return drone_; }
    void set_drone_climb(double v) { drone_climb_ = v; }
    double get_drone_climb() const { return drone_climb_; }
    void set_drone_yaw(double v) { drone_yaw_ = v; }
    double get_drone_yaw() const { return drone_yaw_; }
    void set_drone_fwd(double v) { drone_fwd_ = v; }
    double get_drone_fwd() const { return drone_fwd_; }
    void set_drone_side(double v) { drone_side_ = v; }
    double get_drone_side() const { return drone_side_; }
    // odcinek „przez ścianę” (AfEngine 0x1001baba / 0x1001bfd3): początek kroku → pozycja po zderzeniu, tylko w kroku
    // z wykrywaniem; numer kolejny, żeby skrypt sprawdzał każdy odcinek raz
    godot::Vector3 get_detect_seg_a() const { return detect_seg_a_; }
    godot::Vector3 get_detect_seg_b() const { return detect_seg_b_; }
    int get_detect_seg_room() const { return detect_seg_room_; }
    int get_detect_seq() const { return detect_seq_; }
    void set_too_high(bool v) { too_high_ = v; }
    bool get_too_high() const { return too_high_; }
    void set_shot_down(bool v) { shot_down_ = v; }
    bool get_shot_down() const { return shot_down_; }
    // Etap 46: paliwo AfVehicle +0x400 (stan) / +0x3f8 (maksimum) = pole typu +0x6c (konstruktor 0x1001aad7) [kod]
    void set_fuel(double v) { fuel_ = v; }
    double get_fuel() const { return fuel_; }
    // HUD (AirCraft.type 0x10003ba2…0x10003c8d) [kod, Etap 69]: wskazówka „PRĘDKOŚĆ” = przepustnica wygładzana
    // 0.95/0.05 na krok (+0x540); kolor paliwa przy pustym baku (+0x550, licznik +0x554)
    double get_hud_throttle() const { return hud_throttle_; }
    int get_fuel_color() const { return fuel_color_; }
    void set_fuel_max(double v) { fuel_max_ = v; }
    double get_fuel_max() const { return fuel_max_; }
    // spalanie tylko u pojazdu bez AI (+0x208 = 0, AirCraft 0x10003bf5) — skrypt ustawia przy AIActivate
    void set_fuel_use(bool v) { fuel_use_ = v; }
    bool get_fuel_use() const { return fuel_use_; }
    // zdrowie / maksimum — do wycieku poniżej 30 % (skrypt ustawia przy zmianie zdrowia)
    void set_health_ratio(double v) { health_ratio_ = v; }
    double get_health_ratio() const { return health_ratio_; }
    // zdarzenie 127 (AfVehicle 0x1001ed91): paliwo += v, najwyżej maksimum [kod]
    void add_fuel(double v) { fuel_ = std::min(fuel_ + v, fuel_max_); }
    void set_collisions(bool v) { collisions_ = v; }
    bool get_collisions() const { return collisions_; }
    void step(double delta);  // jak _physics_process (testy, sterowanie z zewnątrz)
    void set_collision_mask(int m) { collision_mask_ = m; }
    int get_collision_mask() const { return collision_mask_; }

    // Odczyty dla skryptu misji i HUD.
    // Etap 39: masa bryły sztywnej = suma AddMassiveBlock/AddMassiveParticle z konstruktora (AirCraft.type
    // 0x10001f79…0x10002002): 0.375·m + 0.375·m + 0.125·m = 0.875·m (CcRigidBody +0x10, Cc.dll 0x1002a750/0x1002a7d0).
    // Prędkość = pęd / ta masa (CalcAuxiliary 0x1002ab40), impuls zderzenia też (StaticCollision 0x1002b1d1);
    // siły (ciężar, ciąg, stery, sondy) skalowane pełnym m (+0x3fc) [kod].
    double body_mass() const { return 0.875 * mass_; }
    godot::Vector3 get_velocity() const { return momentum_ / body_mass(); }
    void set_velocity(const godot::Vector3& v) { momentum_ = v * body_mass(); }
    // Etap 197: stan sieciowy 0x1000000 przenosi pęd (+0x294) i moment pędu (+0x2a0) AfVehicle [kod 0x1001f82c…]
    godot::Vector3 get_momentum() const { return momentum_; }
    void set_momentum(const godot::Vector3& v) { momentum_ = v; if (v != godot::Vector3()) rest_ms_ = 0; }
    godot::Vector3 get_ang_momentum() const { return ang_momentum_; }
    void set_ang_momentum(const godot::Vector3& v) { ang_momentum_ = v; if (v != godot::Vector3()) rest_ms_ = 0; }
    double get_speed() const { return get_velocity().length(); }
    double get_forward_speed() const;
    bool is_on_ground() const { return on_ground_; }
    bool is_resting() const { return rest_ms_ >= 2000; }   // Etap 105: uśpienie AfVehicle (0x1001ba9a)
    double get_rpm() const { return rpm_; }
    bool is_engine_running() const { return engine_running_; }
    bool is_engine_starting() const { return engine_starting_; }
    double get_slip() const { return slip_; }   // AfVehicle +0x558 (wygładzony przechył; parametr dźwięku engineturn)
    double get_thrust_k() const { return thrust_k_; }
    // diagnostyka Etapu 214 (odtworzenie stanu z zapisu oryginału): obroty +0x560, współczynnik ciągu +0x568, flagi
    // silnika +0x564 / +0x565
    void debug_set_engine(double rpm, double thrust_k, bool starting, bool running) {
        rpm_ = rpm; thrust_k_ = thrust_k; engine_starting_ = starting; engine_running_ = running;
    }
    // flaga ziemi +0x464 i licznik sond +0x5e4 (Etap 214, ta sama diagnostyka)
    void debug_set_ground(bool on_ground, int probe_counter) { on_ground_ = on_ground; probe_counter_ = probe_counter; }
    double take_crash_damage() { const double d = crash_damage_; crash_damage_ = 0; return d; }
    // silnik od razu pracuje (testy, start w powietrzu): obroty = przepustnica, bez fazy rozruchu
    void start_engine() { engine_running_ = true; engine_starting_ = false; rpm_ = throttle_; }
    double get_last_impact() const { return last_impact_; }  // prędkość zderzenia w ostatnim kroku
    // diagnostyka (Etap 34): kontakty OBB z ostatniego kroku: na iterację pary (punkt bryły, punkt świata)…,
    // potem znacznik (−1000 − iteracja, głębokość, v_rel)
    godot::PackedVector3Array get_last_contacts() const { return contacts_; }
    void reset_motion();
    // Etap 44: NfEventImpulse (0x7b) → AfVehicle::ProcessEvent 0x1001ecbf: CcRigidBody::ApplyImpulse(0.1·wektor,
    // punkt, flaga 0) — Cc 0x1002af8f: pęd += J, moment pędu += r × J, r wprost z wywołania [kod]. Skalę 0.1 i
    // r liczy skrypt (weapons.gd).
    void apply_impulse(const godot::Vector3& j, const godot::Vector3& r) { momentum_ += j; ang_momentum_ += r.cross(j); }
    // półwymiary OBB bryły (te same co w collide_obb_cc): (0.25·skala, 0.06, 0.25·skala)
    godot::Vector3 get_box_half() const { return godot::Vector3(0.25 * type_scale_, 0.06, 0.25 * type_scale_); }
    // świat zderzeń jak BSP oryginału (Etap 36): trójkąty ciał statycznych/drzwi w układzie lokalnym węzła
    static void register_collision_body(godot::Node3D* node, const godot::PackedVector3Array& faces, int room = -1,
                                        const godot::PackedInt32Array& surfaces = godot::PackedInt32Array());
    // Etap 37: świat kolizji z danych BSP oryginału (pokoje, portale, rodzaje powierzchni)
    static int world_add_room(const godot::String& name, const godot::PackedVector3Array& tris,
                              const godot::PackedInt32Array& surface, const godot::PackedInt32Array& portal);
    static void world_set_room_portals(int room, const godot::PackedVector3Array& tris, const godot::PackedInt32Array& target);
    static int world_room_count();
    // Etap 220: ziarno wspólnego generatora MSVCRT rand() (oryginał: srand(timeGetTime()) w Dogfighter.exe 0x41609e)
    static void msvcrt_srand(int64_t seed);
    static int64_t msvcrt_rand_next();   // Etap 225 (R81): wspólny ciąg rand() dla skryptów (OaRand)
    static godot::Object* world_body_node(int source);
    static godot::Dictionary world_light_polys(int room, const godot::Vector3& center, double radius);
    static godot::Dictionary light_polys_tris(const godot::PackedVector3Array& tris, const godot::Color& col, const godot::Vector3& center, double radius);
    static int world_room_index(const godot::String& name);
    static godot::String world_room_name(int room);
    static godot::Dictionary trace_world(const godot::Vector3& from, const godot::Vector3& to, int room, bool two_sided,
                                         bool follow_portals);
    static int world_trace_portals(const godot::Vector3& from, const godot::Vector3& to, int room);
    // Etap 58: odcinek pocisku — świat, obiekty i bryły aktorów (NfProjectile::DetectCollisions 0x10035ef0)
    static godot::Dictionary trace_projectile(const godot::Vector3& from, const godot::Vector3& to, int room,
                                              godot::Node3D* shooter);
    static godot::Dictionary trace_line_flags(const godot::Vector3& from, const godot::Vector3& to, int room,
                                              godot::Node3D* self, bool use_static, bool use_dynamic,
                                              bool follow_portals, bool two_sided);
    // Etap 58: zderzenie bryły jednostki pływającej ze światem (WaterUnit.type 0x100025a0…0x10002b25)
    static godot::Dictionary vehicle_collide(godot::Node3D* self, const godot::Vector3& pos, const godot::Basis& r,
                                             const godot::Vector3& offset, const godot::Vector3& half, int room,
                                             const godot::Vector3& momentum, const godot::Vector3& ang_momentum,
                                             const godot::Vector3& inv_inertia, double mass, bool skip_barrier,
                                             double restitution);
    static godot::Dictionary water_unit_collide(godot::Node3D* self, const godot::Vector3& pos, const godot::Basis& r,
                                                const godot::Vector3& offset, const godot::Vector3& half, int room,
                                                const godot::Vector3& momentum, const godot::Vector3& ang_momentum,
                                                const godot::Vector3& inv_inertia, double mass, bool in_water);
    // Etap 46: ruch znajdźki jak AfPickup::Update (AfEngine 0x10017f80…0x100182b6)
    static godot::Dictionary editor_object_move(godot::Node3D* self, const godot::Vector3& center, const godot::Basis& axes,
                                                const godot::Vector3& half, const godot::Vector3& m, int room,
                                                const godot::PackedByteArray& room_ok, bool falling);
    static godot::Dictionary editor_camera_move(const godot::Vector3& pos, const godot::Vector3& m, int room,
                                                const godot::PackedByteArray& room_ok);
    static godot::Dictionary pickup_step(const godot::Vector3& pos, const godot::Vector3& vel, double dt, int room,
                                         double radius);
    static godot::Dictionary pause_camera_push(const godot::Vector3& pos, int room, godot::Object* skip_actor);
    void set_room(int r) { room_ = r; cache_dirty_ = true; }
    int get_room() const { return room_; }
    double get_sim_time() const { return sim_time_; }
    // Etap 38: pojazd jako przeszkoda (dynamiczny BSP modelu); trójkąty w układzie węzła aktora
    static void register_actor_body(godot::Node3D* node, const godot::PackedVector3Array& faces);
    static void set_actor_body_enabled(godot::Node3D* node, bool on);
    static void set_collision_body_enabled(godot::Node3D* node, bool on);   // Etap 47: dowolne ciało (IaBreakable)
    static void clear_collision_bodies();
    static int collision_body_count();

    void _physics_process(double delta) override;
    void _ready() override;

protected:
    static void _bind_methods();

private:
    void tick(double dt);
    void collide_obb(const godot::Basis& r, godot::Vector3& pos);
    bool collide_obb_cc(const godot::Basis& r, godot::Vector3& pos);
    void probe_ground(godot::Vector3& force, godot::Vector3& torque, const godot::Basis& r);
    godot::Vector3 omega(const godot::Basis& r) const;
    bool dbg_active(const godot::Vector3& p) const;

    // parametry
    double speed_pct_ = 100, control_pct_ = 100, mass_ = 100, type_scale_ = 1, tick_rate_ = 1000.0 / 12.0;
    bool simulate_ = true, collisions_ = true;
    int collision_mask_ = 1;
    godot::Vector3 inv_inertia_;  // tensor diagonalny w układzie samolotu (odwrotność)

    // stan bryły
    godot::Vector3 momentum_, ang_momentum_, force_, torque_;
    double accum_ = 0;

    // stan samolotu
    double throttle_in_ = 0, throttle_ = 0, elevator_ = 0, aileron_ = 0, rpm_ = 0;
    bool engine_starting_ = false, engine_running_ = false;   // AfVehicle +0x564 / +0x565
    double engine_start_t_ = 0;                                // +0x55c [s]
    int engine_check_ = 0;                                     // +0x5e8
    int probe_counter_ = 1000;
    // Etap 37: pokój samolotu (CcSrtNode::GetRoom) i bufor zderzeń NfActor (+0xa0, +0xf0…+0x108, +0x9d)
    int room_ = -1;
    double sim_time_ = 0;
    bool cache_dirty_ = true;
    int cache_room_ = -1;
    godot::Vector3 cache_c_, cache_ext_;
    std::shared_ptr<void> cache_list_;   // std::vector<WTri> (typ z oa_aircraft.cpp)
    mutable bool dbg_parsed_ = false, dbg_on_ = false;
    mutable double dbg_t0_ = 0, dbg_t1_ = 0, dbg_r_ = 0;
    mutable godot::Vector3 dbg_c_;
    double slip_ = 0, contact_ = 0, last_impact_ = 0, crash_damage_ = 0;
    double thrust_k_ = 1.0;   // +0x568 współczynnik ciągu (Etap 211)
    godot::PackedVector3Array contacts_;
    godot::Ref<godot::BoxShape3D> obb_shape_;
    bool on_ground_ = false, shot_down_ = false;
    bool in_water_ = false, too_high_ = false;
    double water_y_ = 0.0;   // +0x468 — wysokość środka przy wlocie do wody (Etap 224)
    uint32_t detect_counter_ = 0;
    // Etap 105: licznik spoczynku AfVehicle +0x458/+0x45c (ms, 64 bity); konstruktor 0x1001aa5b: 1999
    int64_t rest_ms_ = 1999;
    bool seg_pull_ = false;   // Etap 102: krok, w którym odcinek A (0x1001be27) cofnął położenie
    godot::Vector3 detect_seg_a_, detect_seg_b_;
    int detect_seg_room_ = -1, detect_seq_ = 0;
    bool detect_tick_ = true;
    bool player_owned_ = true;
    bool heli_ = false;   // Etap 289 [rozszerzenie]
    bool drone_ = false;   // Etap 303 [rozszerzenie]
    double drone_climb_ = 0, drone_yaw_ = 0, drone_fwd_ = 0, drone_side_ = 0;
    double high_t_ = 0, water_t_ = 0;   // +0x5ec, +0x5f0
    double fuel_ = 100, fuel_max_ = 100, health_ratio_ = 1;
    double hud_throttle_ = 0;          // +0x540 (konstruktor 0x100021b4: 0)
    int fuel_color_ = -1, fuel_blink_ = 2;   // +0x550 = 0xffffffff, +0x554 = 2 (0x100021c0, 0x100021ca)
    bool fuel_use_ = false;
};

}  // namespace openairfix
