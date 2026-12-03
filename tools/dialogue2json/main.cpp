// dialogue2json — kwestie do dubbingu OpenAirfix: komunikaty misji (Message() w skryptach AFS) i odprawy (*.brf),
// z tekstami we wszystkich językach gry. Wynik: dialogue.json (dla silnika) + scenariusze CSV dla aktorów.
#include <algorithm>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <string>

#include <json.hpp>

#include "openairfix/formats/afs_messages.hpp"
#include "openairfix/formats/game_text.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace fs = std::filesystem;
using json = nlohmann::json;
using namespace oa::formats;

namespace {

constexpr const char* kVersion = "0.1.0";
struct Lang { const char* name; const char* code; double chars_per_s; };   // tempo mowy lektorskiej (szacunek)
const Lang kLangs[] = {{"Polski", "pl", 13.5}, {"English", "en", 15.0}, {"German", "de", 14.0}, {"French", "fr", 15.0}, {"Italian", "it", 15.0}};

[[noreturn]] void usage(int code) {
    std::cerr << "dialogue2json " << kVersion << R"( — scenariusz dubbingu z tekstów gry

Użycie:
  dialogue2json --game <katalog_gry> --out-dir <katalog dialogue.json> [--csv-dir <katalog scenariuszy>] [--voice-dir <katalog voice>]

--voice-dir: katalog z nagraniami <kod języka>/<plik> (np. voice/pl/msg_1100.ogg) — oznacza, co już nagrano.
)";
    std::exit(code);
}

std::string lower(std::string s) { for (char& c : s) c = char(std::tolower(static_cast<unsigned char>(c))); return s; }

std::string audio_file(const std::string& key) {   // msg:1100 → msg_1100, brief:allied1:text → brief_allied1_text
    std::string f = key;
    for (char& c : f) if (c == ':') c = '_';
    return f;
}

std::string csv(const std::string& s) {
    std::string o = "\"";
    for (char c : s) { if (c == '"') o += '"'; o += c == '\n' ? ' ' : c; }
    return o + "\"";
}

size_t utf8_len(const std::string& s) { size_t n = 0; for (unsigned char c : s) if ((c & 0xC0) != 0x80) ++n; return n; }

// „Trapped yankee: -Hello!? I could…” → postać „Trapped yankee”, kwestia „Hello!? I could…”
bool split_speaker(const std::string& t, std::string& who, std::string& spoken) {
    const auto p = t.find(": -");
    if (p == std::string::npos || p == 0 || p > 40) { who.clear(); spoken = t; return false; }
    who = t.substr(0, p);
    spoken = t.substr(p + 3);
    return true;
}

std::string mission_of(const std::string& stem) {   // AlliedMission1_setup → AlliedMission1
    const auto p = stem.find("_setup");
    return p == std::string::npos ? stem : stem.substr(0, p);
}

} // namespace

