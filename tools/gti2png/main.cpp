// gti2png — konwersja tekstur GtIm (*.gti) z Airfix Dogfighter do PNG.
// Zastępuje prototyp tools/prototypes/gti2png.py (zgodność pikseli sprawdzona: docs/CONVERSION_PLAN.md).

#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <set>
#include <string>
#include <vector>

#define STB_IMAGE_WRITE_IMPLEMENTATION
#include <stb_image_write.h>
#include <json.hpp>

#include "openairfix/formats/gt_image.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace fs = std::filesystem;
using json = nlohmann::json;
using namespace oa::formats;

namespace {

constexpr const char* kVersion = "0.2.0";

[[noreturn]] void usage(int code) {
    std::cerr << "gti2png " << kVersion << R"( — konwersja tekstur GTI (Airfix Dogfighter) do PNG

Użycie:
  gti2png <plik.gti> <wynik.png>                                   plik z dysku
  gti2png --info <plik.gti>                                        lista wariantów obrazu
  gti2png --game <katalog_gry> --gti <ścieżka w archiwum> -o <wynik.png>
  gti2png --game <katalog_gry> --batch <katalog w archiwum | .> --out-dir <katalog> [--recursive] [--language <język>]

Opcje:
  --prefer-opaque   gdy plik ma oba warianty truecolor, wybierz rgb888 zamiast argb8888 (zachowanie prototypu)

Zapisywany jest poziom 0 mipmap wariantu truecolor (argb8888 z alfą albo rgb888).
Nazwy plików z archiwów (Windows-1252) są zapisywane w UTF-8.
Tryb wsadowy zachowuje ścieżki względne i zapisuje raport <out-dir>/gti2png_summary.json.
)";
    std::exit(code);
}

std::vector<uint8_t> read_file(const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    if (!f) throw std::runtime_error("nie można otworzyć " + p.string());
    return {std::istreambuf_iterator<char>(f), {}};
}

void write_png(const fs::path& out, const RgbaImage& img) {
    if (!out.parent_path().empty()) fs::create_directories(out.parent_path());
    if (!stbi_write_png(out.string().c_str(), int(img.width), int(img.height), 4, img.rgba.data(), int(img.width) * 4))
        throw std::runtime_error("zapis PNG nie powiódł się: " + out.string());
}

const char* format_name(uint32_t f) {
    switch (f) {
    case 3: return "p8"; case 4: return "ap88"; case 6: return "?6"; case 7: return "rgb888"; case 8: return "argb8888";
    default: return "?";
    }
}

int run_batch(const fs::path& game, const std::string& dir, const fs::path& out_dir, bool recursive, const std::string& lang,
              GtiVariant variant) {
    const PackageSet pk = PackageSet::open_game_dir(game, lang);
    std::string prefix = normalize_path(dir);
    while (!prefix.empty() && prefix.back() == '\\') prefix.pop_back();
    if (!prefix.empty()) prefix += '\\';
    // Ostatni pakiet wygrywa (jak PackageSet::read) — zbieramy unikalne ścieżki.
    std::map<std::string, std::string> files;   // znormalizowana -> oryginalna
    for (const auto& a : pk.archives())
        for (const auto& e : a->entries()) {
            const std::string p = normalize_path(e.path);
            if (p.rfind(prefix, 0) != 0 || p.size() < 4 || p.compare(p.size() - 4, 4, ".gti") != 0) continue;
            if (!recursive && p.find('\\', prefix.size()) != std::string::npos) continue;
            files[p] = e.path;
        }
    std::map<std::string, size_t> by_format;
    json failures = json::array(), both_variants = json::array();
    size_t ok = 0, with_alpha = 0;
    for (const auto& [norm, orig] : files) {
        try {
            const auto data = pk.read(orig);
            const RgbaImage img = gti_decode(*data, variant);
            {
                bool has_a = false, has_o = false;
                for (const auto& i : gti_list_images(*data)) { has_a |= i.format == 8; has_o |= i.format == 7; }
                if (has_a && has_o) both_variants.push_back(orig);
            }
            std::string rel = cp1252_to_utf8(orig.substr(prefix.size()));
            for (char& c : rel) if (c == '\\') c = '/';
            write_png(out_dir / fs::path(rel).replace_extension(".png"), img);
            ++ok;
            ++by_format[img.source_format];
            if (img.has_alpha) ++with_alpha;
        } catch (const std::exception& e) {
            std::string formats;
            try {
                for (const auto& i : gti_list_images(*pk.read(orig))) formats += std::string(formats.empty() ? "" : ",") + format_name(i.format);
            } catch (...) {}
            failures.push_back({{"path", orig}, {"error", e.what()}, {"formats", formats}});
        }
    }
    json summary = {{"tool", std::string("gti2png ") + kVersion}, {"dir", dir}, {"recursive", recursive},
                    {"files", files.size()}, {"converted", ok}, {"with_alpha", with_alpha},
                    {"variant_preference", variant == GtiVariant::PreferAlpha ? "argb8888" : "rgb888"},
                    {"by_source_format", by_format}, {"files_with_both_truecolor_variants", both_variants},
                    {"failures", failures}};
    fs::create_directories(out_dir);
    std::ofstream(out_dir / "gti2png_summary.json") << summary.dump(2) << "\n";
    std::cout << "gti2png: " << ok << "/" << files.size() << " skonwertowano, niepowodzeń: " << failures.size()
              << " -> " << out_dir.string() << "\n";
    for (const auto& f : failures) std::cout << "  ! " << f["path"].get<std::string>() << ": " << f["error"].get<std::string>()
                                             << " [" << f["formats"].get<std::string>() << "]\n";
    return failures.empty() ? 0 : 2;
}

} // namespace

