#include "launcher_core.hpp"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <stdexcept>

#include <csignal>
#include <poll.h>
#include <fcntl.h>
#include <sys/wait.h>
#include <unistd.h>

#include <json.hpp>

#include "openairfix/formats/gt_image.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace oa::launcher {

using json = nlohmann::json;

namespace {

std::string lower(std::string s) { for (char& c : s) if (c >= 'A' && c <= 'Z') c = char(c - 'A' + 'a'); return s; }

std::string trim(std::string s) {
    while (!s.empty() && (s.back() == '\r' || s.back() == '\n' || s.back() == ' ')) s.pop_back();
    size_t i = 0;
    while (i < s.size() && s[i] == ' ') ++i;
    return s.substr(i);
}

std::string which(const std::string& prog) {
    if (prog.empty()) return "";
    if (prog.find('/') != std::string::npos) return access(prog.c_str(), X_OK) == 0 ? prog : "";
    const char* path = std::getenv("PATH");
    std::istringstream is(std::string(path ? path : "/usr/local/bin:/usr/bin:/bin") + ":/usr/games");
    std::string d;
    while (std::getline(is, d, ':')) {
        fs::path c = fs::path(d) / prog;
        if (access(c.c_str(), X_OK) == 0) return c.string();
    }
    return "";
}

int count_files(const fs::path& dir, const std::string& ext) {
    std::error_code ec;
    int n = 0;
    if (!fs::is_directory(dir, ec)) return 0;
    for (const auto& e : fs::directory_iterator(dir, ec))
        if (e.is_regular_file() && lower(e.path().extension().string()) == ext) ++n;
    return n;
}

} // namespace

fs::path config_path() {
    const char* xdg = std::getenv("XDG_CONFIG_HOME");
    const char* home = std::getenv("HOME");
    fs::path base = xdg && *xdg ? fs::path(xdg) : fs::path(home ? home : ".") / ".config";
    return base / "openairfix" / "launcher.json";
}

// Wersja przenośna (AppImage, Linux/README.md): AppRun ustawia OA_PROJECT_DIR (projekt roboczy obok pliku AppImage)
// i OA_GODOT (Godot z obrazu). Katalog projektu z env ma pierwszeństwo przed zapisanym — folder z AppImage można
// przenieść; ilustracje szukane w projekcie, gdy zapisany katalog nie istnieje.
static void apply_env_overrides(Settings& s) {
    if (const char* p = std::getenv("OA_PROJECT_DIR"); p && *p) {
        s.project_dir = p;
        std::error_code ec;
        if (s.art_dir.empty() || !fs::is_directory(s.art_dir, ec)) s.art_dir = (fs::path(p) / "work" / "launcher_art").string();
    }
}

Settings load_settings(bool* existed) {
    Settings s;
    std::ifstream f(config_path());
    if (existed) *existed = bool(f);
    if (!f) { apply_env_overrides(s); return s; }
    try {
        json j = json::parse(f);
        auto get = [&](const char* k, auto& v) { if (j.contains(k)) j.at(k).get_to(v); };
        get("game_dir", s.game_dir); get("project_dir", s.project_dir); get("language", s.language);
        get("engine", s.engine); get("resolution", s.resolution); get("window_mode", s.window_mode);
        get("vsync", s.vsync); get("shadows", s.shadows); get("lightmaps", s.lightmaps); get("trails", s.trails);
        get("gamma", s.gamma); get("view_distance", s.view_distance);
        get("godot", s.godot); get("art_dir", s.art_dir);
        get("game_logo", s.game_logo); get("voice_language", s.voice_language); get("subtitles", s.subtitles);
        get("mission", s.mission);
    } catch (...) {
    }
    // dawne wartości (do Etapu 277): „openairfix” = obecna Classic, „oryginal” (Wine) usunięty
    if (s.engine != "classic" && s.engine != "rozszerzona") s.engine = "classic";
    apply_env_overrides(s);
    return s;
}

