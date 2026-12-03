// text2json — teksty Airfix Dogfighter (<Język>.loc i odprawy *.brf) do JSON w UTF-8.
#include <algorithm>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <set>
#include <string>

#include <json.hpp>

#include "openairfix/formats/game_text.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace fs = std::filesystem;
using json = nlohmann::json;
using namespace oa::formats;

namespace {

constexpr const char* kVersion = "0.1.0";

[[noreturn]] void usage(int code) {
    std::cerr << "text2json " << kVersion << R"( — teksty gry do JSON (UTF-8)

Użycie:
  text2json --game <katalog_gry> --language <Polski|English|German|French|Italian> --out-dir <katalog>

Zapisuje loc_<język>.json (id → tekst) i briefings_<język>.json (odprawy misji z Game\Missions\Briefing,
z odwołaniami @NNNN rozwiązanymi przez tablicę językową i wersją bez znaczników).
)";
    std::exit(code);
}

// Kontrola dekodowania: znaki, które w polskim tekście zostałyby po błędnej tablicy
int suspicious(const std::string& s, std::string_view language) {
    if (language != "Polski") return int(std::count(s.begin(), s.end(), '\xEF'));   // U+FFFD zaczyna się od EF BF BD
    int n = 0;
    for (const char* bad : {"$", "[", "]", "{", "ä", "å", "ö", "ø", "ü", "\xEF\xBF\xBD"})
        for (size_t p = 0; (p = s.find(bad, p)) != std::string::npos; ++p) ++n;
    return n;
}

} // namespace

int main(int argc, char** argv) try {
    fs::path game, out;
    std::string lang;
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto next = [&]() -> std::string { if (i + 1 >= argc) usage(2); return argv[++i]; };
        if (a == "--game") game = next();
        else if (a == "--language") lang = next();
        else if (a == "--out-dir") out = next();
        else if (a == "-h" || a == "--help") usage(0);
        else { std::cerr << "nieznany argument: " << a << "\n"; usage(2); }
    }
    if (game.empty() || lang.empty() || out.empty()) usage(2);
    fs::create_directories(out);

    // tablica językowa leży w katalogu gry (nie w archiwum)
    std::ifstream lf(game / (lang + ".loc"), std::ios::binary);
    if (!lf) throw std::runtime_error("brak " + (game / (lang + ".loc")).string());
    const std::vector<uint8_t> lbytes((std::istreambuf_iterator<char>(lf)), {});
    const LocTable loc = loc_parse(lbytes, lang);
    json jl = json::object();
    int loc_susp = 0;
    std::vector<int> susp_ids;
    for (const auto& [id, t] : loc.text) {
        jl[std::to_string(id)] = t;
        const int s = suspicious(t, lang);
        if (s) { loc_susp += s; if (susp_ids.size() < 20) susp_ids.push_back(id); }
    }
    std::ofstream(out / ("loc_" + lang + ".json")) << json{{"tool", std::string("text2json ") + kVersion}, {"language", lang},
                                                          {"entries", loc.text.size()}, {"bad_lines", loc.bad_lines},
                                                          {"trailing_junk", loc.trailing_junk}, {"text", jl}}.dump(2) << "\n";
    std::cout << "loc_" << lang << ".json: " << loc.text.size() << " wpisów, wierszy niepasujących: " << loc.bad_lines
              << ", z resztą po cudzysłowie: " << loc.trailing_junk << ", podejrzanych znaków: " << loc_susp << "\n";
    if (!susp_ids.empty()) {
        std::cout << "  podejrzane id:";
        for (int id : susp_ids) std::cout << " " << id;
        std::cout << "\n";
    }

    // odprawy
    const PackageSet pk = PackageSet::open_game_dir(game, lang);
    std::set<std::string> paths, seen;
    const std::string prefix = "game\\missions\\briefing\\";
    for (const auto& a : pk.archives())
        for (const auto& e : a->entries()) {
            std::string p = normalize_path(e.path);
            std::string l = p;
            std::transform(l.begin(), l.end(), l.begin(), [](unsigned char c) { return char(std::tolower(c)); });
            if (l.rfind(prefix, 0) == 0 && l.size() > 4 && l.compare(l.size() - 4, 4, ".brf") == 0 && seen.insert(l).second) paths.insert(e.path);
        }
    json jb = json::array();
    int brf_susp = 0, refs_left = 0, failed = 0;
    for (const auto& p : paths) {
        try {
            const auto data = pk.read(p);
            Briefing b = briefing_parse(*data, lang);
            auto R = [&](const std::string& s) { return resolve_loc_refs(s, loc); };
            json one = {{"file", p}, {"name", R(b.name)}, {"selected_aircraft", b.selected_aircraft}, {"aircraft", b.aircraft}};
            for (auto [k, v] : {std::pair<const char*, std::string*>{"text", &b.text}, {"text2", &b.text2}, {"outline", &b.outline},
                                {"outline2", &b.outline2}, {"primary", &b.primary}, {"secondary", &b.secondary}}) {
                if (v->empty()) continue;
                const std::string r = R(*v);
                one[k] = r;
                one[std::string(k) + "_plain"] = briefing_markup_to_plain(r);
                brf_susp += suspicious(briefing_markup_to_plain(r), lang);
                for (size_t q = 0; (q = r.find('@', q)) != std::string::npos; ++q) ++refs_left;
            }
            if (!b.unknown_tags.empty()) one["unknown_tags"] = b.unknown_tags;
            jb.push_back(one);
        } catch (const std::exception& e) {
            ++failed;
            std::cerr << "text2json: " << p << ": " << e.what() << "\n";
        }
    }
    std::ofstream(out / ("briefings_" + lang + ".json")) << json{{"tool", std::string("text2json ") + kVersion}, {"language", lang},
                                                                {"briefings", jb}}.dump(2) << "\n";
    std::cout << "briefings_" << lang << ".json: " << jb.size() << " odpraw, błędów: " << failed << ", podejrzanych znaków: " << brf_susp
              << ", nierozwiązanych @: " << refs_left << "\n";
    return failed ? 1 : 0;
} catch (const std::exception& e) {
    std::cerr << "text2json: błąd: " << e.what() << "\n";
    return 1;
}
