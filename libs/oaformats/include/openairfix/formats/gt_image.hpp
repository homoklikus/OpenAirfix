#pragma once
// Tekstury GtIm (*.gti). Struktura: tools/cc_formats/ksy/gt_image.ksy.
// Plik zawiera kilka chunków "Imag" z tą samą grafiką w różnych formatach.
// Dekodujemy poziom 0 z wariantu truecolor:
//   argb8888 — bajty B,G,R,A (upakowany u32 ARGB, little-endian)
//   rgb888   — bajty R,G,B (w Airfix Dogfighter; zgodnie z cc-tools convert.py, potwierdzone wizualnie:
//              ta sama grafika kadłuba Spitfire'a zapisana raz jako rgb888, raz jako argb8888,
//              daje identyczne kolory tylko przy tej regule; ogień/eksplozje wychodzą pomarańczowe).

#include <cstdint>
#include <span>
#include <string>
#include <vector>

namespace oa::formats {

struct RgbaImage {
    uint32_t width = 0;
    uint32_t height = 0;
    std::vector<uint8_t> rgba;     // RGBA8, wiersze od góry
    std::string source_format;     // "argb8888" / "rgb888"
    bool has_alpha = false;        // jakikolwiek piksel z alfą < 255
    bool alpha_binary = true;      // alfa wyłącznie 0 lub 255
};

struct GtImageInfo {
    uint32_t format;    // wartość enum gt_fmt
    uint32_t width, height, palette_size, mipmap_levels;
};

// Wybór wariantu truecolor, gdy plik zawiera oba (8 plików interfejsu, np. Graphics/Frontend/Window/flap_*.gti;
// warianty różnią się treścią, nie tylko alfą — który pokazuje gra: docs/OPEN_QUESTIONS.md).
enum class GtiVariant { PreferAlpha, PreferOpaque };

std::vector<GtImageInfo> gti_list_images(std::span<const uint8_t> data);
RgbaImage gti_decode(std::span<const uint8_t> data, GtiVariant variant = GtiVariant::PreferAlpha);   // rzuca std::runtime_error

} // namespace oa::formats