bool save_settings(const Settings& s, std::string* error) {
    json j = {{"game_dir", s.game_dir}, {"project_dir", s.project_dir}, {"language", s.language}, {"engine", s.engine},
              {"resolution", s.resolution}, {"window_mode", s.window_mode}, {"vsync", s.vsync}, {"shadows", s.shadows},
              {"lightmaps", s.lightmaps}, {"trails", s.trails}, {"gamma", s.gamma}, {"view_distance", s.view_distance},
              {"godot", s.godot}, {"art_dir", s.art_dir},
              {"game_logo", s.game_logo}, {"voice_language", s.voice_language}, {"subtitles", s.subtitles},
              {"mission", s.mission}};
    std::error_code ec;
    fs::create_directories(config_path().parent_path(), ec);
    std::ofstream f(config_path(), std::ios::trunc);
    if (!f) { if (error) *error = "nie można zapisać " + config_path().string(); return false; }
    f << j.dump(2) << "\n";
    return true;
}

void import_game_defaults(Settings& s) {
    const fs::path g(s.game_dir);
    std::ifstream sys(g / "system.ini");
    std::string l;
    while (std::getline(sys, l)) {
        l = trim(l);
        if (l.rfind("current_language=", 0) == 0) s.language = l.substr(17);
    }
    std::ifstream user(g / "user.ini");
    while (std::getline(user, l)) {
        std::istringstream is(trim(l));
        std::string cmd, key, val;
        is >> cmd >> key;
        std::getline(is, val);
        val = trim(val);
        if (val.size() >= 2 && val.front() == '"') val = val.substr(1, val.size() - 2);
        if (cmd != "sets") continue;
        if (key == "screen_gamma") s.gamma = std::atoi(val.c_str());
        else if (key == "view_distance") s.view_distance = std::atoi(val.c_str());
        else if (key == "option_actorshadows") s.shadows = val == "true";
        else if (key == "option_lightmaps") s.lightmaps = val == "true";
        else if (key == "option_vaportrail") s.trails = val == "true";
        else if (key == "screen_sync") s.vsync = val == "true";
    }
}

std::string GameInfo::summary() const {
    if (!exe) return "nie znaleziono Dogfighter.exe";
    std::ostringstream os;
    os << "Dogfighter.exe" << (resource ? ", Resource.up" : "") << " i " << languages.size()
       << (languages.size() == 1 ? " pakiet językowy" : languages.size() < 5 ? " pakiety językowe" : " pakietów językowych");
    return os.str();
}

GameInfo detect_game(const fs::path& dir) {
    GameInfo gi;
    std::error_code ec;
    if (!fs::is_directory(dir, ec)) return gi;
    static const std::map<std::string, std::string> names = {
        {"english", "English"}, {"polski", "Polski"}, {"german", "Deutsch"}, {"french", "Français"}, {"italian", "Italiano"}};
    for (const auto& e : fs::directory_iterator(dir, ec)) {
        const std::string n = lower(e.path().filename().string());
        if (n == "dogfighter.exe") gi.exe = true;
        else if (n == "resource.up") gi.resource = true;
        else if (e.path().extension() == ".up" || lower(e.path().extension().string()) == ".up") {
            const std::string stem = lower(e.path().stem().string());
            auto it = names.find(stem);
            gi.languages.push_back(it != names.end() ? it->second : e.path().stem().string());
        }
    }
    std::sort(gi.languages.begin(), gi.languages.end());
    return gi;
}