int main(int argc, char** argv) try {
    std::vector<std::string> a(argv + 1, argv + argc);
    if (a.empty() || a[0] == "-h" || a[0] == "--help") usage(a.empty() ? 2 : 0);
    if (a[0] == "--info") {
        if (a.size() != 2) usage(2);
        for (const auto& i : gti_list_images(read_file(a[1])))
            std::cout << format_name(i.format) << " " << i.width << "x" << i.height << " paleta=" << i.palette_size
                      << " mipmapy=" << i.mipmap_levels << "\n";
        return 0;
    }
    if (a[0].rfind("--", 0) != 0) {   // plik lokalny: gti2png <wej> <wyj> [--prefer-opaque]
        if (a.size() != 2 && !(a.size() == 3 && a[2] == "--prefer-opaque")) usage(2);
        write_png(a[1], gti_decode(read_file(a[0]), a.size() == 3 ? GtiVariant::PreferOpaque : GtiVariant::PreferAlpha));
        return 0;
    }
    fs::path game, out, out_dir;
    std::string gti, batch, lang;
    bool recursive = false, has_batch = false;
    GtiVariant variant = GtiVariant::PreferAlpha;
    for (size_t i = 0; i < a.size(); ++i) {
        auto next = [&]() -> std::string { if (i + 1 >= a.size()) usage(2); return a[++i]; };
        if (a[i] == "--game") game = next();
        else if (a[i] == "--gti") gti = next();
        else if (a[i] == "-o" || a[i] == "--out") out = next();
        else if (a[i] == "--batch") { batch = next(); has_batch = true; if (batch == ".") batch.clear(); }
        else if (a[i] == "--out-dir") out_dir = next();
        else if (a[i] == "--recursive") recursive = true;
        else if (a[i] == "--prefer-opaque") variant = GtiVariant::PreferOpaque;
        else if (a[i] == "--language") lang = next();
        else { std::cerr << "nieznany argument: " << a[i] << "\n"; usage(2); }
    }
    if (game.empty()) usage(2);
    if (has_batch) { if (out_dir.empty()) usage(2); return run_batch(game, batch, out_dir, recursive, lang, variant); }
    if (gti.empty() || out.empty()) usage(2);
    const PackageSet pk = PackageSet::open_game_dir(game, lang);
    const auto data = pk.read(gti);
    if (!data) throw std::runtime_error("brak w archiwach: " + gti);
    write_png(out, gti_decode(*data, variant));
    return 0;
} catch (const std::exception& e) {
    std::cerr << "gti2png: błąd: " << e.what() << "\n";
    return 1;
}
