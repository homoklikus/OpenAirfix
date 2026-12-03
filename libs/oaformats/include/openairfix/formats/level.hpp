#pragma once
// Poziomy misji / edytora domu (*.level). Kontener chunków 4CC (AfChunkContainer), korzeń "FHOU".
// Struktura potwierdzona na 31 plikach (Etap 5, docs/FILE_FORMATS.md):
//   HOUS  ścieżka .world
//   GCCS  u32 (suma kontrolna? — niepotwierdzone)
//   OBJE  f32 x,y,z, f32 a1,a2,a3 (radiany), napis pokój, napis ścieżka .object
//   MODL  jak OBJE + napis nazwa logiczna (np. "plrbase", "keyspawn") + 18–20 bajtów parametrów (nieznane)
//   IAOB  napis klasa (np. "IaLightswitch"), napis nazwa meshu domu, parametry (nieznane)
// Współrzędne: układ gry (lewoskrętny), te same co w plikach .ccf domu.

#include <array>
#include <cstdint>
#include <span>
#include <string>
#include <vector>

#include "openairfix/formats/ccf_scene.hpp"   // Vec3

namespace oa::formats {

struct LevelObject {
    enum class Kind { Object, Model } kind = Kind::Object;   // OBJE / MODL
    Vec3 position;
    Vec3 angles;              // a1, a2, a3 w kolejności z pliku (interpretacja: docs/FILE_FORMATS.md)
    std::string room;
    std::string object_path;  // np. "Game\\Objects\\Static\\bed_kid.object"
    std::string name;         // tylko MODL
    std::vector<uint8_t> params;   // tylko MODL: bajty po nazwie
};

struct LevelInteractive {     // IAOB
    std::string cls;          // np. "IaDoor", "IaLightswitch"
    std::string target;       // nazwa meshu w domu, np. "door_livingroom_entrancehall"
    std::vector<uint8_t> params;
};

struct Level {
    std::string world_path;   // HOUS
    uint32_t gccs = 0;
    std::vector<LevelObject> objects;
    std::vector<LevelInteractive> interactives;
    std::vector<std::string> unknown_chunks;
};

Level level_parse(std::span<const uint8_t> data);   // rzuca std::runtime_error

// Macierz obrotu z kątów poziomu (kolejność D3DXMatrixRotationYawPitchRoll, wektory wierszowe):
// yaw = a2 (wokół Y), pitch = a1 (wokół X), roll = a3 (wokół Z); M = Rz(-roll) · Rx(-pitch) · Ry(yaw).
// Znaki pitch/roll zanegowane względem D3DX — zweryfikowane geometrycznie (Etap 5).
// Wynik: wiersze macierzy (jak Mat3 w ccf_scene.hpp), świat = v · M + p.
Mat3 level_rotation(const Vec3& angles);

} // namespace oa::formats