RgbaPixels extract_game_logo(const Settings& s) {
    RgbaPixels out;
    try {
        const auto pk = oa::formats::PackageSet::open_game_dir(s.game_dir, s.language);
        // górny pas menu 640×256 z trzech kafli (256 + 256 + 128)
        const int RW = 640, RH = 256;
        std::vector<unsigned char> band(size_t(RW) * RH * 4, 0);
        int x0 = 0;
        for (int i = 1; i <= 3; ++i) {
            const auto data = pk.read("Graphics\\Frontend\\MainMenu\\mainmenu" + std::to_string(i) + ".gti");
            if (!data) return out;
            const auto img = oa::formats::gti_decode(*data);
            for (uint32_t y = 0; y < img.height && y < uint32_t(RH); ++y)
                for (uint32_t x = 0; x < img.width && x0 + int(x) < RW; ++x)
                    std::memcpy(&band[(size_t(y) * RW + x0 + x) * 4], &img.rgba[(size_t(y) * img.width + x) * 4], 4);
            x0 += int(img.width);
        }
        // wycinek ze skrzydlatym logo i klucz na żółtej tapecie (cień → półprzezroczysta czerń)
        const int cx = 96, cy = 8, cw = 452, ch = 112;
        out.w = cw; out.h = ch;
        out.rgba.resize(size_t(cw) * ch * 4);
        auto ss = [](float e0, float e1, float x) { float t = std::clamp((x - e0) / (e1 - e0), 0.f, 1.f); return t * t * (3 - 2 * t); };
        for (int y = 0; y < ch; ++y)
            for (int x = 0; x < cw; ++x) {
                const unsigned char* p = &band[(size_t(cy + y) * RW + cx + x) * 4];
                float r = p[0] / 255.f, g = p[1] / 255.f, b = p[2] / 255.f;
                const float mx = std::max({r, g, b}), mn = std::min({r, g, b}), d = mx - mn;
                float hue = 0;
                if (d > 1e-5f) {
                    if (mx == r) hue = 60 * std::fmod((g - b) / d, 6.f);
                    else if (mx == g) hue = 60 * ((b - r) / d + 2);
                    else hue = 60 * ((r - g) / d + 4);
                    if (hue < 0) hue += 360;
                }
                const float sat = mx > 0 ? d / mx : 0, val = mx;
                const float hd = std::min(std::fabs(hue - 48), 360 - std::fabs(hue - 48));
                const float yellow = (1 - ss(14, 30, hd)) * ss(0.30f, 0.50f, sat);
                const float wall = yellow * ss(0.25f, 0.40f, val);            // jasna tapeta → przezroczysta
                const float shadow = yellow * (1 - ss(0.25f, 0.40f, val));    // ciemna tapeta (cień) → czerń
                unsigned char* o = &out.rgba[(size_t(y) * cw + x) * 4];
                float a = 1 - wall;
                if (shadow > 0.f) { const float k = 1 - shadow; r *= k; g *= k; b *= k; a = std::max(a * (1 - shadow), shadow * 0.55f * (1 - val / 0.4f)); }
                if (wall > 0.f) { const float m = std::min(r, g); r = g = m; }  // bez żółtej obwódki
                o[0] = (unsigned char)std::lround(std::clamp(r, 0.f, 1.f) * 255);
                o[1] = (unsigned char)std::lround(std::clamp(g, 0.f, 1.f) * 255);
                o[2] = (unsigned char)std::lround(std::clamp(b, 0.f, 1.f) * 255);
                o[3] = (unsigned char)std::lround(std::clamp(a, 0.f, 1.f) * 255);
            }
    } catch (...) {
        out = {};
    }
    return out;
}

std::vector<VoicePack> find_voice_packs(const fs::path& project) {
    std::vector<VoicePack> v;
    std::error_code ec;
    const fs::path root = project / "godot" / "voice";
    if (!fs::is_directory(root, ec)) return v;
    for (const auto& d : fs::directory_iterator(root, ec)) {
        if (!d.is_directory()) continue;
        VoicePack p{d.path().filename().string(), 0};
        for (const auto& f : fs::directory_iterator(d.path(), ec)) {
            const std::string e = lower(f.path().extension().string());
            if (e == ".ogg" || e == ".opus" || e == ".wav") ++p.files;
        }
        if (p.files) v.push_back(p);
    }
    std::sort(v.begin(), v.end(), [](const VoicePack& a, const VoicePack& b) { return a.code < b.code; });
    return v;
}