int main(int argc, char** argv) try {
    fs::path game, out, csv_dir, voice_dir;
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto next = [&]() -> std::string { if (i + 1 >= argc) usage(2); return argv[++i]; };
        if (a == "--game") game = next();
        else if (a == "--out-dir") out = next();
        else if (a == "--csv-dir") csv_dir = next();
        else if (a == "--voice-dir") voice_dir = next();
        else if (a == "-h" || a == "--help") usage(0);
        else { std::cerr << "nieznany argument: " << a << "\n"; usage(2); }
    }
    if (game.empty() || out.empty()) usage(2);

    std::map<std::string, LocTable> loc;   // kod → tablica
    std::vector<const Lang*> langs;
    for (const Lang& L : kLangs) {
        std::ifstream f(game / (std::string(L.name) + ".loc"), std::ios::binary);
        if (!f) continue;
        const std::vector<uint8_t> b((std::istreambuf_iterator<char>(f)), {});
        loc[L.code] = loc_parse(b, L.name);
        langs.push_back(&L);
    }
    if (langs.empty()) throw std::runtime_error("brak plików .loc w " + game.string());

    // ---- komunikaty misji
    const PackageSet base = PackageSet::open_game_dir(game, "English");
    std::set<std::string> scripts, seen;
    for (const auto& a : base.archives())
        for (const auto& e : a->entries()) {
            const std::string l = lower(normalize_path(e.path));
            if (l.size() > 4 && l.compare(l.size() - 4, 4, ".afs") == 0 && seen.insert(l).second) scripts.insert(e.path);
        }
    struct Line { json j; std::string mission; int order = 0; };
    std::map<std::string, Line> lines;
    int skipped_total = 0, fallback_mismatch = 0, missing_loc = 0, order = 0;
    for (const auto& sp : scripts) {
        const auto data = base.read(sp);
        if (!data) continue;
        const std::string norm = normalize_path(sp);
        const std::string file = norm.substr(norm.find_last_of('\\') + 1);
        const std::string sstem = file.substr(0, file.find_last_of('.'));
        int skipped = 0;
        const auto msgs = afs_find_messages(std::string_view(reinterpret_cast<const char*>(data->data()), data->size()), &skipped);
        skipped_total += skipped;
        int unloc = 0;
        for (const auto& m : msgs) {
            const std::string key = m.loc_id ? "msg:" + std::to_string(*m.loc_id) : "afs:" + sstem + ":" + std::to_string(++unloc);
            Line& L = lines[key];
            if (L.j.is_null()) {
                L.mission = mission_of(sstem);
                L.order = ++order;
                L.j = {{"key", key}, {"kind", "message"}, {"duration", m.duration}, {"occurrences", json::array()}, {"text", json::object()}};
                if (m.loc_id) L.j["loc_id"] = *m.loc_id;
                for (const Lang* lg : langs) {
                    const std::string* t = m.loc_id ? loc[lg->code].find(*m.loc_id) : nullptr;
                    if (t) L.j["text"][lg->code] = *t;
                    else if (std::string(lg->code) == "en") L.j["text"]["en"] = m.text;   // tekst z wywołania
                    else L.j["text"][lg->code] = nullptr;                                 // do przetłumaczenia
                }
                if (m.loc_id && !loc["en"].find(*m.loc_id)) ++missing_loc;
                if (m.loc_id && loc["en"].find(*m.loc_id) && *loc["en"].find(*m.loc_id) != m.text) ++fallback_mismatch;
            }
            L.j["duration"] = std::max(L.j["duration"].get<double>(), m.duration);
            L.j["occurrences"].push_back({{"script", norm}, {"line", m.line}, {"duration", m.duration}});
        }
    }

    // ---- odprawy (każdy język ma własny pakiet)
    std::map<std::string, std::map<std::string, std::string>> brief_text;   // klucz → kod → tekst
    std::map<std::string, std::pair<std::string, int>> brief_meta;           // klucz → (misja, kolejność)
    for (const Lang* lg : langs) {
        const PackageSet pk = PackageSet::open_game_dir(game, lg->name);
        std::set<std::string> done;
        for (const auto& a : pk.archives())
            for (const auto& e : a->entries()) {
                const std::string l = lower(normalize_path(e.path));
                if (l.rfind("game\\missions\\briefing\\", 0) != 0 || l.compare(l.size() - 4, 4, ".brf") != 0 || !done.insert(l).second) continue;
                const std::string stem = l.substr(l.find_last_of('\\') + 1, l.size() - l.find_last_of('\\') - 5);
                if (stem == "allaircrafts") continue;
                const Briefing b = briefing_parse(*pk.read(e.path), lg->name);
                // strony (TXT2/OUT2) zależą od języka — do dubbingu scalamy je w jedną kwestię
                const std::string text = b.text2.empty() ? b.text : b.text + "<br><br>" + b.text2;
                const std::string outline = b.outline2.empty() ? b.outline : b.outline + "<br><br>" + b.outline2;
                const std::pair<const char*, const std::string*> secs[] = {{"name", &b.name}, {"text", &text}, {"outline", &outline},
                    {"primary", &b.primary}, {"secondary", &b.secondary}};
                int k = 0;
                for (auto [sec, val] : secs) {
                    ++k;
                    if (val->empty()) continue;
                    const std::string key = "brief:" + stem + ":" + sec;
                    std::string plain = briefing_markup_to_plain(resolve_loc_refs(*val, loc[lg->code]));
                    for (const char* nav : {"Poprzednia strona", "Previous page", "Vorherige Seite", "Page précédente", "Pagina precedente",
                                            "Następna strona", "Next page", "Nächste Seite", "Page suivante", "Pagina successiva"})
                        for (size_t q; (q = plain.find(nav)) != std::string::npos;) plain.erase(q, std::string(nav).size());
                    while (!plain.empty() && (plain.front() == '\n' || plain.front() == ' ')) plain.erase(0, 1);
                    while (!plain.empty() && (plain.back() == '\n' || plain.back() == ' ')) plain.pop_back();
                    brief_text[key][lg->code] = plain;
                    brief_meta[key] = {stem, k};
                }
            }
    }
    for (const auto& [key, texts] : brief_text) {
        Line& L = lines[key];
        L.mission = brief_meta[key].first;
        L.order = 100000 + brief_meta[key].second;   // odprawy przed komunikatami danej misji — patrz sortowanie
        L.j = {{"key", key}, {"kind", "briefing"}, {"text", json::object()}};
        for (const Lang* lg : langs) {
            auto it = texts.find(lg->code);
            L.j["text"][lg->code] = it == texts.end() ? json(nullptr) : json(it->second);
        }
    }

    // ---- nagrania, szacunek długości
    std::map<std::string, int> recorded, too_long, untranslated;
    json arr = json::array();
    std::vector<std::pair<std::string, Line*>> sorted;
    for (auto& [k, L] : lines) {
        std::string m = lower(L.mission);   // allied1 / alliedmission1 → wspólny klucz sortowania
        for (const char* p : {"mission"}) if (auto q = m.find(p); q != std::string::npos) m.erase(q, std::string(p).size());
        L.j["mission"] = m;
        sorted.push_back({m, &L});
    }
    std::stable_sort(sorted.begin(), sorted.end(), [](const auto& a, const auto& b) {
        if (a.first != b.first) return a.first < b.first;
        const bool ab = a.second->j["kind"] == "briefing", bb = b.second->j["kind"] == "briefing";
        if (ab != bb) return ab;
        return a.second->order < b.second->order;
    });
    for (auto& [m, L] : sorted) {
        json audio = json::object(), est = json::object();
        for (const Lang* lg : langs) {
            const std::string rel = std::string(lg->code) + "/" + audio_file(L->j["key"]);
            std::string found;
            if (!voice_dir.empty())
                for (const char* ext : {".ogg", ".opus", ".wav"})
                    if (fs::exists(voice_dir / (rel + ext))) { found = rel + ext; break; }
            audio[lg->code] = found.empty() ? json(nullptr) : json(found);
            if (!found.empty()) ++recorded[lg->code];
            const json& t = L->j["text"][lg->code];
            if (t.is_null()) { ++untranslated[lg->code]; continue; }
            std::string w, sp;
            split_speaker(t.get<std::string>(), w, sp);
            const double s = std::round(10.0 * (0.4 + double(utf8_len(sp)) / lg->chars_per_s)) / 10.0;
            est[lg->code] = s;
            if (L->j["kind"] == "message" && s > L->j["duration"].get<double>()) ++too_long[lg->code];
        }
        L->j["audio"] = audio;
        L->j["speech_estimate_s"] = est;
        // postać: z prefiksu „Kto: -” w tekście angielskim; tekst mówiony bez prefiksu w każdym języku
        std::string who, spoken;
        json voice = json::object();
        for (const Lang* lg : langs) {
            const json& t = L->j["text"][lg->code];
            if (t.is_null()) { voice[lg->code] = nullptr; continue; }
            std::string w;
            split_speaker(t.get<std::string>(), w, spoken);
            voice[lg->code] = spoken;
            if (std::string(lg->code) == "en") who = w;
        }
        L->j["voice_text"] = voice;
        L->j["speaker"] = who.empty() ? (L->j["kind"] == "briefing" ? "narrator" : "radio") : who;
        arr.push_back(L->j);
    }

    std::map<std::string, int> speakers;
    for (const auto& j : arr) ++speakers[j["speaker"].get<std::string>()];
    json stats = {{"speakers", speakers}, {"lines", arr.size()}, {"scripts", scripts.size()}, {"skipped_calls", skipped_total},
                  {"english_fallback_differs_from_loc", fallback_mismatch}, {"loc_id_missing", missing_loc}};
    for (const Lang* lg : langs)
        stats["per_language"][lg->code] = {{"untranslated", untranslated[lg->code]}, {"recorded", recorded[lg->code]},
                                           {"longer_than_display_time", too_long[lg->code]}};
    fs::create_directories(out);
    std::ofstream(out / "dialogue.json") << json{{"tool", std::string("dialogue2json ") + kVersion},
        {"audio_layout", "voice/<kod języka>/<plik>.ogg|.opus|.wav, plik = klucz z „:” zamienionym na „_”"},
        {"stats", stats}, {"lines", arr}}.dump(2) << "\n";

    // ---- scenariusze CSV (UTF-8 z BOM, separator ;)
    if (!csv_dir.empty()) {
        fs::create_directories(csv_dir);
        for (const Lang* lg : langs) {
            std::ofstream c(csv_dir / (std::string("scenariusz_dubbingu_") + lg->code + ".csv"));
            c << "\xEF\xBB\xBF" << "lp;misja;klucz;rodzaj;postać;tekst;tekst_en;limit_s;szacunek_s;plik;nagrane\n";
            int lp = 0;
            for (const auto& j : arr) {
                const json& t = j["voice_text"][lg->code];
                const std::string txt = t.is_null() ? "[DO TŁUMACZENIA]" : t.get<std::string>();
                const json& en = j["voice_text"]["en"];
                std::ostringstream lim, est;
                if (j["kind"] == "message") lim << j["duration"].get<double>();
                if (j["speech_estimate_s"].contains(lg->code)) est << j["speech_estimate_s"][lg->code].get<double>();
                c << ++lp << ";" << j["mission"].get<std::string>() << ";" << j["key"].get<std::string>() << ";"
                  << (j["kind"] == "message" ? "komunikat" : "odprawa") << ";" << csv(j["speaker"].get<std::string>()) << ";" << csv(txt) << ";" << csv(en.is_null() ? "" : en.get<std::string>())
                  << ";" << lim.str() << ";" << est.str() << ";" << lg->code << "/" << audio_file(j["key"]) << ".ogg;"
                  << (j["audio"][lg->code].is_null() ? "nie" : "tak") << "\n";
            }
        }
    }
    std::cout << "dialogue.json: " << arr.size() << " kwestii (" << scripts.size() << " skryptów), pominiętych wywołań: " << skipped_total
              << ", angielski tekst w skrypcie ≠ .loc: " << fallback_mismatch << ", brak id w .loc: " << missing_loc << ", postaci: " << speakers.size() << "\n";
    for (const Lang* lg : langs)
        std::cout << "  " << lg->code << ": do tłumaczenia " << untranslated[lg->code] << ", nagranych " << recorded[lg->code]
                  << ", dłuższych niż czas wyświetlania (szacunek) " << too_long[lg->code] << "\n";
    return 0;
} catch (const std::exception& e) {
    std::cerr << "dialogue2json: błąd: " << e.what() << "\n";
    return 1;
}
