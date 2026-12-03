// OpenAirfix — skrypt misji AFS (libs/oaafs) jako węzeł Godota.
//
// Węzeł kompiluje skrypt, uruchamia maszynę wirtualną i przekazuje funkcje wbudowane do
// hosta po stronie gry (dowolny obiekt z metodami afs_call(name, args) i afs_trigger(handle)).
// Napisy skryptu są w CP1252 i są zamieniane na UTF-8 w obie strony.
#pragma once

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

#include <openairfix/afs/afs.hpp>

#include <map>
#include <memory>

namespace openairfix {

class OaMission : public godot::Node {
    GDCLASS(OaMission, godot::Node)

public:
    OaMission();
    ~OaMission() override;

    // Kompilacja; false przy błędach (lista w get_diagnostics()).
    bool load_script(const godot::String& path, const godot::PackedStringArray& include_dirs,
                     const godot::Dictionary& predefs);
    godot::PackedStringArray get_diagnostics() const { return diagnostics_; }

    // Źródło skryptów: katalog gry gracza (Resource.up + pakiet językowy). Puste = pliki z dysku.
    bool set_game_dir(const godot::String& dir, const godot::String& language);
    godot::PackedStringArray list_missions() const;
    godot::PackedStringArray list_game_files(const godot::String& dir, const godot::String& ext) const;
    // plik z paczek gry (Resource.up + paczka języka) po set_game_dir; pusty, gdy brak
    godot::PackedByteArray read_game_file(const godot::String& path) const;
    // Etap 55: tekstura GtIm (*.gti) → Image RGBA8 (oaformats gti_decode, poziom 0, wariant z alfą)
    static godot::Ref<godot::Image> gti_image(const godot::PackedByteArray& data);
    // Portale domu (.world → .ccf) dla grafu pokoi AI (AfAIrouter::BuildFromWorld): pokoje i instancje portali
    // z pokojem, rodzajem, pokojem docelowym i położeniem (układ gry).
    godot::Dictionary world_portals(const godot::String& world_path) const;
    // Etap 170: węzły CcNull świata w kolejności CcWorld::GetNextGlobalNull (Cc 0x10011840)
    godot::Array world_global_nulls(const godot::String& world_path) const;
    godot::Dictionary world_collision(const godot::String& world_path) const;   // Etap 37
    godot::Array ccf_tree(const godot::String& ccf_path) const;   // Etap 65: węzły CCF z rodzicami
    godot::String get_main_object() const { return main_object_; }

    // Wykonanie: nowy proces (id), zdarzenie, krok harmonogramu.
    int spawn(const godot::String& object, const godot::String& process);
    bool fire_event(int pid, const godot::String& event, const godot::Array& args);
    void refresh(double dt);
    bool has_event(int pid, const godot::String& event) const;

    void set_host(godot::Object* host) { host_obj_ = host ? host->get_instance_id() : 0; }
    godot::Object* get_host() const;

    godot::Dictionary get_stats() const;

    // Układ gry → Godot (jak level2godot): pozycja (x, y, −z), kąty a1..a3 z .level/AFS.
    static godot::Basis game_basis(const godot::Vector3& angles);
    static godot::Vector3 game_position(const godot::Vector3& p);

protected:
    static void _bind_methods();

private:
    struct Bridge;
    std::unique_ptr<afs::Program> program_;
    std::unique_ptr<Bridge> bridge_;
    std::unique_ptr<afs::Vm> vm_;
    std::map<int, afs::Process*> procs_;
    godot::PackedStringArray diagnostics_;
    godot::String main_object_;
    uint64_t host_obj_ = 0;
    std::shared_ptr<void> packages_;   // oa::formats::PackageSet (ukryty, by nie wciągać nagłówka)
};

}  // namespace openairfix