AssetCounts count_assets(const fs::path& project) {
    AssetCounts c;
    const fs::path conv = project / "godot" / "converted";
    for (const char* d : {"aircrafts", "static", "dynamic", "units"}) c.models += count_files(conv / d, ".glb");
    c.houses = count_files(conv / "worlds", ".glb");
    c.levels = count_files(conv / "levels", ".tscn") + count_files(conv / "levels_user", ".tscn");
    for (const char* d : {"levels", "levels_user"}) {
        std::ifstream f(conv / d / "levels_summary.json");
        if (!f) continue;
        try {
            json j = json::parse(f);
            std::ostringstream os;
            os << "level2godot — " << d << ": " << j["levels"].size() << " poziomów, błędów: " << j.value("failed", 0);
            c.log.push_back(os.str());
        } catch (...) {
        }
    }
    std::ostringstream os;
    os << "godot/converted: " << c.models << " modeli, " << c.houses << " domów, " << c.levels << " scen poziomów";
    c.log.insert(c.log.begin(), os.str());
    return c;
}

std::string detect_godot(const Settings& s) {
    if (!s.godot.empty()) {
        if (auto w = which(s.godot); !w.empty()) return w;
    }
    if (const char* g = std::getenv("OA_GODOT"); g && *g) return which(g);   // wersja przenośna (AppImage)
    for (const char* n : {"godot", "godot4"}) if (auto w = which(n); !w.empty()) return w;
    const char* known = "/media/precell/Inne/Projekty AI/SpaceGame-Godot/Godot_v4.7.2-stable_linux.x86_64";
    return access(known, X_OK) == 0 ? known : "";
}

namespace {

void spawn(const std::vector<std::string>& argv, const fs::path& cwd, const std::vector<std::pair<std::string, std::string>>& env) {
    pid_t pid = fork();
    if (pid < 0) throw std::runtime_error("fork() nie powiodło się");
    if (pid == 0) {
        setsid();
        if (fork() != 0) _exit(0);   // podwójny fork: proces gry nie jest dzieckiem launchera
        int dn = open("/dev/null", O_RDWR);
        dup2(dn, 0); dup2(dn, 1); dup2(dn, 2);
        if (!cwd.empty() && chdir(cwd.c_str()) != 0) _exit(126);
        for (const auto& [k, v] : env) setenv(k.c_str(), v.c_str(), 1);
        std::vector<char*> a;
        for (const auto& x : argv) a.push_back(const_cast<char*>(x.c_str()));
        a.push_back(nullptr);
        execvp(a[0], a.data());
        _exit(127);
    }
    int st;
    waitpid(pid, &st, 0);
}

} // namespace

std::string launch(const Settings& s) {
    const std::string godot = detect_godot(s);
    if (godot.empty()) throw std::runtime_error("nie znaleziono Godota");
    if (const std::string why = check_godot_project(s); !why.empty()) throw std::runtime_error(why);
    // Prototyp misji (docs/PROTOTYPE.md): skrypt misji czytany wprost z Resource.up gracza.
    std::vector<std::string> cmd = {godot, "--path", game_project(s).string()};
    if (s.window_mode == 0) cmd.push_back("--fullscreen");
    else { cmd.push_back("--resolution"); cmd.push_back(s.resolution); }
    // tryb okna i rozdzielczość także dla skryptów gry (po „--”): Rozszerzona stawia je przed ustawieniem zapisanym
    // w grze (OaDisplay._launcher_overrides); 0 — pełny ekran, 1 — okno, 2 — okno bez ramki (pełny ekran bez ramki)
    static const char* kModes[] = {"pelny", "okno", "bez_ramki"};
    const std::vector<std::string> view = {std::string("--okno=") + kModes[std::clamp(s.window_mode, 0, 2)],
                                           "--rozdzielczosc=" + s.resolution};
    // pusta misja = cała gra: menu główne, piloci, kampania (scenes/frontend.tscn, Etap 55); inaczej jedna misja
    if (s.mission.empty()) {
        cmd.insert(cmd.end(), {"res://scenes/frontend.tscn", "--", "--language=" + s.language, "--game=" + s.game_dir});
        cmd.insert(cmd.end(), view.begin(), view.end());
        spawn(cmd, {}, {});
        return "Uruchomiono " + engine_title(s.engine) + ": kampania";
    }
    cmd.insert(cmd.end(), {"res://scenes/mission.tscn", "--", "--mission=" + s.mission, "--language=" + s.language,
                           "--game=" + s.game_dir});
    cmd.insert(cmd.end(), view.begin(), view.end());
    spawn(cmd, {}, {});
    return "Uruchomiono " + engine_title(s.engine) + ": " + mission_title(s.mission);
}

fs::path game_project(const Settings& s) {
    const fs::path p(s.project_dir);
    return s.engine == "rozszerzona" ? p / "godot" : p / "classic" / "godot";
}

std::string engine_title(const std::string& engine) {
    return engine == "rozszerzona" ? "OpenAirfix Rozszerzona" : "OpenAirfix Classic 1.0";
}

std::string check_godot_project(const Settings& s) {
    const fs::path g = game_project(s);
    if (s.project_dir.empty() || !fs::exists(g / "project.godot"))
        return "brak projektu gry " + engine_title(s.engine) + " (" + g.string() + ")";
    bool ext = false;
    std::error_code ec;
    for (auto& e : fs::directory_iterator(g / "bin", ec))
        if (e.path().filename().string().rfind("libopenairfix", 0) == 0) ext = true;
    if (!ext) return "brak GDExtension w godot/bin (zbuduj: docs/PROTOTYPE.md)";
    if (!fs::exists(g / "converted" / "levels"))
        return "brak skonwertowanych poziomów — uruchom Konwertuj w Narzędziach";
    return {};
}

std::vector<std::string> list_missions(const Settings& s) {
    std::vector<std::pair<std::pair<int, int>, std::string>> found;
    try {
        const auto pk = oa::formats::PackageSet::open_game_dir(s.game_dir);
        for (const auto& a : pk.archives())
            for (const auto& e : a->entries()) {
                const std::string p = lower(e.path);
                const std::string pre = "game\\missions\\";
                if (p.rfind(pre, 0) != 0 || p.size() < pre.size() + 5 || p.substr(p.size() - 4) != ".afs") continue;
                std::string name = e.path.substr(pre.size(), e.path.size() - pre.size() - 4);
                const std::string ln = lower(name);
                if (name.find('\\') != std::string::npos || ln.find("_setup") != std::string::npos || ln == "multiplayer")
                    continue;
                const bool axis = ln.rfind("axis", 0) == 0;
                int num = 0;
                for (char c : ln) if (c >= '0' && c <= '9') num = num * 10 + (c - '0');
                found.push_back({{axis ? 1 : 0, num}, name});
            }
    } catch (...) {
    }
    std::sort(found.begin(), found.end());
    std::vector<std::string> out;
    for (auto& f : found)
        if (out.empty() || out.back() != f.second) out.push_back(f.second);
    return out;
}

std::string mission_title(const std::string& m) {
    const std::string l = lower(m);
    int num = 0;
    for (char c : l) if (c >= '0' && c <= '9') num = num * 10 + (c - '0');
    if (l.rfind("allied", 0) == 0) return "Alianci — misja " + std::to_string(num);
    if (l.rfind("axis", 0) == 0) return "Oś — misja " + std::to_string(num);
    return m;
}

// ---------------------------------------------------------------- konwersja

std::string find_tool(const std::string& name, const fs::path& exe_dir_in, const fs::path& project) {
    std::error_code ec;
    fs::path exe_dir = exe_dir_in;
    if (exe_dir.filename().empty()) exe_dir = exe_dir.parent_path();
    const std::vector<fs::path> cands = {exe_dir / name, exe_dir.parent_path().parent_path() / "tools" / name / name,
                                         project / "build" / "tools" / name / name, project / "work" / "bin" / name};
    for (const auto& c : cands)
        if (fs::is_regular_file(c, ec) && access(c.c_str(), X_OK) == 0) return c.string();
    return which(name);
}

// Skrypty pomocnicze (tools/*.sh): obok launchera (share/openairfix/tools w AppImage), w projekcie.
std::string find_script(const std::string& name, const fs::path& exe_dir, const fs::path& project) {
    std::error_code ec;
    for (const fs::path& c : {exe_dir / ".." / "share" / "openairfix" / "tools" / name, project / "tools" / name})
        if (fs::is_regular_file(c, ec)) return fs::weakly_canonical(c, ec).string();
    return "";
}

Conversion::~Conversion() {
    cancel();
    if (th_.joinable()) th_.join();
}

std::vector<std::string> Conversion::start(const Settings& s, const fs::path& exe_dir) {
    if (running_) return {};
    if (th_.joinable()) th_.join();
    const fs::path pr(s.project_dir), conv = pr / "godot" / "converted";
    const std::string ccf = find_tool("ccf2gltf", exe_dir, pr), gti = find_tool("gti2png", exe_dir, pr),
                      lvl = find_tool("level2godot", exe_dir, pr), txt = find_tool("text2json", exe_dir, pr),
                      dlg = find_tool("dialogue2json", exe_dir, pr);
    std::vector<std::string> missing;
    if (ccf.empty()) missing.push_back("ccf2gltf");
    if (gti.empty()) missing.push_back("gti2png");
    if (lvl.empty()) missing.push_back("level2godot");
    if (txt.empty()) missing.push_back("text2json");
    if (dlg.empty()) missing.push_back("dialogue2json");
    if (!missing.empty()) return missing;
    if (!detect_game(s.game_dir).exe) return {"gra (Dogfighter.exe w " + s.game_dir + ")"};
    const std::string g = s.game_dir;
    jobs_.clear();
    auto add = [&](Group gr, std::string t, std::vector<std::string> a) { jobs_.push_back({gr, std::move(t), std::move(a)}); };
    struct Cat { const char* arch; const char* dir; const char* title; };
    for (const Cat& c : {Cat{"Game\\Objects\\AirCrafts", "aircrafts", "samoloty"}, Cat{"Game\\Objects\\Static", "static", "meble i przedmioty"},
                         Cat{"Game\\Objects\\Dynamic", "dynamic", "obiekty dynamiczne"}, Cat{"Game\\Objects\\Units", "units", "jednostki"}})
        add(Group::Models, std::string("Modele: ") + c.title, {ccf, "--game", g, "--batch", c.arch, "--out-dir", (conv / c.dir).string()});
    // Etap 259 (R103): plan „destroyed” (AfVehicle +0x3d8) pokazywany w drugiej fazie ginięcia sterowca i lotniskowca
    // (GroundUnit 0x1000b5b7, WaterUnit 0x10004279) — osobny GLB z korzeniem „destroyed” (ccf2gltf 0.7.4 --root)
    for (const char* t : {"AuGrafZeppelin", "WuEnterprise"})
        add(Group::Models, std::string("Modele: ") + t + " (zniszczony)",
            {ccf, "--game", g, "--object", std::string("Game\\Objects\\Units\\") + t + ".object", "--root", "destroyed",
             "-o", (conv / "units" / (std::string(t) + "_destroyed.glb")).string()});
    add(Group::Houses, "Domy: misje", {ccf, "--game", g, "--batch", "Game\\Worlds", "--out-dir", (conv / "worlds").string()});
    // Etap 262 (wersja przenośna): dane, których port używa, a których konwersja dotąd nie tworzyła (LAUNCHER.md „Dalej”)
    add(Group::Houses, "Domy: edytor (kolory z pliku)",
        {ccf, "--game", g, "--batch", "Game\\Worlds", "--out-dir", (conv / "worlds_editor").string(), "--file-colors"});
    for (const char* b : {"sky", "night", "sunset", "apocalypse"})
        add(Group::Houses, std::string("Tła: ") + b,
            {ccf, "--game", g, "--ccf", std::string("Graphics\\Backdrops\\") + b + ".ccf", "--textures", "Graphics\\Backdrops\\textures",
             "--texture-path-before", "Graphics\\Textures", "--frame", "scene", "-o", (conv / "backdrops" / (std::string(b) + ".glb")).string()});
    for (const auto& [dir, file] : std::vector<std::pair<std::string, std::string>>{
             {"Abomb", "abomb"}, {"Debris", "debris"}, {"Ricochet", "Ricochet"}, {"Shards", "Shards"}})
        add(Group::Models, "Efekty: " + dir,
            {ccf, "--game", g, "--ccf", "Graphics\\Effects\\Objects\\" + dir + "\\" + file + ".ccf", "--textures",
             "Graphics\\Effects\\Textures", "--frame", "scene", "-o", (conv / "effects" / (dir + ".glb")).string()});
    add(Group::Houses, "Domy: mapy dogfight", {ccf, "--game", g, "--batch", "Game\\Worlds\\Dogfights", "--out-dir", (conv / "worlds").string()});
    // Etap 262b: dwie konwencje katalogu samolotów — poziomy (level2godot: nazwa katalogu gry małymi literami) wskazują
    // converted/aircrafts/, skrypty (mission_game, paintroom, gui_player_settings, skins) — converted/aircraft/ [kod]
    add(Group::Models, "Modele: samoloty (dla skryptów)",
        {ccf, "--game", g, "--batch", "Game\\Objects\\AirCrafts", "--out-dir", (conv / "aircraft").string()});
    add(Group::Houses, "Domy: mapy dogfight, edytor (kolory z pliku)",
        {ccf, "--game", g, "--batch", "Game\\Worlds\\Dogfights", "--out-dir", (conv / "worlds_editor").string(), "--file-colors"});
    add(Group::Textures, "Tekstury", {gti, "--game", g, "--batch", ".", "--recursive", "--language", s.language,
                                      "--out-dir", (pr / "work" / "textures").string()});
    add(Group::Textures, "Teksty i odprawy", {txt, "--game", g, "--language", s.language, "--out-dir", (conv / "texts").string()});
    add(Group::Textures, "Kwestie i scenariusz dubbingu", {dlg, "--game", g, "--out-dir", (conv / "texts").string(),
                                                          "--csv-dir", (pr / "work" / "dubbing").string(),
                                                          "--voice-dir", (pr / "godot" / "voice").string()});
    add(Group::Levels, "Poziomy: misje", {lvl, "--game", g, "--godot", (pr / "godot").string(), "--batch", "Game\\Missions\\Levels",
                                          "--out-dir", (conv / "levels").string()});
    add(Group::Levels, "Poziomy: zapisy edytora", {lvl, "--game", g, "--godot", (pr / "godot").string(), "--batch", "User\\Save\\Levels",
                                                   "--out-dir", (conv / "levels_user").string()});
    if (const std::string sk = find_script("convert_skins.sh", exe_dir, pr); !sk.empty())
        add(Group::Textures, "Kamuflaże samolotów",
            {"/bin/bash", "-c", "cd \"$1\" && exec /bin/bash \"$2\" \"$3\" \"$4\"", "_", pr.string(), sk, g, gti});
    if (const std::string godot = detect_godot(s); !godot.empty()) {
        // import najpierw: dopiero on zapisuje .godot/extension_list.cfg, bez którego skrypt nie widzi klas GDExtension
        add(Group::Levels, "Import zasobów Godota", {godot, "--headless", "--path", (pr / "godot").string(), "--import"});
        add(Group::Levels, "Kolizje i portale światów",
            {godot, "--headless", "--path", (pr / "godot").string(), "-s", "res://tools/export_world_collision.gd", "--", "--game=" + g});
    }
    {
        std::lock_guard<std::mutex> lk(m_);
        lines_.clear();
        total_lines_ = 0;
    }
    cancel_ = false;
    finished_ = false;
    running_ = true;
    th_ = std::thread([this] { run(); });
    return {};
}

void Conversion::cancel() {
    cancel_ = true;
    const int p = pid_;
    if (p > 0) kill(p, SIGTERM);
}

void Conversion::add_line(std::string l) {
    while (!l.empty() && (l.back() == '\r' || l.back() == '\n')) l.pop_back();
    if (l.empty()) return;
    std::lock_guard<std::mutex> lk(m_);
    lines_.push_back(std::move(l));
    ++total_lines_;
    while (lines_.size() > 400) lines_.pop_front();
}

void Conversion::run() {
    for (size_t i = 0; i < jobs_.size(); ++i) {
        {
            std::lock_guard<std::mutex> lk(m_);
            if (cancel_) { for (size_t k = i; k < jobs_.size(); ++k) jobs_[k].state = JobState::Cancelled; break; }
            jobs_[i].state = JobState::Running;
        }
        add_line("» " + jobs_[i].title);
        int pfd[2];
        if (pipe(pfd) != 0) { std::lock_guard<std::mutex> lk(m_); jobs_[i].state = JobState::Failed; continue; }
        const std::vector<std::string> argv = jobs_[i].argv;
        pid_t pid = fork();
        if (pid == 0) {
            dup2(pfd[1], 1); dup2(pfd[1], 2);
            close(pfd[0]); close(pfd[1]);
            int dn = open("/dev/null", O_RDONLY); dup2(dn, 0);
            std::vector<char*> a;
            for (const auto& x : argv) a.push_back(const_cast<char*>(x.c_str()));
            a.push_back(nullptr);
            execv(a[0], a.data());
            std::fprintf(stderr, "nie można uruchomić %s\n", a[0]);
            _exit(127);
        }
        close(pfd[1]);
        pid_ = pid;
        std::string buf;
        char tmp[4096];
        ssize_t n;
        while ((n = read(pfd[0], tmp, sizeof tmp)) > 0) {
            buf.append(tmp, size_t(n));
            size_t nl;
            while ((nl = buf.find('\n')) != std::string::npos) { add_line(buf.substr(0, nl)); buf.erase(0, nl + 1); }
        }
        if (!buf.empty()) add_line(buf);
        close(pfd[0]);
        int st = 0;
        waitpid(pid, &st, 0);
        pid_ = -1;
        const bool ok = WIFEXITED(st) && WEXITSTATUS(st) == 0;
        {
            std::lock_guard<std::mutex> lk(m_);
            jobs_[i].state = cancel_ ? JobState::Cancelled : ok ? JobState::Ok : JobState::Failed;
        }
        if (!ok && !cancel_) add_line("× " + jobs_[i].title + ": kod " + std::to_string(WIFEXITED(st) ? WEXITSTATUS(st) : -1));
    }
    add_line(cancel_ ? "Przerwano." : "Zakończono.");
    finished_ = true;
    running_ = false;
}

Conversion::Snapshot Conversion::snapshot() {
    std::lock_guard<std::mutex> lk(m_);
    Snapshot s;
    s.jobs = jobs_;
    s.lines.assign(lines_.begin(), lines_.end());
    s.total_lines = total_lines_;
    s.running = running_;
    s.finished = finished_;
    for (const auto& j : jobs_) if (j.state == JobState::Failed) ++s.failed;
    return s;
}

float Conversion::group_progress(const std::vector<Job>& jobs, Group g, JobState* worst) {
    int n = 0, done = 0;
    JobState w = JobState::Ok;
    bool any = false, pending = false;
    for (const auto& j : jobs) {
        if (j.group != g) continue;
        ++n;
        any = true;
        if (j.state == JobState::Ok) ++done;
        if (j.state == JobState::Failed) w = JobState::Failed;
        else if (j.state == JobState::Running && w != JobState::Failed) w = JobState::Running;
        else if (j.state == JobState::Cancelled && w == JobState::Ok) w = JobState::Cancelled;
        else if (j.state == JobState::Pending) pending = true;
    }
    if (!any) return -1;
    if (w == JobState::Ok && pending) w = JobState::Pending;
    if (worst) *worst = w;
    return float(done) / float(n);
}

} // namespace oa::launcher
