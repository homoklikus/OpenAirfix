// oa_test_mcp — serwer MCP (stdio, JSON-RPC 2.0) do testowania oryginalnej gry Airfix Dogfighter
// uruchomionej w Wine oraz do porównywania jej obrazu z konwersją OpenAirfix renderowaną w Godocie.
//
// Zasady: gra domyślnie działa na KOPII ROBOCZEJ (work/gra_kopia) — oryginalna instalacja nie jest
// modyfikowana. Serwer nie wczytuje kodu gry ani jej pamięci; to testy czarnej skrzynki (obraz + wejście).
// Zależności w czasie działania (na komputerze z grą): wine, xdotool, import (ImageMagick) lub spectacle,
// opcjonalnie rsync i Godot 4.

#include <algorithm>
#include <array>
#include <ctime>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <unordered_map>
#include <climits>
#include <optional>
#include <regex>
#include <set>
#include <sstream>
#include <string>
#include <thread>
#include <atomic>
#include <mutex>
#include <vector>

#include <fcntl.h>
#include <poll.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>

#include <json.hpp>

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include <stb_image.h>
#include <stb_image_write.h>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr const char* kName = "openairfix-test";
constexpr const char* kVersion = "0.5.0";

// ---------------------------------------------------------------- konfiguracja

struct Config {
    fs::path project;                 // katalog OpenAirfix
    fs::path game = "/media/precell/Gry_Programy/Games/Airfix Dogfighter";
    fs::path copy;                    // kopia robocza gry (domyślnie <project>/work/gra_kopia)
    fs::path results;                 // <project>/work/test_mcp
    std::string launch = "wine";      // wine | lutris
    std::string lutris_id;            // dla launch=lutris (gra oryginalna!)
    std::string wine;                 // pusty = wykryj
    std::string wine_debug = "-all,err+all";
    std::string dll_overrides;
    bool virtual_desktop = true;
    int width = 1024, height = 768;
    std::string language;             // pusty = bez zmian
    std::string godot;                // pusty = wykryj
    std::vector<std::string> capture = {"import", "spectacle"};
    std::vector<std::string> window_names = {"OpenAirfix - Wine desktop", "OpenAirfix", "Dogfighter", "Airfix"};
    int max_image_width = 1280;
};

Config g_cfg;
fs::path g_config_path;

void log_err(const std::string& s) { std::cerr << "[oa_test_mcp] " << s << std::endl; }

std::string now_stamp() {
    auto t = std::time(nullptr);
    char b[32];
    std::strftime(b, sizeof b, "%Y%m%d_%H%M%S", std::localtime(&t));
    return b;
}

void load_config() {
    if (!g_config_path.empty() && fs::exists(g_config_path)) {
        json j = json::parse(std::ifstream(g_config_path), nullptr, true, true);
        auto s = [&](const char* k, auto& v) { if (j.contains(k)) j.at(k).get_to(v); };
        std::string p;
        if (j.contains("project")) g_cfg.project = j["project"].get<std::string>();
        if (j.contains("game")) g_cfg.game = j["game"].get<std::string>();
        if (j.contains("copy")) g_cfg.copy = j["copy"].get<std::string>();
        if (j.contains("results")) g_cfg.results = j["results"].get<std::string>();
        s("launch", g_cfg.launch); s("lutris_id", g_cfg.lutris_id); s("wine", g_cfg.wine);
        s("wine_debug", g_cfg.wine_debug); s("dll_overrides", g_cfg.dll_overrides);
        s("virtual_desktop", g_cfg.virtual_desktop); s("width", g_cfg.width); s("height", g_cfg.height);
        s("language", g_cfg.language); s("godot", g_cfg.godot); s("capture", g_cfg.capture);
        s("window_names", g_cfg.window_names); s("max_image_width", g_cfg.max_image_width);
    }
    if (g_cfg.copy.empty()) g_cfg.copy = g_cfg.project / "work" / "gra_kopia";
    if (g_cfg.results.empty()) g_cfg.results = g_cfg.project / "work" / "test_mcp";
    for (const char* d : {"zrzuty", "logi", "render", "porownania"}) fs::create_directories(g_cfg.results / d);
}

// ---------------------------------------------------------------- środowisko sesji graficznej

std::vector<std::string> g_env_from_session;

// Serwer startuje z aplikacji desktopowej — może nie mieć DISPLAY. Bierzemy zmienne z procesu sesji.
void adopt_session_env() {
    static const std::set<std::string> keys = {"DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY", "XDG_RUNTIME_DIR",
        "DBUS_SESSION_BUS_ADDRESS", "XDG_SESSION_TYPE", "XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP",
        "DESKTOP_SESSION", "KDE_FULL_SESSION"};
    static const std::set<std::string> procs = {"kwin_wayland", "kwin_x11", "plasmashell", "gnome-shell",
        "ksmserver", "Xwayland", "xfce4-session", "cinnamon", "mutter"};
    const uid_t me = getuid();
    for (const auto& e : fs::directory_iterator("/proc")) {
        const std::string pid = e.path().filename().string();
        if (pid.empty() || !std::all_of(pid.begin(), pid.end(), ::isdigit)) continue;
        struct stat st{};
        if (stat(e.path().c_str(), &st) != 0 || st.st_uid != me) continue;
        std::string comm;
        std::getline(std::ifstream(e.path() / "comm"), comm);
        if (!procs.count(comm)) continue;
        std::ifstream f(e.path() / "environ", std::ios::binary);
        std::string blob((std::istreambuf_iterator<char>(f)), {});
        std::istringstream is(blob);
        std::string kv;
        bool got = false;
        while (std::getline(is, kv, '\0')) {
            auto eq = kv.find('=');
            if (eq == std::string::npos) continue;
            const std::string k = kv.substr(0, eq);
            if (!keys.count(k) || getenv(k.c_str())) continue;
            setenv(k.c_str(), kv.c_str() + eq + 1, 1);
            g_env_from_session.push_back(k);
            got = true;
        }
        if (got && getenv("DISPLAY")) break;
    }
}

// ---------------------------------------------------------------- procesy

struct RunResult { int code = -1; std::string out; bool timed_out = false; };

RunResult run(const std::vector<std::string>& argv, double timeout_s = 20, const fs::path& cwd = {},
              const std::vector<std::pair<std::string, std::string>>& env = {}) {
    RunResult r;
    int pfd[2];
    if (pipe(pfd) != 0) { r.out = "pipe() nie powiodło się"; return r; }
    pid_t pid = fork();
    if (pid == 0) {
        dup2(pfd[1], 1); dup2(pfd[1], 2);
        close(pfd[0]); close(pfd[1]);
        int dn = open("/dev/null", O_RDONLY); dup2(dn, 0);
        if (!cwd.empty() && chdir(cwd.c_str()) != 0) _exit(126);
        for (const auto& [k, v] : env) setenv(k.c_str(), v.c_str(), 1);
        std::vector<char*> a;
        for (const auto& s : argv) a.push_back(const_cast<char*>(s.c_str()));
        a.push_back(nullptr);
        execvp(a[0], a.data());
        std::fprintf(stderr, "exec %s: %s\n", a[0], std::strerror(errno));
        _exit(127);
    }
    close(pfd[1]);
    const auto t0 = std::chrono::steady_clock::now();
    char buf[4096];
    for (;;) {
        pollfd p{pfd[0], POLLIN, 0};
        int pr = poll(&p, 1, 100);
        if (pr > 0) {
            ssize_t n = read(pfd[0], buf, sizeof buf);
            if (n > 0) { if (r.out.size() < 200000) r.out.append(buf, size_t(n)); continue; }
            if (n == 0) break;
        }
        if (std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() > timeout_s) {
            kill(pid, SIGKILL); r.timed_out = true; break;
        }
    }
    close(pfd[0]);
    int st = 0;
    waitpid(pid, &st, 0);
    r.code = WIFEXITED(st) ? WEXITSTATUS(st) : -1;
    return r;
}

std::string which(const std::string& prog) {
    if (prog.find('/') != std::string::npos) return fs::exists(prog) ? prog : "";
    const char* path = getenv("PATH");
    std::string p = path ? path : "/usr/local/bin:/usr/bin:/bin";
    p += ":/usr/games";
    std::istringstream is(p);
    std::string d;
    while (std::getline(is, d, ':')) {
        fs::path c = fs::path(d) / prog;
        if (access(c.c_str(), X_OK) == 0) return c.string();
    }
    return "";
}

pid_t g_game_pid = -1;   // proces uruchomiony przez serwer (wine/lutris)
fs::path g_game_log;

pid_t spawn_detached(const std::vector<std::string>& argv, const fs::path& cwd,
                     const std::vector<std::pair<std::string, std::string>>& env, const fs::path& log) {
    pid_t pid = fork();
    if (pid == 0) {
        setsid();
        int fd = open(log.c_str(), O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (fd >= 0) { dup2(fd, 1); dup2(fd, 2); close(fd); }
        int dn = open("/dev/null", O_RDONLY); dup2(dn, 0);
        if (!cwd.empty() && chdir(cwd.c_str()) != 0) _exit(126);
        for (const auto& [k, v] : env) setenv(k.c_str(), v.c_str(), 1);
        std::vector<char*> a;
        for (const auto& s : argv) a.push_back(const_cast<char*>(s.c_str()));
        a.push_back(nullptr);
        execvp(a[0], a.data());
        _exit(127);
    }
    return pid;
}

bool pid_alive(pid_t p) {
    if (p <= 0) return false;
    int st;
    pid_t w = waitpid(p, &st, WNOHANG);
    if (w == p) return false;
    return kill(p, 0) == 0;
}

void sleep_s(double s) { if (s > 0) std::this_thread::sleep_for(std::chrono::milliseconds(int(s * 1000))); }

// ---------------------------------------------------------------- wykrywanie narzędzi

// Czy prefiks Wine (katalog z system.reg) jest 32-bitowy („#arch=win32”). Taki prefiks obsługuje tylko Wine
// w starym układzie WoW64 (osobne bin/wine i bin/wine64); nowy WoW64 (np. wine-staging 11) zgłasza
// „is a 32-bit installation, it cannot support 64-bit applications”.
bool prefix_is_win32(const fs::path& prefix) {
    std::ifstream f(prefix / "system.reg");
    std::string line;
    for (int i = 0; i < 20 && std::getline(f, line); ++i)
        if (line.rfind("#arch=win32", 0) == 0) return true;
    return false;
}

std::string detect_wine() {
    if (!g_cfg.wine.empty()) return which(g_cfg.wine);
    const bool need32 = prefix_is_win32(g_cfg.copy);   // gra działa na kopii roboczej (prefiks = katalog kopii)
    if (const char* h = getenv("HOME")) {
        fs::path runners = fs::path(h) / ".local/share/lutris/runners/wine";
        std::error_code ec;
        fs::path best; fs::file_time_type bt{};
        if (fs::exists(runners, ec))
            for (const auto& e : fs::directory_iterator(runners, ec)) {
                fs::path w = e.path() / "bin" / "wine";
                if (!fs::exists(w)) continue;
                if (need32 && !fs::exists(e.path() / "bin" / "wine64")) continue;   // tylko stary WoW64
                if (best.empty() || fs::last_write_time(e.path()) > bt) { best = w; bt = fs::last_write_time(e.path()); }
            }
        if (!best.empty()) return best.string();
    }
    return which("wine");
}

std::string detect_godot() {
    if (!g_cfg.godot.empty()) return which(g_cfg.godot);
    for (const char* n : {"godot", "godot4"}) if (auto w = which(n); !w.empty()) return w;
    for (const char* p : {"/media/precell/Inne/Projekty AI/SpaceGame-Godot/Godot_v4.7.2-stable_linux.x86_64"})
        if (fs::exists(p)) return p;
    return "";
}

// ---------------------------------------------------------------- obrazy

struct Image { int w = 0, h = 0; std::vector<uint8_t> px; };  // RGB

std::optional<Image> load_image(const fs::path& p) {
    int w, h, n;
    uint8_t* d = stbi_load(p.c_str(), &w, &h, &n, 3);
    if (!d) return std::nullopt;
    Image im{w, h, std::vector<uint8_t>(d, d + size_t(w) * h * 3)};
    stbi_image_free(d);
    return im;
}

Image crop(const Image& a, int x, int y, int w, int h) {
    x = std::clamp(x, 0, a.w); y = std::clamp(y, 0, a.h);
    w = std::clamp(w, 0, a.w - x); h = std::clamp(h, 0, a.h - y);
    Image o{w, h, std::vector<uint8_t>(size_t(w) * h * 3)};
    for (int r = 0; r < h; ++r) std::memcpy(&o.px[size_t(r) * w * 3], &a.px[(size_t(y + r) * a.w + x) * 3], size_t(w) * 3);
    return o;
}

Image resize(const Image& a, int w, int h) {   // filtr pudełkowy (pomniejszanie) / najbliższy sąsiad (powiększanie)
    Image o{w, h, std::vector<uint8_t>(size_t(w) * h * 3)};
    for (int y = 0; y < h; ++y) {
        int y0 = y * a.h / h, y1 = std::max(y0 + 1, (y + 1) * a.h / h);
        for (int x = 0; x < w; ++x) {
            int x0 = x * a.w / w, x1 = std::max(x0 + 1, (x + 1) * a.w / w);
            unsigned s[3] = {0, 0, 0}, n = 0;
            for (int yy = y0; yy < y1; ++yy)
                for (int xx = x0; xx < x1; ++xx) {
                    const uint8_t* p = &a.px[(size_t(yy) * a.w + xx) * 3];
                    s[0] += p[0]; s[1] += p[1]; s[2] += p[2]; ++n;
                }
            for (int c = 0; c < 3; ++c) o.px[(size_t(y) * w + x) * 3 + c] = uint8_t(s[c] / n);
        }
    }
    return o;
}

bool save_png(const Image& im, const fs::path& p) {
    return stbi_write_png(p.c_str(), im.w, im.h, 3, im.px.data(), im.w * 3) != 0;
}

std::string base64(const std::vector<uint8_t>& d) {
    static const char* t = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string o;
    o.reserve((d.size() + 2) / 3 * 4);
    for (size_t i = 0; i < d.size(); i += 3) {
        uint32_t v = uint32_t(d[i]) << 16 | (i + 1 < d.size() ? uint32_t(d[i + 1]) << 8 : 0) | (i + 2 < d.size() ? d[i + 2] : 0);
        o += t[v >> 18 & 63]; o += t[v >> 12 & 63];
        o += i + 1 < d.size() ? t[v >> 6 & 63] : '=';
        o += i + 2 < d.size() ? t[v & 63] : '=';
    }
    return o;
}

json image_content(const Image& im) {
    std::vector<uint8_t> png;
    stbi_write_png_to_func([](void* c, void* data, int n) {
        auto* v = static_cast<std::vector<uint8_t>*>(c);
        v->insert(v->end(), static_cast<uint8_t*>(data), static_cast<uint8_t*>(data) + n);
    }, &png, im.w, im.h, 3, im.px.data(), im.w * 3);
    return {{"type", "image"}, {"data", base64(png)}, {"mimeType", "image/png"}};
}

double mean_level(const Image& im) {
    double s = 0;
    for (uint8_t v : im.px) s += v;
    return im.px.empty() ? 0 : s / double(im.px.size());
}

// Obraz do zwrócenia: pomniejszony do max_image_width; zwraca też skalę (piksele obrazu / piksele okna).
Image for_display(const Image& im, double& scale) {
    scale = 1.0;
    if (g_cfg.max_image_width > 0 && im.w > g_cfg.max_image_width) {
        scale = double(g_cfg.max_image_width) / im.w;
        return resize(im, g_cfg.max_image_width, std::max(1, int(std::lround(im.h * scale))));
    }
    return im;
}

// ---------------------------------------------------------------- okno gry (xdotool)

struct Geometry { long wid = 0; int x = 0, y = 0, w = 0, h = 0; };

std::optional<Geometry> geometry(long wid) {
    auto r = run({"xdotool", "getwindowgeometry", "--shell", std::to_string(wid)}, 5);
    if (r.code != 0) return std::nullopt;
    Geometry g; g.wid = wid;
    std::istringstream is(r.out);
    std::string l;
    while (std::getline(is, l)) {
        auto eq = l.find('=');
        if (eq == std::string::npos) continue;
        const std::string k = l.substr(0, eq);
        const int v = std::atoi(l.c_str() + eq + 1);
        if (k == "X") g.x = v; else if (k == "Y") g.y = v; else if (k == "WIDTH") g.w = v; else if (k == "HEIGHT") g.h = v;
    }
    return g.w > 0 ? std::optional<Geometry>(g) : std::nullopt;
}

std::string window_name(long wid) {
    auto r = run({"xdotool", "getwindowname", std::to_string(wid)}, 5);
    std::string s = r.out;
    while (!s.empty() && (s.back() == '\n' || s.back() == '\r')) s.pop_back();
    return s;
}

// Największe widoczne okno pasujące do nazw z konfiguracji (albo klasy dogfighter.exe).
std::optional<Geometry> find_game_window(std::string* how = nullptr) {
    std::vector<std::pair<std::vector<std::string>, std::string>> queries;
    for (const auto& n : g_cfg.window_names) queries.push_back({{"--onlyvisible", "--name", n}, "nazwa ~ " + n});
    queries.push_back({{"--onlyvisible", "--class", "dogfighter.exe"}, "klasa dogfighter.exe"});
    for (const auto& [q, desc] : queries) {
        std::vector<std::string> a = {"xdotool", "search"};
        a.insert(a.end(), q.begin(), q.end());
        auto r = run(a, 5);
        std::optional<Geometry> best;
        std::istringstream is(r.out);
        long wid;
        while (is >> wid)
            if (auto g = geometry(wid); g && g->w >= 200 && g->h >= 150 && (!best || g->w * g->h > best->w * best->h)) best = g;
        if (best) { if (how) *how = desc; return best; }
    }
    return std::nullopt;
}

void activate(long wid) {
    run({"xdotool", "windowactivate", "--sync", std::to_string(wid)}, 3);
    sleep_s(0.15);
}

// ---------------------------------------------------------------- stan sesji testowej

struct Shot { fs::path file; Geometry geo; double scale = 1; bool valid = false; };
Shot g_last_shot;
fs::path g_last_render;

std::optional<Image> capture_window(const Geometry& g, std::string& method, std::string& notes) {
    const fs::path tmp = g_cfg.results / "zrzuty" / ".tmp_capture.png";
    for (const auto& m : g_cfg.capture) {
        std::error_code ec;
        fs::remove(tmp, ec);
        std::optional<Image> im;
        if (m == "import") {
            if (which("import").empty()) { notes += "import: brak; "; continue; }
            auto r = run({"import", "-silent", "-window", std::to_string(g.wid), "png:" + tmp.string()}, 15);
            if (r.code == 0) im = load_image(tmp);
        } else if (m == "spectacle") {
            if (which("spectacle").empty()) { notes += "spectacle: brak; "; continue; }
            auto r = run({"spectacle", "-b", "-n", "-f", "-o", tmp.string()}, 20);
            for (int i = 0; i < 20 && !fs::exists(tmp); ++i) sleep_s(0.1);
            if (fs::exists(tmp)) if (auto full = load_image(tmp)) im = crop(*full, g.x, g.y, g.w, g.h);
        } else if (m == "grim") {
            if (which("grim").empty()) { notes += "grim: brak; "; continue; }
            run({"grim", "-g", std::to_string(g.x) + "," + std::to_string(g.y) + " " + std::to_string(g.w) + "x" + std::to_string(g.h), tmp.string()}, 15);
            im = load_image(tmp);
        } else { notes += m + ": nieznana metoda; "; continue; }
        if (!im || im->w == 0) { notes += m + ": nieudany; "; continue; }
        if (mean_level(*im) < 1.0) { notes += m + ": czarny obraz; "; continue; }
        method = m;
        fs::remove(tmp, ec);
        return im;
    }
    return std::nullopt;
}

// ---------------------------------------------------------------- narzędzia MCP

struct ToolError : std::runtime_error { using std::runtime_error::runtime_error; };

json text(const std::string& s) { return {{"type", "text"}, {"text", s}}; }

// Klient może przysłać liczby i flagi jako napisy — akceptujemy oba zapisy.
double num(const json& a, const char* k, double def) {
    if (!a.contains(k)) return def;
    if (a[k].is_number()) return a[k].get<double>();
    if (a[k].is_string()) { try { return std::stod(a[k].get<std::string>()); } catch (...) {} }
    return def;
}
std::string str(const json& a, const char* k, const std::string& def = "") { return a.contains(k) && a[k].is_string() ? a[k].get<std::string>() : def; }
bool flag(const json& a, const char* k, bool def) {
    if (!a.contains(k)) return def;
    if (a[k].is_boolean()) return a[k].get<bool>();
    if (a[k].is_string()) return a[k].get<std::string>() == "true" || a[k].get<std::string>() == "1";
    return def;
}

std::vector<std::pair<std::string, std::string>> wine_env() {
    std::vector<std::pair<std::string, std::string>> e = {{"WINEPREFIX", g_cfg.copy.string()}, {"WINEDEBUG", g_cfg.wine_debug}};
    if (!g_cfg.dll_overrides.empty()) e.push_back({"WINEDLLOVERRIDES", g_cfg.dll_overrides});
    return e;
}

std::set<std::string> list_dir(const fs::path& d) {
    std::set<std::string> s;
    std::error_code ec;
    if (fs::exists(d, ec)) for (const auto& e : fs::directory_iterator(d, ec)) s.insert(e.path().filename().string());
    return s;
}

json screenshot_result(const Image& full, const Geometry& g, const std::string& prefix, const std::string& extra) {
    const fs::path f = g_cfg.results / "zrzuty" / (prefix + "_" + now_stamp() + ".png");
    save_png(full, f);
    double scale;
    Image disp = for_display(full, scale);
    g_last_shot = {f, g, scale * (double(full.w) / std::max(1, g.w)), true};
    std::ostringstream os;
    os << "Zrzut " << full.w << "×" << full.h << " → " << f.string();
    if (scale != 1.0) os << " (pokazany w " << disp.w << "×" << disp.h << ")";
    os << ". Współrzędne gra_klik: piksele TEGO obrazu." << extra;
    return json::array({text(os.str()), image_content(disp)});
}

json tool_info(const json&) {
    json j;
    j["serwer"] = std::string(kName) + " " + kVersion;
    j["konfiguracja"] = g_config_path.empty() ? "(domyślna)" : g_config_path.string();
    j["projekt"] = g_cfg.project.string();
    j["gra_oryginalna"] = {{"katalog", g_cfg.game.string()}, {"istnieje", fs::exists(g_cfg.game / "Dogfighter.exe")}};
    j["kopia_robocza"] = {{"katalog", g_cfg.copy.string()}, {"istnieje", fs::exists(g_cfg.copy / "Dogfighter.exe")}};
    j["wyniki"] = g_cfg.results.string();
    j["uruchamianie"] = {{"tryb", g_cfg.launch}, {"wine", detect_wine()}, {"pulpit_wirtualny", g_cfg.virtual_desktop},
                         {"rozdzielczosc", std::to_string(g_cfg.width) + "x" + std::to_string(g_cfg.height)},
                         {"WINEDEBUG", g_cfg.wine_debug}, {"lutris", which("lutris")}, {"lutris_id", g_cfg.lutris_id}};
    j["narzedzia"] = {{"xdotool", which("xdotool")}, {"import", which("import")}, {"spectacle", which("spectacle")},
                      {"grim", which("grim")}, {"rsync", which("rsync")}, {"godot", detect_godot()}};
    j["zrzuty_kolejnosc"] = g_cfg.capture;
    j["sesja"] = {{"DISPLAY", getenv("DISPLAY") ? getenv("DISPLAY") : ""},
                  {"WAYLAND_DISPLAY", getenv("WAYLAND_DISPLAY") ? getenv("WAYLAND_DISPLAY") : ""},
                  {"zmienne_z_sesji", g_env_from_session}};
    return json::array({text(j.dump(2))});
}

void set_ini_values(const fs::path& ini, const std::map<std::string, std::string>& kv) {
    std::ifstream in(ini);
    if (!in) return;
    std::vector<std::string> lines;
    std::string l;
    while (std::getline(in, l)) {
        std::string t = l;
        if (!t.empty() && t.back() == '\r') t.pop_back();
        auto eq = t.find('=');
        if (eq != std::string::npos && kv.count(t.substr(0, eq))) {
            const bool cr = !l.empty() && l.back() == '\r';
            l = t.substr(0, eq) + "=" + kv.at(t.substr(0, eq)) + (cr ? "\r" : "");
        }
        lines.push_back(l);
    }
    in.close();
    std::ofstream out(ini, std::ios::trunc);
    for (const auto& x : lines) out << x << "\n";
}

json tool_copy(const json& a) {
    if (!fs::exists(g_cfg.game / "Dogfighter.exe")) throw ToolError("brak gry w " + g_cfg.game.string());
    const bool refresh = flag(a, "odswiez", false);
    const bool existed = fs::exists(g_cfg.copy / "Dogfighter.exe");
    std::ostringstream os;
    if (!existed || refresh) {
        fs::create_directories(g_cfg.copy);
        RunResult r;
        if (!which("rsync").empty())
            r = run({"rsync", "-a", g_cfg.game.string() + "/", g_cfg.copy.string() + "/"}, 170);
        else
            r = run({"cp", "-a", "-u", "-T", g_cfg.game.string(), g_cfg.copy.string()}, 170);
        if (r.code != 0) throw ToolError("kopiowanie nie powiodło się: " + r.out);
        os << (existed ? "Odświeżono" : "Utworzono") << " kopię roboczą: " << g_cfg.copy.string() << "\n";
    } else os << "Kopia robocza już istnieje (odswiez=true kopiuje ponownie): " << g_cfg.copy.string() << "\n";
    const int w = int(num(a, "szerokosc", g_cfg.width)), h = int(num(a, "wysokosc", g_cfg.height));
    std::map<std::string, std::string> kv = {{"screen_width", std::to_string(w)}, {"screen_height", std::to_string(h)}};
    const std::string lang = str(a, "jezyk", g_cfg.language);
    if (!lang.empty()) kv["current_language"] = lang;
    set_ini_values(g_cfg.copy / "system.ini", kv);
    os << "system.ini kopii: rozdzielczość " << w << "×" << h << (lang.empty() ? "" : ", język " + lang)
       << ". Oryginał bez zmian.";
    return json::array({text(os.str())});
}

json tool_launch(const json& a) {
    if (pid_alive(g_game_pid)) throw ToolError("gra już działa (pid " + std::to_string(g_game_pid) + "); użyj gra_zakoncz");
    const std::string mode = str(a, "tryb", g_cfg.launch);
    g_game_log = g_cfg.results / "logi" / ("gra_" + now_stamp() + ".log");
    std::ostringstream os;
    if (mode == "lutris") {
        if (g_cfg.lutris_id.empty()) throw ToolError("tryb lutris wymaga lutris_id w konfiguracji");
        const std::string lut = which("lutris");
        if (lut.empty()) throw ToolError("brak programu lutris");
        g_game_pid = spawn_detached({lut, "lutris:rungameid/" + g_cfg.lutris_id}, {}, {}, g_game_log);
        os << "Uruchomiono przez Lutris (UWAGA: oryginalna instalacja i jej pliki ustawień).\n";
    } else {
        if (!fs::exists(g_cfg.copy / "Dogfighter.exe")) tool_copy(json::object());
        const std::string wine = detect_wine();
        if (wine.empty()) throw ToolError("nie znaleziono wine (ustaw \"wine\" w konfiguracji)");
        std::vector<std::string> cmd = {wine};
        const bool vd = flag(a, "pulpit_wirtualny", g_cfg.virtual_desktop);
        if (vd) {
            cmd.push_back("explorer");
            cmd.push_back("/desktop=OpenAirfix," + std::to_string(g_cfg.width) + "x" + std::to_string(g_cfg.height));
        }
        cmd.push_back("Dogfighter.exe");
        g_game_pid = spawn_detached(cmd, g_cfg.copy, wine_env(), g_game_log);
        os << "Uruchomiono: " << wine << (vd ? " explorer /desktop=OpenAirfix," + std::to_string(g_cfg.width) + "x" + std::to_string(g_cfg.height) : "")
           << " Dogfighter.exe (WINEPREFIX = kopia robocza)\n";
    }
    const double wait = num(a, "czekaj_s", 30);
    const auto t0 = std::chrono::steady_clock::now();
    std::optional<Geometry> g;
    std::string how;
    while (std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() < wait) {
        sleep_s(1.0);
        if ((g = find_game_window(&how))) break;
        if (!pid_alive(g_game_pid) && mode != "lutris") break;
    }
    os << "Log: " << g_game_log.string() << "\n";
    if (!g) { os << "Okno gry nie pojawiło się w " << wait << " s — sprawdź gra_stan."; return json::array({text(os.str())}); }
    os << "Okno: " << window_name(g->wid) << " (" << how << ") " << g->w << "×" << g->h << " w (" << g->x << "," << g->y << ").";
    if (flag(a, "zrzut_po", true)) {
        sleep_s(num(a, "opoznienie_s", 3));
        std::string m, notes;
        if (auto im = capture_window(*g, m, notes)) {
            auto res = screenshot_result(*im, *g, "start", " Metoda: " + m + ".");
            res.insert(res.begin(), text(os.str()));
            return res;
        }
        os << " Zrzut nieudany: " << notes;
    }
    return json::array({text(os.str())});
}

std::vector<std::string> tail_lines(const fs::path& f, size_t n, const std::regex* filter = nullptr) {
    std::ifstream in(f);
    std::vector<std::string> all;
    std::string l;
    while (std::getline(in, l)) if (!filter || std::regex_search(l, *filter)) all.push_back(l);
    if (all.size() > n) all.erase(all.begin(), all.end() - long(n));
    return all;
}

json tool_state(const json&) {
    json j;
    j["proces_serwera"] = {{"pid", g_game_pid}, {"dziala", pid_alive(g_game_pid)}};
    auto pg = run({"pgrep", "-af", "Dogfighter.exe"}, 5);
    j["procesy_Dogfighter"] = pg.out;
    std::string how;
    if (auto g = find_game_window(&how))
        j["okno"] = {{"id", g->wid}, {"nazwa", window_name(g->wid)}, {"znalezione_przez", how}, {"x", g->x}, {"y", g->y}, {"w", g->w}, {"h", g->h}};
    else j["okno"] = nullptr;
    json crash = json::array();
    for (const char* n : {"Program Error", "Błąd programu", "Wine Debugger", "has encountered a serious problem", "Unhandled exception"}) {
        auto r = run({"xdotool", "search", "--onlyvisible", "--name", n}, 5);
        std::istringstream is(r.out);
        long wid;
        while (is >> wid) crash.push_back(window_name(wid));
    }
    j["okna_awarii_wine"] = crash;
    if (!g_game_log.empty()) {
        static const std::regex err("err:|Unhandled|page fault|exception|wine: ");
        j["log"] = g_game_log.string();
        j["log_bledy"] = tail_lines(g_game_log, 15, &err);
        j["log_koniec"] = tail_lines(g_game_log, 5);
    }
    j["zrzuty_gry"] = json(list_dir(g_cfg.copy / "ScreenShots")).size();
    return json::array({text(j.dump(2))});
}

json tool_stop(const json&) {
    std::ostringstream os;
    const std::string wine = detect_wine();
    if (g_cfg.launch == "wine" && !wine.empty()) {
        fs::path ws = fs::path(wine).parent_path() / "wineserver";
        std::string wsp = fs::exists(ws) ? ws.string() : which("wineserver");
        if (!wsp.empty()) { run({wsp, "-k"}, 15, {}, wine_env()); os << "wineserver -k (prefiks kopii roboczej). "; }
    } else {
        run({"pkill", "-f", "Dogfighter.exe"}, 5);
        os << "pkill -f Dogfighter.exe. ";
    }
    for (int i = 0; i < 20 && pid_alive(g_game_pid); ++i) sleep_s(0.25);
    if (pid_alive(g_game_pid)) { kill(-g_game_pid, SIGKILL); os << "SIGKILL grupy procesów. "; }
    g_game_pid = -1;
    os << "Zakończono.";
    return json::array({text(os.str())});
}

Geometry require_window() {
    auto g = find_game_window();
    if (!g) throw ToolError("nie znaleziono okna gry (gra_stan)");
    return *g;
}

json tool_shot(const json& a) {
    sleep_s(num(a, "opoznienie_s", 0));
    Geometry g = require_window();
    std::string m, notes;
    auto im = capture_window(g, m, notes);
    if (!im) throw ToolError("zrzut nieudany: " + notes);
    return screenshot_result(*im, g, "zrzut", " Metoda: " + m + ".");
}

json after_action(const json& a, double def_delay, const std::string& done) {
    if (!flag(a, "zrzut_po", true)) return json::array({text(done)});
    sleep_s(num(a, "opoznienie_s", def_delay));
    Geometry g = require_window();
    std::string m, notes;
    auto im = capture_window(g, m, notes);
    if (!im) return json::array({text(done + " Zrzut po akcji nieudany: " + notes)});
    auto res = screenshot_result(*im, g, "po_akcji", "");
    res.insert(res.begin(), text(done));
    return res;
}

json tool_internal_shot(const json& a) {
    Geometry g = require_window();
    const fs::path dir = g_cfg.copy / "ScreenShots";
    const auto before = list_dir(dir);
    activate(g.wid);
    run({"xdotool", "key", "Print"}, 5);
    std::string newf;
    for (int i = 0; i < int(num(a, "czekaj_s", 6) * 4) && newf.empty(); ++i) {
        sleep_s(0.25);
        for (const auto& f : list_dir(dir)) if (!before.count(f)) newf = f;
    }
    if (newf.empty()) throw ToolError("gra nie zapisała zrzutu w " + dir.string() + " (klawisz Print)");
    sleep_s(0.5);
    auto im = load_image(dir / newf);
    if (!im) return json::array({text("Gra zapisała " + (dir / newf).string() + ", ale format nie jest obsługiwany przez stb_image.")});
    Image full = *im;
    const fs::path f = g_cfg.results / "zrzuty" / ("wewn_" + now_stamp() + ".png");
    save_png(full, f);
    double scale;
    Image disp = for_display(full, scale);
    return json::array({text("Zrzut wewnętrzny gry (bufor ramki, " + std::to_string(full.w) + "×" + std::to_string(full.h) + "): " +
                             (dir / newf).string() + " → " + f.string() + ". Nie ustawia układu dla gra_klik."),
                        image_content(disp)});
}

json tool_click(const json& a) {
    if (!a.contains("x") || !a.contains("y")) throw ToolError("wymagane x, y");
    Geometry g = require_window();
    double s = g_last_shot.valid ? g_last_shot.scale : 1.0;
    if (g_last_shot.valid && g_last_shot.geo.wid == g.wid && (g_last_shot.geo.w != g.w || g_last_shot.geo.h != g.h))
        throw ToolError("okno zmieniło rozmiar od ostatniego zrzutu — zrób gra_zrzut");
    const int wx = int(std::lround(num(a, "x", -1) / s)), wy = int(std::lround(num(a, "y", -1) / s));
    if (wx < 0 || wy < 0 || wx >= g.w || wy >= g.h) throw ToolError("punkt poza oknem gry");
    const std::string btn = str(a, "przycisk", "lewy");
    const std::string b = btn == "prawy" ? "3" : btn == "srodkowy" ? "2" : "1";
    activate(g.wid);
    if (str(a, "tryb", "absolutny") == "wzgledny") {
        // Gra czyta mysz przez DirectInput (ruchy względne) i rysuje własny kursor — skok wskaźnika X11 do punktu
        // nie przesuwa go poprawnie. Tryb względny: kursor gry dociśnięty do lewego górnego rogu, potem ruch
        // o (x, y) małymi krokami, z mnożnikiem „czulosc” (piksele X11 na piksel gry).
        const double sens = num(a, "czulosc", 1.0);
        std::vector<std::string> mv = {"xdotool", "mousemove", "--window", std::to_string(g.wid), std::to_string(g.w / 2),
                                       std::to_string(g.h / 2), "sleep", "0.05"};
        for (int i = 0; i < 40; ++i) { mv.insert(mv.end(), {"mousemove_relative", "--", "-40", "-40", "sleep", "0.01"}); }
        run(mv, 20);
        int dx = int(std::lround(wx * sens)), dy = int(std::lround(wy * sens));
        std::vector<std::string> step = {"xdotool"};
        while (dx != 0 || dy != 0) {
            const int sx = std::clamp(dx, -15, 15), sy = std::clamp(dy, -15, 15);
            step.insert(step.end(), {"mousemove_relative", "--", std::to_string(sx), std::to_string(sy), "sleep", "0.01"});
            dx -= sx; dy -= sy;
        }
        step.insert(step.end(), {"sleep", "0.15", "click"});
        if (flag(a, "podwojny", false)) { step.push_back("--repeat"); step.push_back("2"); }
        step.push_back(b);
        auto r = run(step, 30);
        if (r.code != 0) throw ToolError("xdotool: " + r.out);
        return after_action(a, 1, "Klik " + btn + " (tryb względny, czułość " + std::to_string(sens) + ") w (" + std::to_string(wx) + "," +
                                      std::to_string(wy) + ") okna.");
    }
    std::vector<std::string> cmd = {"xdotool", "mousemove", "--window", std::to_string(g.wid), std::to_string(wx), std::to_string(wy),
                                    "sleep", "0.1", "click"};
    if (flag(a, "podwojny", false)) { cmd.push_back("--repeat"); cmd.push_back("2"); }
    cmd.push_back(b);
    auto r = run(cmd, 10);
    if (r.code != 0) throw ToolError("xdotool: " + r.out);
    return after_action(a, 1, "Klik " + btn + " w (" + std::to_string(wx) + "," + std::to_string(wy) + ") okna.");
}

std::vector<std::string> split_ws(const std::string& s) {
    std::istringstream is(s);
    std::vector<std::string> v;
    std::string t;
    while (is >> t) v.push_back(t);
    return v;
}

// Dowolna sekwencja ruchów myszy (do kalibracji gier z DirectInput): opcjonalny skok do (x, y) ostatniego zrzutu,
// potem ruchy względne „dx,dy dx,dy …” (piksele X11), na końcu opcjonalny klik.
json tool_mouse(const json& a) {
    Geometry g = require_window();
    double s = g_last_shot.valid ? g_last_shot.scale : 1.0;
    activate(g.wid);
    std::vector<std::string> cmd = {"xdotool"};
    if (a.contains("x") && a.contains("y")) {
        const int wx = int(std::lround(num(a, "x", 0) / s)), wy = int(std::lround(num(a, "y", 0) / s));
        cmd.insert(cmd.end(), {"mousemove", "--window", std::to_string(g.wid), std::to_string(wx), std::to_string(wy), "sleep", "0.05"});
    }
    const std::string pause = std::to_string(std::max(0.0, num(a, "krok_ms", 10)) / 1000.0);
    int steps = 0;
    // 0.5.0 (Etap 235): przeciagnij=true — przycisk wciśnięty przed ruchami i puszczony po nich (test puszczenia poza
    // przyciskiem gadżetu, R64); bez ruchów: samo wciśnięcie (przeciagnij) albo puszczenie (pusc=true)
    const std::string btn = str(a, "przycisk", "");
    const std::string bnum = btn == "prawy" ? "3" : btn == "srodkowy" ? "2" : "1";
    const bool drag = !btn.empty() && a.contains("przeciagnij") && a["przeciagnij"].is_boolean() && a["przeciagnij"].get<bool>();
    const bool release_only = a.contains("pusc") && a["pusc"].is_boolean() && a["pusc"].get<bool>();
    if (drag) cmd.insert(cmd.end(), {"sleep", "0.1", "mousedown", bnum, "sleep", "0.15"});
    for (const auto& t : split_ws(str(a, "ruchy"))) {
        const auto c = t.find(',');
        if (c == std::string::npos) throw ToolError("ruch '" + t + "' — oczekiwano dx,dy");
        cmd.insert(cmd.end(), {"mousemove_relative", "--", t.substr(0, c), t.substr(c + 1), "sleep", pause});
        ++steps;
    }
    std::string what;
    if (release_only) { cmd.insert(cmd.end(), {"sleep", "0.1", "mouseup", bnum}); what = ", puszczenie " + (btn.empty() ? std::string("lewy") : btn); }
    else if (drag && steps > 0) { cmd.insert(cmd.end(), {"sleep", "0.15", "mouseup", bnum}); what = ", przeciągnięcie " + btn; }
    else if (drag) what = ", wciśnięcie " + btn;
    else if (!btn.empty()) { cmd.insert(cmd.end(), {"sleep", "0.1", "click", bnum}); what = ", klik " + btn; }
    if (cmd.size() == 1) throw ToolError("nic do zrobienia");
    auto r = run(cmd, 60);
    if (r.code != 0) throw ToolError("xdotool: " + r.out);
    return after_action(a, 0.5, "Mysz: " + std::to_string(steps) + " ruchów względnych" + what + ".");
}

json tool_keys(const json& a) {
    const auto keys = split_ws(str(a, "sekwencja"));
    if (keys.empty()) throw ToolError("pusta sekwencja");
    Geometry g = require_window();
    activate(g.wid);
    const int rep = std::max(1, int(num(a, "powtorz", 1)));
    for (int i = 0; i < rep; ++i) {
        std::vector<std::string> cmd = {"xdotool", "key", "--delay", std::to_string(int(num(a, "odstep_ms", 120)))};
        cmd.insert(cmd.end(), keys.begin(), keys.end());
        auto r = run(cmd, 30);
        if (r.code != 0) throw ToolError("xdotool: " + r.out);
    }
    return after_action(a, 1, "Wysłano: " + str(a, "sekwencja") + (rep > 1 ? " ×" + std::to_string(rep) : ""));
}

json tool_hold(const json& a) {
    const auto keys = split_ws(str(a, "klawisze"));
    if (keys.empty()) throw ToolError("puste klawisze");
    const double t = std::clamp(num(a, "czas_s", 1), 0.05, 60.0);
    Geometry g = require_window();
    activate(g.wid);
    std::vector<std::string> down = {"xdotool", "keydown"}, up = {"xdotool", "keyup"};
    down.insert(down.end(), keys.begin(), keys.end());
    up.insert(up.end(), keys.begin(), keys.end());
    run(down, 5);
    sleep_s(t);
    run(up, 5);
    std::ostringstream os;
    os << "Przytrzymano " << str(a, "klawisze") << " przez " << t << " s.";
    return after_action(a, 0.2, os.str());
}

json tool_type(const json& a) {
    Geometry g = require_window();
    activate(g.wid);
    auto r = run({"xdotool", "type", "--delay", "80", str(a, "tekst")}, 30);
    if (r.code != 0) throw ToolError("xdotool: " + r.out);
    return after_action(a, 0.5, "Wpisano tekst.");
}

// --- port OpenAirfix na tym komputerze (0.4.6, Etap 197): serwer / klient gry sieciowej portu obok gry w Wine

pid_t g_port_pid = -1;
fs::path g_port_log;

json tool_port_start(const json& a) {
    const std::string godot = detect_godot();
    if (godot.empty()) throw ToolError("nie znaleziono Godota (ustaw \"godot\" w konfiguracji)");
    if (pid_alive(g_port_pid)) throw ToolError("port już działa (port_zakoncz)");
    std::vector<std::string> argv = {godot};
    if (a.value("headless", true)) argv.push_back("--headless");
    argv.insert(argv.end(), {"--path", (g_cfg.project / "godot").string(), a.value("scena", std::string("res://scenes/mission.tscn")), "--"});
    argv.push_back("--game=" + g_cfg.game.string());
    argv.push_back("--oa-port-mcp");   // znacznik procesów uruchomionych przez narzędzie (port_zakoncz sieroty)
    if (a.contains("argumenty") && a["argumenty"].is_array())
        for (const auto& x : a["argumenty"]) argv.push_back(x.get<std::string>());
    std::vector<std::pair<std::string, std::string>> env;
    if (a.contains("srodowisko") && a["srodowisko"].is_object())
        for (auto it = a["srodowisko"].begin(); it != a["srodowisko"].end(); ++it)
            if (it.key().rfind("OA_", 0) == 0) env.push_back({it.key(), it.value().get<std::string>()});   // tylko zmienne portu
    const fs::path dir = g_cfg.project / "work" / "test_mcp" / "logi";
    fs::create_directories(dir);
    g_port_log = dir / ("port_" + now_stamp() + ".log");
    g_port_pid = spawn_detached(argv, g_cfg.project / "godot", env, g_port_log);
    sleep_s(a.value("czekaj_s", 3.0));
    json r = {{"pid", g_port_pid}, {"dziala", pid_alive(g_port_pid)}, {"log", g_port_log.string()}};
    return json::array({text(r.dump(1))});
}

// procesy portu uruchomione przez narzędzie (także przez poprzedni proces serwera MCP): znacznik --oa-port-mcp albo
// ścieżka godot/ projektu + scena misji + --net-name=OAport (przebiegi 0.4.6 bez znacznika)
std::vector<pid_t> port_orphans() {
    std::vector<pid_t> out;
    const std::string gp = (g_cfg.project / "godot").string();
    for (const auto& e : fs::directory_iterator("/proc")) {
        const std::string n = e.path().filename().string();
        if (n.empty() || !std::all_of(n.begin(), n.end(), ::isdigit)) continue;
        std::ifstream f(e.path() / "cmdline", std::ios::binary);
        std::string c((std::istreambuf_iterator<char>(f)), {});
        std::vector<std::string> args; std::string cur;
        for (char ch : c) { if (ch == 0) { args.push_back(cur); cur.clear(); } else cur += ch; }
        auto has = [&](const std::string& x) { return std::find(args.begin(), args.end(), x) != args.end(); };
        const bool marked = has("--oa-port-mcp");
        const bool old = has(gp) && has("res://scenes/mission.tscn") && has("--net-name=OAport");
        if (marked || old) out.push_back(pid_t(std::stoi(n)));
    }
    return out;
}

json tool_port_stop(const json& a) {
    json r = {{"dziala", pid_alive(g_port_pid)}};
    if (str(a, "akcja") == "sieroty") {
        json killed = json::array();
        for (pid_t p : port_orphans()) { kill(p, SIGTERM); killed.push_back(p); }
        sleep_s(2);
        for (pid_t p : port_orphans()) kill(p, SIGKILL);
        r["zatrzymane_procesy"] = killed;
        return json::array({text(r.dump(1))});
    }
    if (str(a, "akcja") != "stan" && pid_alive(g_port_pid)) {
        kill(g_port_pid, SIGTERM);
        for (int i = 0; i < 30 && pid_alive(g_port_pid); i++) sleep_s(0.1);
        if (pid_alive(g_port_pid)) kill(g_port_pid, SIGKILL);
        r["zatrzymano"] = true;
    }
    if (!g_port_log.empty() && fs::exists(g_port_log)) {
        std::ifstream f(g_port_log);
        std::vector<std::string> lines; std::string l;
        while (std::getline(f, l)) lines.push_back(l);
        const size_t n = size_t(a.value("linie", 40));
        json out = json::array();
        for (size_t i = lines.size() > n ? lines.size() - n : 0; i < lines.size(); i++) out.push_back(lines[i]);
        r["log"] = g_port_log.string(); r["koniec_logu"] = out;
    }
    return json::array({text(r.dump(1))});
}

// --- render konwersji w Godocie

std::string fmt(double v) { char b[32]; std::snprintf(b, sizeof b, "%.5g", v); return b; }

json tool_render(const json& a) {
    const std::string godot = detect_godot();
    if (godot.empty()) throw ToolError("nie znaleziono Godota (ustaw \"godot\" w konfiguracji)");
    const fs::path gp = g_cfg.project / "godot";
    std::string scene = str(a, "poziom");
    std::string res;
    if (!scene.empty()) {
        for (const char* d : {"levels", "levels_user"})
            if (fs::exists(gp / "converted" / d / (scene + ".tscn"))) res = std::string("res://converted/") + d + "/" + scene + ".tscn";
        if (res.empty()) throw ToolError("brak sceny poziomu " + scene + " (uruchom level2godot)");
    } else if (!str(a, "dom").empty()) {
        if (!fs::exists(gp / "converted/worlds" / (str(a, "dom") + ".glb"))) throw ToolError("brak domu " + str(a, "dom"));
        res = "res://converted/worlds/" + str(a, "dom") + ".glb";
    } else throw ToolError("podaj poziom (np. allied1) albo dom (np. allied_1)");
    auto vec = [&](const char* k) {
        if (!a.contains(k) || !a[k].is_array() || a[k].size() != 3) throw ToolError(std::string("wymagane ") + k + " = [x,y,z] (układ gry)");
        return std::array<double, 3>{a[k][0].get<double>(), a[k][1].get<double>(), -a[k][2].get<double>()};  // gra → Godot: z ↦ −z
    };
    const auto eye = vec("kamera"), tgt = vec("cel");
    std::array<double, 3> f = {tgt[0] - eye[0], tgt[1] - eye[1], tgt[2] - eye[2]};
    auto norm = [](std::array<double, 3> v) { double l = std::sqrt(v[0]*v[0]+v[1]*v[1]+v[2]*v[2]); if (l < 1e-9) throw ToolError("kamera = cel"); return std::array<double,3>{v[0]/l, v[1]/l, v[2]/l}; };
    auto cross = [](std::array<double,3> p, std::array<double,3> q) { return std::array<double,3>{p[1]*q[2]-p[2]*q[1], p[2]*q[0]-p[0]*q[2], p[0]*q[1]-p[1]*q[0]}; };
    f = norm(f);
    const std::array<double,3> z = {-f[0], -f[1], -f[2]};
    const auto x = norm(cross({0, 1, 0}, z));
    const auto y = cross(z, x);
    std::ostringstream xf;
    xf << "Transform3D(";
    for (int r = 0; r < 3; ++r) xf << fmt(x[r]) << ", " << fmt(y[r]) << ", " << fmt(z[r]) << ", ";
    xf << fmt(eye[0]) << ", " << fmt(eye[1]) << ", " << fmt(eye[2]) << ")";
    const int w = int(num(a, "szerokosc", g_cfg.width)), h = int(num(a, "wysokosc", g_cfg.height));
    const double fov = num(a, "fov", 75);   // pionowe pole widzenia
    const double amb = num(a, "otoczenie", 0.6);
    std::ostringstream sc;
    sc << "[gd_scene load_steps=3 format=3]\n\n[ext_resource type=\"PackedScene\" path=\"" << res << "\" id=\"1\"]\n\n"
       << "[sub_resource type=\"Environment\" id=\"E\"]\nbackground_mode = 1\nbackground_color = Color(0.42, 0.44, 0.47, 1)\n"
       << "ambient_light_source = 2\nambient_light_color = Color(1, 1, 1, 1)\nambient_light_energy = " << fmt(amb) << "\n\n"
       << "[node name=\"R\" type=\"Node3D\"]\n\n[node name=\"WE\" type=\"WorldEnvironment\" parent=\".\"]\nenvironment = SubResource(\"E\")\n\n"
       << "[node name=\"Sun\" type=\"DirectionalLight3D\" parent=\".\"]\n"
       << "transform = Transform3D(0.866, -0.383, 0.3214, 0, 0.6428, 0.766, -0.5, -0.6634, 0.5567, 0, 2, 0)\nlight_energy = "
       << fmt(num(a, "slonce", 0.9)) << "\n\n[node name=\"Scene\" parent=\".\" instance=ExtResource(\"1\")]\n\n"
       << "[node name=\"Cam\" type=\"Camera3D\" parent=\".\"]\ntransform = " << xf.str() << "\nfov = " << fmt(fov)
       << "\nnear = 0.05\nfar = 2000.0\ncurrent = true\n";
    fs::create_directories(gp / "tests");
    std::ofstream(gp / "tests" / "_mcp_render.tscn") << sc.str();
    std::ostringstream os;
    if (!fs::exists(gp / ".godot" / "imported")) {
        auto r = run({godot, "--headless", "--import", "--path", gp.string()}, 170);
        os << "Pierwszy import projektu Godota (kod " << r.code << "). ";
    }
    const fs::path out_base = g_cfg.results / "render" / ("render_" + now_stamp() + ".png");
    // --write-movie nagrywa w rozmiarze viewportu projektu (--resolution nie działa) → tymczasowy override.cfg
    const fs::path ovr = gp / "override.cfg";
    if (fs::exists(ovr)) throw ToolError("istnieje " + ovr.string() + " — nie nadpisuję cudzego pliku");
    std::ofstream(ovr) << "[display]\nwindow/size/viewport_width=" << w << "\nwindow/size/viewport_height=" << h << "\n";
    auto r = run({godot, "--path", gp.string(), "--rendering-driver", "opengl3",
                  "--write-movie", out_base.string(), "--fixed-fps", "2", "--quit-after", "2", "res://tests/_mcp_render.tscn"}, 120);
    std::error_code rm_ec;
    fs::remove(ovr, rm_ec);
    // --write-movie zapisuje ponumerowane klatki: <nazwa>00000000.png ...
    fs::path last;
    for (const auto& e : fs::directory_iterator(out_base.parent_path())) {
        const std::string n = e.path().filename().string();
        const std::string stem = out_base.stem().string();
        if (n.rfind(stem, 0) == 0 && e.path().extension() == ".png" && n != out_base.filename().string()) {
            if (last.empty() || n > last.filename().string()) last = e.path();
        }
    }
    if (last.empty()) throw ToolError("render nieudany (kod " + std::to_string(r.code) + "): " + r.out.substr(r.out.size() > 1500 ? r.out.size() - 1500 : 0));
    std::error_code ec;
    for (const auto& e : fs::directory_iterator(out_base.parent_path())) {
        const std::string n = e.path().filename().string();
        if (n.rfind(out_base.stem().string(), 0) == 0 && e.path() != last) fs::remove(e.path(), ec);
    }
    fs::rename(last, out_base, ec);
    g_last_render = ec ? last : out_base;
    auto im = load_image(g_last_render);
    if (!im) throw ToolError("nie można wczytać renderu");
    double scale;
    Image disp = for_display(*im, scale);
    os << "Render " << res << " → " << g_last_render.string() << " (kamera w układzie gry, fov " << fov << "°).";
    return json::array({text(os.str()), image_content(disp)});
}

fs::path resolve_image_arg(const std::string& s) {
    if (s.empty() || s == "ostatni_zrzut") { if (!g_last_shot.valid) throw ToolError("brak ostatniego zrzutu"); return g_last_shot.file; }
    if (s == "ostatni_render") { if (g_last_render.empty()) throw ToolError("brak ostatniego renderu"); return g_last_render; }
    fs::path p(s);
    if (p.is_relative()) p = g_cfg.results / p;
    if (!fs::exists(p)) throw ToolError("brak pliku " + p.string());
    return p;
}

json tool_compare(const json& a) {
    const fs::path pa = resolve_image_arg(str(a, "a", "ostatni_zrzut")), pb = resolve_image_arg(str(a, "b", "ostatni_render"));
    auto A = load_image(pa), B = load_image(pb);
    if (!A || !B) throw ToolError("nie można wczytać obrazów");
    const int h = std::min(A->h, B->h);
    Image a2 = A->h == h ? *A : resize(*A, std::max(1, A->w * h / A->h), h);
    Image b2 = B->h == h ? *B : resize(*B, std::max(1, B->w * h / B->h), h);
    Image o{a2.w + 8 + b2.w, h, std::vector<uint8_t>(size_t(a2.w + 8 + b2.w) * h * 3, 255)};
    for (int y = 0; y < h; ++y) {
        std::memcpy(&o.px[size_t(y) * o.w * 3], &a2.px[size_t(y) * a2.w * 3], size_t(a2.w) * 3);
        std::memcpy(&o.px[(size_t(y) * o.w + a2.w + 8) * 3], &b2.px[size_t(y) * b2.w * 3], size_t(b2.w) * 3);
    }
    std::ostringstream os;
    os << "Lewo: " << pa.filename().string() << " (" << A->w << "×" << A->h << "), prawo: " << pb.filename().string() << " (" << B->w << "×" << B->h << ").";
    if (a2.w == b2.w) {
        double d = 0;
        for (size_t i = 0; i < a2.px.size(); ++i) d += std::abs(int(a2.px[i]) - int(b2.px[i]));
        os << " Średnia różnica bezwzględna: " << fmt(d / double(a2.px.size())) << " / 255.";
    }
    os << " Średnia jasność: " << fmt(mean_level(a2)) << " vs " << fmt(mean_level(b2)) << ".";
    const fs::path f = g_cfg.results / "porownania" / ("porownanie_" + now_stamp() + ".png");
    save_png(o, f);
    os << " Zapisano " << f.string() << ".";
    double scale;
    return json::array({text(os.str()), image_content(for_display(o, scale))});
}


// ---------------------------------------------------------------- pamięć procesu gry (Etap 150)
// Odczyt / zapis pamięci działającego procesu Dogfighter.exe przez /proc/<pid>/mem (proces potomny serwera — Yama
// ptrace_scope 1 pozwala przodkowi). Tylko proces gry z kopii roboczej; pliki gry nie są zmieniane.

struct MemRegion { uint64_t a, b; std::string perm, path; };

std::vector<MemRegion> mem_maps(pid_t pid) {
    std::vector<MemRegion> out;
    std::ifstream in("/proc/" + std::to_string(pid) + "/maps");
    std::string l;
    while (std::getline(in, l)) {
        MemRegion r;
        char perm[8] = {0};
        unsigned long long a = 0, b = 0;
        int n = 0;
        if (std::sscanf(l.c_str(), "%llx-%llx %7s %*s %*s %*s %n", &a, &b, perm, &n) < 3) continue;
        r.a = a; r.b = b; r.perm = perm;
        if (n > 0 && size_t(n) < l.size()) r.path = l.substr(size_t(n));
        out.push_back(r);
    }
    return out;
}

// pid procesu gry: proces z „Dogfighter.exe” w linii poleceń i odwzorowanym AfEngine.dll
pid_t game_mem_pid() {
    std::optional<pid_t> best;
    for (const auto& e : fs::directory_iterator("/proc")) {
        const std::string n = e.path().filename().string();
        if (n.empty() || !std::all_of(n.begin(), n.end(), ::isdigit)) continue;
        std::ifstream c(e.path() / "cmdline", std::ios::binary);
        std::string cmd((std::istreambuf_iterator<char>(c)), {});
        std::replace(cmd.begin(), cmd.end(), '\0', ' ');
        if (cmd.find("Dogfighter.exe") == std::string::npos || cmd.find("explorer") != std::string::npos) continue;
        const pid_t pid = pid_t(std::stol(n));
        for (const auto& r : mem_maps(pid)) {
            std::string low = r.path;
            std::transform(low.begin(), low.end(), low.begin(), ::tolower);
            if (low.find("afengine.dll") != std::string::npos) { best = pid; break; }
        }
        if (best) break;
    }
    if (!best) throw ToolError("nie znaleziono procesu Dogfighter.exe z AfEngine.dll (gra nie działa?)");
    return *best;
}

uint64_t parse_addr(const json& v) {
    if (v.is_number()) return v.get<uint64_t>();
    const std::string s = v.get<std::string>();
    return std::stoull(s, nullptr, 0);
}

std::vector<uint8_t> mem_read(pid_t pid, uint64_t addr, size_t n) {
    const std::string f = "/proc/" + std::to_string(pid) + "/mem";
    int fd = ::open(f.c_str(), O_RDONLY);
    if (fd < 0) throw ToolError("open " + f + ": " + std::strerror(errno));
    std::vector<uint8_t> buf(n);
    const ssize_t r = ::pread(fd, buf.data(), n, off_t(addr));
    const int e = errno;
    ::close(fd);
    if (r < 0) throw ToolError("pread 0x" + ([&] { std::ostringstream o; o << std::hex << addr; return o.str(); })() + ": " + std::strerror(e));
    buf.resize(size_t(r));
    return buf;
}

std::string hex_addr(uint64_t a) { std::ostringstream o; o << "0x" << std::hex << a; return o.str(); }

// ścieżka wskaźników: [baza, +p1, +p2, …] → adres = baza; dla każdego p: adres = u32[adres] + p
uint64_t resolve_path(pid_t pid, const json& path, json& trace) {
    uint64_t a = parse_addr(path.at(0));
    trace.push_back(hex_addr(a));
    for (size_t i = 1; i < path.size(); ++i) {
        auto b = mem_read(pid, a, 4);
        if (b.size() < 4) throw ToolError("nie można odczytać wskaźnika pod " + hex_addr(a));
        uint32_t p;
        std::memcpy(&p, b.data(), 4);
        a = uint64_t(p) + parse_addr(path[i]);
        trace.push_back(hex_addr(p) + "+" + hex_addr(parse_addr(path[i])) + "=" + hex_addr(a));
    }
    return a;
}

json mem_modules_map(pid_t pid);
json tool_mem_modules(const json&) {
    const pid_t pid = game_mem_pid();
    json j;
    j["pid"] = pid;
    std::map<std::string, uint64_t> base;
    for (const auto& r : mem_maps(pid)) {
        if (r.path.empty() || r.path[0] == '[') continue;
        std::string low = r.path;
        std::transform(low.begin(), low.end(), low.begin(), ::tolower);
        for (const char* ext : {".dll", ".exe", ".type", ".mode"}) {
            if (low.size() > strlen(ext) && low.compare(low.size() - strlen(ext), strlen(ext), ext) == 0) {
                const std::string name = fs::path(r.path).filename().string();
                if (!base.count(name) || r.a < base[name]) base[name] = r.a;
            }
        }
    }
    json m = json::object();
    for (const auto& [k, v] : base) m[k] = hex_addr(v);
    j["moduly"] = m;
    try { auto t = mem_read(pid, base.count("AfEngine.dll") ? base["AfEngine.dll"] : 0x10000000, 2); j["odczyt"] = t.size() == 2 ? "działa" : "pusty"; }
    catch (const std::exception& e) { j["odczyt"] = std::string("błąd: ") + e.what(); }
    return json::array({text(j.dump(2))});
}

// mapa modułów (nazwa → adres bazowy) bez opakowania MCP — dla pamiec_zrzut (Etap 217: tool_mem_modules zwraca
// tablicę treści, a indeks zrzutu brał z niej ["moduly"] → błąd json type_error.305)
json mem_modules_map(pid_t pid) {
    std::map<std::string, uint64_t> base;
    for (const auto& r : mem_maps(pid)) {
        if (r.path.empty() || r.path[0] == '[') continue;
        std::string low = r.path;
        std::transform(low.begin(), low.end(), low.begin(), ::tolower);
        for (const char* ext : {".dll", ".exe", ".type", ".mode"}) {
            if (low.size() > strlen(ext) && low.compare(low.size() - strlen(ext), strlen(ext), ext) == 0) {
                const std::string name = fs::path(r.path).filename().string();
                if (!base.count(name) || r.a < base[name]) base[name] = r.a;
            }
        }
    }
    json m = json::object();
    for (const auto& [k, v] : base) m[k] = hex_addr(v);
    return m;
}


// 0.3.8 (Etap 188): datagramy UDP na hoście (pomiar gry sieciowej z oryginałem w Wine — protokół UdpServer / UdpClient):
// gniazdo związane z port_lokalny (0 = nowe, ulotne; ten sam port_lokalny w kolejnych wywołaniach = to samo gniazdo,
// więc oryginał widzi ten sam adres połączenia), wysyłka listy datagramów (hex), nasłuch nasluch_ms, opcjonalne
// automatyczne odpowiedzi według typu (pierwsze 4 bajty, little endian) odebranego datagramu.
static std::map<int, int> g_udp;   // port lokalny → gniazdo
static std::vector<uint8_t> hex_bytes(const std::string& h) {
    std::vector<uint8_t> out;
    std::string d;
    for (char c : h) if (isxdigit((unsigned char)c)) d += c;
    for (size_t i = 0; i + 1 < d.size(); i += 2) out.push_back((uint8_t)std::stoi(d.substr(i, 2), nullptr, 16));
    return out;
}
static std::string bytes_hex(const uint8_t* b, size_t n) {
    std::ostringstream o;
    for (size_t i = 0; i < n; i++) o << std::hex << std::setw(2) << std::setfill('0') << (int)b[i];
    return o.str();
}
json tool_udp(const json& a) {
    int lport = a.value("port_lokalny", 0);
    int fd = -1;
    if (lport != 0 && g_udp.count(lport)) fd = g_udp[lport];
    if (fd < 0) {
        fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
        if (fd < 0) throw std::runtime_error("socket");
        int one = 1;
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &one, sizeof one);
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
        sockaddr_in me{};
        me.sin_family = AF_INET;
        me.sin_addr.s_addr = htonl(INADDR_ANY);
        me.sin_port = htons((uint16_t)lport);
        if (bind(fd, (sockaddr*)&me, sizeof me) < 0) { close(fd); throw std::runtime_error("bind: " + std::string(strerror(errno))); }
        socklen_t l = sizeof me;
        getsockname(fd, (sockaddr*)&me, &l);
        lport = ntohs(me.sin_port);
        g_udp[lport] = fd;
    }
    json j;
    j["port_lokalny"] = lport;
    // 0.3.9 (Etap 190): potwierdzaj — Verified(numer) na każdy komunikat pewny; pong — Pong na Ping; w odpowiedziach
    // „{NUM}” = numer kolejny komunikatu pewnego narzędzia (u32 LE, od num_start, trwały dla gniazda); raz — odpowiedź
    // tylko na pierwszy datagram o danej treści (ponowienia nie wywołują drugiej odpowiedzi)
    static std::map<int, uint32_t> g_num;
    static std::map<int, std::set<std::string>> g_seen;
    if (a.contains("num_start")) g_num[lport] = a["num_start"].get<uint32_t>();
    if (!g_num.count(lport)) g_num[lport] = 1;
    const bool confirm = a.value("potwierdzaj", false), pong = a.value("pong", false), once = a.value("raz", false);
    std::map<uint32_t, std::string> auto_reply;
    if (a.contains("odpowiedzi")) for (auto it = a["odpowiedzi"].begin(); it != a["odpowiedzi"].end(); ++it)
        auto_reply[(uint32_t)std::stoul(it.key(), nullptr, 16)] = it.value().get<std::string>();
    auto expand = [&](std::string h) {
        size_t p;
        while ((p = h.find("{NUM}")) != std::string::npos) {
            uint32_t n = g_num[lport]++;
            char b[9];
            snprintf(b, sizeof b, "%02x%02x%02x%02x", n & 0xff, (n >> 8) & 0xff, (n >> 16) & 0xff, n >> 24);
            h.replace(p, 5, b);
        }
        return hex_bytes(h);
    };
    json sent = json::array();
    if (a.contains("wyslij")) for (const auto& w : a["wyslij"]) {
        sockaddr_in to{};
        to.sin_family = AF_INET;
        to.sin_port = htons((uint16_t)w.value("port", 19400));
        std::string host = w.value("host", "127.0.0.1");
        if (inet_aton(host.c_str(), &to.sin_addr) == 0) {
            hostent* he = gethostbyname(host.c_str());
            if (!he) throw std::runtime_error("host: " + host);
            memcpy(&to.sin_addr, he->h_addr, 4);
        }
        auto b = expand(w.value("hex", ""));
        ssize_t r = sendto(fd, b.data(), b.size(), 0, (sockaddr*)&to, sizeof to);
        sent.push_back({{"do", host + ":" + std::to_string(w.value("port", 19400))}, {"bajty", (long)r}});
    }
    j["wyslane"] = sent;
    const int ms = std::min(30000, std::max(0, a.value("nasluch_ms", 1000)));
    json got = json::array();
    const auto t0 = std::chrono::steady_clock::now();
    for (;;) {
        const int left = ms - (int)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count();
        if (left <= 0) break;
        pollfd pf{fd, POLLIN, 0};
        if (poll(&pf, 1, left) <= 0) continue;
        uint8_t buf[2048];
        sockaddr_in from{};
        socklen_t fl = sizeof from;
        ssize_t n = recvfrom(fd, buf, sizeof buf, 0, (sockaddr*)&from, &fl);
        if (n < 0) continue;
        const int t = (int)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count();
        json e = {{"ms", t}, {"od", std::string(inet_ntoa(from.sin_addr)) + ":" + std::to_string(ntohs(from.sin_port))}, {"hex", bytes_hex(buf, (size_t)n)}};
        if (n >= 4) {
            uint32_t ty = buf[0] | (buf[1] << 8) | (buf[2] << 16) | ((uint32_t)buf[3] << 24);
            e["typ"] = hex_addr(ty);
            const std::string key = bytes_hex(buf, (size_t)n);
            const bool first = g_seen[lport].insert(key).second;
            if (confirm && n >= 9 && buf[8]) {
                uint8_t v[9] = {0x03, 0, 0, 0x10, buf[4], buf[5], buf[6], buf[7], 0};
                sendto(fd, v, 9, 0, (sockaddr*)&from, fl);
                e["potwierdzone"] = true;
            }
            if (pong && ty == 0x10000004) {
                uint8_t v[9] = {0x05, 0, 0, 0x10, 0, 0, 0, 0, 0};
                sendto(fd, v, 9, 0, (sockaddr*)&from, fl);
            }
            if (auto_reply.count(ty) && (!once || first)) {
                const auto rb = expand(auto_reply[ty]);
                sendto(fd, rb.data(), rb.size(), 0, (sockaddr*)&from, fl);
                e["odpowiedz"] = bytes_hex(rb.data(), rb.size());
            }
            if (once && !first && !a.value("powtorzenia", false)) e["powtorzenie"] = true;
        }
        if (!(a.value("bez_powtorzen", false) && e.contains("powtorzenie"))) got.push_back(e);
        if (got.size() >= 200) break;
    }
    j["odebrane"] = got;
    if (a.value("zamknij", false)) { close(fd); g_udp.erase(lport); j["zamkniete"] = true; }
    return json::array({text(j.dump(2))});
}

// 0.4.0 (Etap 194): siec_serwer — serwer UDP w wątku tła (nie kończy się z wywołaniem), żeby oryginał w Wine mógł
// prowadzić z nim długą wymianę (synchronizacja bazy typów: EVENT_TYPE_REQID → EVENT_TYPE_SETID dla każdego typu,
// 0x10028350 czeka na odpowiedź ≤ 5 s). Warstwa UdpServer: Verified na komunikaty pewne (reguły tylko na pierwszą kopię
// numeru), Pong na Ping, Ping co 1 s, ponawianie własnych pewnych co 1 s do Verified. Reguły: wzor (hex, „??” = dowolny
// bajt) od przesunięcia od; odpowiedzi = szablony hex z {NUM} (kolejny numer pewny połączenia), {R:od:dł} (bajty
// prośby), {ID:od:dł} (u32 LE — stały identyfikator dla tych bajtów, od 1), {GRACZ} (u32 numer gracza połączenia, od 2),
// {GRACZ8} (bajt). Dziennik całej wymiany w work/test_mcp/siec/.
struct SrvRule { std::string name; std::vector<int> pat; int off = 0; std::vector<std::string> replies; bool once = false; int hits = 0; };
struct SrvPeer { sockaddr_in addr{}; uint32_t num = 1; int player = 2; std::set<uint32_t> seen;
                 bool polaczony = false;   // 0.4.5: wysłał Connect 0x20000001 (zapytanie z listy serwerów — nie)
                 std::chrono::steady_clock::time_point last_tx{}, last_rx{};
                 std::vector<std::pair<std::vector<uint8_t>, std::string>> queue;   // 0.4.3: czekające komunikaty pewne
                 std::map<uint32_t, std::pair<std::vector<uint8_t>, std::chrono::steady_clock::time_point>> pend; };
struct SrvState {
    std::mutex mu; std::thread th; std::atomic<bool> stop{false}; int fd = -1; int port = 0;
    std::vector<SrvRule> rules; std::vector<SrvPeer> peers; std::map<std::string, uint32_t> ids; uint32_t next_id = 1;
    json log = json::array(); size_t log_read = 0; std::ofstream file; std::chrono::steady_clock::time_point t0;
    int num_start = 1, next_player = 2; bool running = false; std::string ping_mode = "bezczynny"; bool one_at_a_time = true; int delay_ms = 20;
    struct Delayed { std::chrono::steady_clock::time_point due; int peer; std::vector<uint8_t> b; std::string note; };
    std::vector<Delayed> delayed;
};
static SrvState g_srv;
static std::vector<int> srv_pattern(const std::string& h) {
    std::vector<int> out; std::string d;
    for (char c : h) if (isxdigit((unsigned char)c) || c == '?') d += c;
    for (size_t i = 0; i + 1 < d.size(); i += 2) out.push_back(d[i] == '?' ? -1 : std::stoi(d.substr(i, 2), nullptr, 16));
    return out;
}
static void srv_log(const std::string& dir, int peer, const uint8_t* b, size_t n, const std::string& note) {
    const int ms = (int)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - g_srv.t0).count();
    const std::string h = bytes_hex(b, n);
    json e = {{"ms", ms}, {"k", dir}, {"p", peer}, {"hex", h}};
    if (!note.empty()) e["r"] = note;
    g_srv.log.push_back(e);
    if (g_srv.file) g_srv.file << ms << ' ' << dir << ' ' << peer << ' ' << h << (note.empty() ? "" : " #" + note) << '\n' << std::flush;
}
static std::vector<uint8_t> srv_expand(SrvPeer& p, std::string h, const uint8_t* req, size_t rn) {
    std::string out; size_t i = 0;
    auto u32hex = [](uint32_t n) { char b[9]; snprintf(b, sizeof b, "%02x%02x%02x%02x", n & 0xff, (n >> 8) & 0xff, (n >> 16) & 0xff, n >> 24); return std::string(b); };
    while (i < h.size()) {
        if (h[i] != '{') { out += h[i++]; continue; }
        const size_t e = h.find('}', i);
        if (e == std::string::npos) break;
        const std::string tok = h.substr(i + 1, e - i - 1);
        i = e + 1;
        if (tok == "NUM") out += u32hex(p.num++);
        else if (tok == "GRACZ") out += u32hex((uint32_t)p.player);
        else if (tok == "GRACZ8") { char b[3]; snprintf(b, sizeof b, "%02x", p.player & 0xff); out += b; }
        else if (tok.rfind("PLIK:", 0) == 0) {
            // {PLIK:ścieżka:od:dł} — bajty pliku (ścieżka względem katalogu projektu; dł do końca pliku, gdy większa)
            const size_t c3 = tok.rfind(':'), c2 = tok.rfind(':', c3 - 1);
            fs::path fp = tok.substr(5, c2 - 5);
            if (fp.is_relative()) fp = g_cfg.project / fp;
            std::ifstream f(fp, std::ios::binary);
            std::vector<char> buf((std::istreambuf_iterator<char>(f)), {});
            const size_t o = std::stoul(tok.substr(c2 + 1, c3 - c2 - 1)), l = std::stoul(tok.substr(c3 + 1));
            if (o < buf.size()) out += bytes_hex((const uint8_t*)buf.data() + o, std::min(l, buf.size() - o));
        }
        else if (tok.rfind("R:", 0) == 0 || tok.rfind("ID:", 0) == 0) {
            const bool id = tok[0] == 'I';
            const size_t c1 = tok.find(':'), c2 = tok.find(':', c1 + 1);
            const size_t o = std::stoul(tok.substr(c1 + 1, c2 - c1 - 1)), l = std::stoul(tok.substr(c2 + 1));
            std::string sl = (req && o < rn) ? bytes_hex(req + o, std::min(l, rn - o)) : "";
            while (sl.size() < 2 * l) sl += "00";
            if (!id) out += sl;
            else { auto it = g_srv.ids.find(sl); if (it == g_srv.ids.end()) it = g_srv.ids.emplace(sl, g_srv.next_id++).first; out += u32hex(it->second); }
        }
    }
    return hex_bytes(out);
}
// 0.4.3 (Etap 194): komunikaty pewne po jednym — następny dopiero po Verified poprzedniego; klient oryginału w Wine
// gubi komunikaty pewne przychodzące rzutem (MISSION_SET po CONSOLE_VAR potwierdzony, ale nieprzetworzony)
static void srv_send(int pi, const std::vector<uint8_t>& b, const std::string& note) {
    SrvPeer& p = g_srv.peers[pi];
    const bool rel = b.size() >= 9 && b[8] && !(b[0] == 0x03 && b[3] == 0x10);
    if (rel && g_srv.one_at_a_time && !p.pend.empty()) { p.queue.push_back({b, note}); return; }
    sendto(g_srv.fd, b.data(), b.size(), 0, (sockaddr*)&p.addr, sizeof p.addr);
    p.last_tx = std::chrono::steady_clock::now();
    if (b.size() >= 9 && b[8] && !(b[0] == 0x03 && b[3] == 0x10)) {
        const uint32_t num = b[4] | (b[5] << 8) | (b[6] << 16) | ((uint32_t)b[7] << 24);
        p.pend[num] = {b, std::chrono::steady_clock::now()};
    }
    srv_log("<", pi, b.data(), b.size(), note);
}
static void srv_loop() {
    auto last_ping = std::chrono::steady_clock::now();
    while (!g_srv.stop) {
        pollfd pf{g_srv.fd, POLLIN, 0};
        const int r = poll(&pf, 1, 5);
        std::lock_guard<std::mutex> lk(g_srv.mu);
        const auto now = std::chrono::steady_clock::now();
        if (r > 0) {
            uint8_t buf[4096]; sockaddr_in from{}; socklen_t fl = sizeof from;
            const ssize_t n = recvfrom(g_srv.fd, buf, sizeof buf, 0, (sockaddr*)&from, &fl);
            if (n >= 9) {
                int pi = -1;
                for (size_t i = 0; i < g_srv.peers.size(); i++)
                    if (g_srv.peers[i].addr.sin_addr.s_addr == from.sin_addr.s_addr && g_srv.peers[i].addr.sin_port == from.sin_port) pi = (int)i;
                if (pi < 0) { SrvPeer np; np.addr = from; np.num = (uint32_t)g_srv.num_start; np.player = g_srv.next_player++; g_srv.peers.push_back(np); pi = (int)g_srv.peers.size() - 1; }
                SrvPeer& p = g_srv.peers[pi];
                p.last_rx = now;
                if (buf[0] == 0x01 && buf[1] == 0 && buf[2] == 0 && buf[3] == 0x20) p.polaczony = true;
                const uint32_t ty = buf[0] | (buf[1] << 8) | (buf[2] << 16) | ((uint32_t)buf[3] << 24);
                const uint32_t num = buf[4] | (buf[5] << 8) | (buf[6] << 16) | ((uint32_t)buf[7] << 24);
                bool fresh = true;
                std::string note;
                if (ty == 0x10000003) {
                    p.pend.erase(num);
                    if (p.pend.empty() && !p.queue.empty()) {
                        auto nx = p.queue.front(); p.queue.erase(p.queue.begin());
                        srv_send(pi, nx.first, nx.second);
                    }
                }
                else if (buf[8]) {
                    uint8_t v[9] = {0x03, 0, 0, 0x10, buf[4], buf[5], buf[6], buf[7], 0};
                    sendto(g_srv.fd, v, 9, 0, (sockaddr*)&from, fl);
                    fresh = p.seen.insert(num).second;
                    if (!fresh) note = "powtorzenie";
                }
                if (ty == 0x10000004) { uint8_t v[9] = {0x05, 0, 0, 0x10, 0, 0, 0, 0, 0}; sendto(g_srv.fd, v, 9, 0, (sockaddr*)&from, fl); }
                srv_log(">", pi, buf, (size_t)n, note);
                if (fresh) for (auto& ru : g_srv.rules) {
                    if (ru.once && ru.hits) continue;
                    bool ok = (size_t)n >= ru.off + ru.pat.size();
                    for (size_t k = 0; ok && k < ru.pat.size(); k++) if (ru.pat[k] >= 0 && buf[ru.off + k] != ru.pat[k]) ok = false;
                    if (!ok) continue;
                    ru.hits++;
                    // 0.4.4: odpowiedź z opóźnieniem (serwer oryginału odpowiada w kolejnej klatce gry; odpowiedź w tej samej
                    // milisekundzie co prośba zbiega się z podwójnym Verified i awarią klienta w Wine — Etap 194)
                    for (const auto& t : ru.replies) {
                        auto bb = srv_expand(p, t, buf, (size_t)n);
                        if (g_srv.delay_ms > 0) g_srv.delayed.push_back({now + std::chrono::milliseconds(g_srv.delay_ms), pi, bb, ru.name});
                        else srv_send(pi, bb, ru.name);
                    }
                    break;
                }
            }
        }
        for (size_t k = 0; k < g_srv.delayed.size();) {
            if (g_srv.delayed[k].due <= now) {
                auto d = g_srv.delayed[k];
                g_srv.delayed.erase(g_srv.delayed.begin() + k);
                srv_send(d.peer, d.b, d.note);
            } else k++;
        }
        for (size_t i = 0; i < g_srv.peers.size(); i++) for (auto& [num, pr] : g_srv.peers[i].pend)
            if (now - pr.second > std::chrono::milliseconds(1000)) {
                sendto(g_srv.fd, pr.first.data(), pr.first.size(), 0, (sockaddr*)&g_srv.peers[i].addr, sizeof g_srv.peers[i].addr);
                pr.second = now;
            }
        // Ping: „zawsze” co 1 s; „bezczynny” (domyślnie, 0.4.2) — tylko gdy połączenie od 1 s nic nie dostało, od 300 ms nic
        // nie przysłało i nie ma niepotwierdzonych komunikatów pewnych (Ping obok komunikatu pewnego psuje odbiór klienta
        // oryginału: zgubiony SETID, page fault 0x10057913 — Etap 194); „wylacz” — bez Ping.
        // 0.4.5 (Etap 196): Ping tylko do połączeń po Connect. Klient oryginału używa jednego obiektu NfClient do listy
        // serwerów i do gry: 0x100563e0 przy dołączaniu tworzy nowe gniazdo i NOWY wątek odbioru, a stary wątek
        // (0x10056890, zablokowany w recvfrom na gnieździe listy) żyje dalej. Ping do gniazda listy go budzi; od tej chwili
        // czyta [obj+0x24] = nowe gniazdo i oba wątki dzielą bufor [obj+0x30] — stąd podwójne Verified i zgubione
        // komunikaty pewne (zatrzymana kolejka w kolejności, „Failed to verify”). Bez Ping do listy stary wątek śpi.
        if (g_srv.ping_mode == "zawsze" && now - last_ping > std::chrono::milliseconds(1000)) {
            last_ping = now;
            uint8_t v[9] = {0x04, 0, 0, 0x10, 0, 0, 0, 0, 0};
            for (auto& p : g_srv.peers) if (p.polaczony) sendto(g_srv.fd, v, 9, 0, (sockaddr*)&p.addr, sizeof p.addr);
        } else if (g_srv.ping_mode == "bezczynny") {
            uint8_t v[9] = {0x04, 0, 0, 0x10, 0, 0, 0, 0, 0};
            for (auto& p : g_srv.peers)
                if (p.polaczony && p.pend.empty() && now - p.last_tx > std::chrono::milliseconds(1000) && now - p.last_rx > std::chrono::milliseconds(300)) {
                    sendto(g_srv.fd, v, 9, 0, (sockaddr*)&p.addr, sizeof p.addr);
                    p.last_tx = now;
                }
        }
    }
}
static void srv_set_rules(const json& a) {
    g_srv.rules.clear();
    for (const auto& r : a) {
        SrvRule ru; ru.name = r.value("nazwa", ""); ru.pat = srv_pattern(r.value("wzor", "")); ru.off = r.value("od", 0); ru.once = r.value("raz", false);
        if (r.contains("odpowiedzi")) for (const auto& t : r["odpowiedzi"]) ru.replies.push_back(t.get<std::string>());
        g_srv.rules.push_back(ru);
    }
}
static json srv_rules_file(const std::string& path) {
    fs::path fp = path;
    if (fp.is_relative()) fp = g_cfg.project / fp;
    std::ifstream f(fp);
    if (!f) throw std::runtime_error("reguly_plik: brak " + fp.string());
    return json::parse(f);
}
json tool_srv(const json& a) {
    const std::string act = a.value("akcja", "stan");
    json j;
    if (act == "start") {
        if (g_srv.running) throw std::runtime_error("serwer już działa (akcja stop)");
        const int port = a.value("port", 19400);
        int fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
        int one = 1;
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &one, sizeof one);
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
        sockaddr_in me{}; me.sin_family = AF_INET; me.sin_addr.s_addr = htonl(INADDR_ANY); me.sin_port = htons((uint16_t)port);
        if (bind(fd, (sockaddr*)&me, sizeof me) < 0) { close(fd); throw std::runtime_error("bind: " + std::string(strerror(errno))); }
        std::lock_guard<std::mutex> lk(g_srv.mu);
        g_srv.fd = fd; g_srv.port = port; g_srv.stop = false; g_srv.peers.clear(); g_srv.ids.clear(); g_srv.next_id = a.value("id_start", 1);
        g_srv.log = json::array(); g_srv.log_read = 0; g_srv.t0 = std::chrono::steady_clock::now();
        g_srv.num_start = a.value("num_start", 1); g_srv.next_player = a.value("gracz_start", 2);
        g_srv.ping_mode = a.value("ping", std::string("bezczynny"));
        g_srv.one_at_a_time = a.value("po_jednym", true);
        g_srv.delay_ms = a.value("opoznienie_ms", 20);
        g_srv.delayed.clear();
        if (a.contains("reguly")) srv_set_rules(a["reguly"]);
        if (a.contains("reguly_plik")) srv_set_rules(srv_rules_file(a["reguly_plik"].get<std::string>()));
        fs::create_directories(g_cfg.results / "siec");
        const fs::path f = g_cfg.results / "siec" / ("serwer_" + now_stamp() + ".txt");
        g_srv.file.open(f);
        j["dziennik"] = f.string();
        g_srv.running = true;
        g_srv.th = std::thread(srv_loop);
    } else if (act == "stop") {
        if (g_srv.running) { g_srv.stop = true; g_srv.th.join(); close(g_srv.fd); g_srv.file.close(); g_srv.running = false; }
    }
    std::lock_guard<std::mutex> lk(g_srv.mu);
    if (a.contains("reguly") && act != "start") srv_set_rules(a["reguly"]);
    if (a.contains("reguly_plik") && act != "start") srv_set_rules(srv_rules_file(a["reguly_plik"].get<std::string>()));
    if (a.contains("wyslij") && g_srv.running) for (const auto& w : a["wyslij"]) {
        const int to = w.value("do", -1);
        for (size_t i = 0; i < g_srv.peers.size(); i++) if (to < 0 || to == (int)i)
            srv_send((int)i, srv_expand(g_srv.peers[i], w.value("hex", ""), nullptr, 0), "reczne");
    }
    const bool skip = a.value("bez_pingow", true);
    const int maxn = a.value("limit", 300);
    json out = json::array(); int skipped = 0;
    for (; g_srv.log_read < g_srv.log.size(); g_srv.log_read++) {
        const auto& e = g_srv.log[g_srv.log_read];
        const std::string h = e["hex"];
        if (skip && h.size() == 18 && (h.rfind("03000010", 0) == 0 || h.rfind("04000010", 0) == 0 || h.rfind("05000010", 0) == 0)) { skipped++; continue; }
        if ((int)out.size() >= maxn) break;
        out.push_back(e);
    }
    j["dziala"] = g_srv.running;
    j["polaczenia"] = (int)g_srv.peers.size();
    j["pominiete_ping_verified"] = skipped;
    j["pozostalo"] = (int)(g_srv.log.size() - g_srv.log_read);
    json hits = json::object(); for (const auto& r : g_srv.rules) hits[r.name] = r.hits;
    j["reguly_trafienia"] = hits;
    j["identyfikatory"] = (int)g_srv.ids.size();
    j["wpisy"] = out;
    return json::array({text(j.dump(1))});
}

// 0.3.6 (Etap 178): zrzut pamięci gry do pliku — wskazany obszar albo wszystkie obszary zapisywalne < 4 GB; obok indeks
// JSON (adres, rozmiar, przesunięcie w pliku). Wynik w work/test_mcp/pamiec/ (lokalnie, nie do Git).
json tool_mem_dump(const json& a) {
    const pid_t pid = game_mem_pid();
    const fs::path dir = g_cfg.results / "pamiec";
    fs::create_directories(dir);
    const std::string base = a.value("nazwa", std::string("zrzut")) + "_" + now_stamp();
    const fs::path bin = dir / (base + ".bin"), idx = dir / (base + ".json");
    std::vector<std::pair<uint64_t, uint64_t>> want;
    if (a.contains("adres")) {
        const uint64_t ad = parse_addr(a["adres"]);
        const uint64_t n = a.value("dlugosc", uint64_t(1) << 20);
        if (n == 0 || n > (uint64_t(256) << 20)) throw ToolError("dlugosc 1 B … 256 MB");
        want.push_back({ad, ad + n});
    } else {
        for (const auto& r : mem_maps(pid)) {
            if (r.b > (uint64_t(1) << 32) || r.perm.size() < 2 || r.perm[1] != 'w') continue;
            want.push_back({r.a, r.b});
        }
    }
    const std::string f = "/proc/" + std::to_string(pid) + "/mem";
    int fd = ::open(f.c_str(), O_RDONLY);
    if (fd < 0) throw ToolError("open " + f + ": " + std::strerror(errno));
    std::ofstream out(bin, std::ios::binary);
    json regs = json::array();
    uint64_t off = 0, total = 0;
    std::vector<uint8_t> buf;
    for (const auto& [s, e] : want) {
        uint64_t p = s;
        while (p < e) {
            const size_t n = size_t(std::min<uint64_t>(e - p, 1 << 20));
            buf.resize(n);
            const ssize_t r = ::pread(fd, buf.data(), n, off_t(p));
            if (r <= 0) { p += 4096; continue; }
            out.write(reinterpret_cast<const char*>(buf.data()), r);
            json reg = json::object(); reg["adres"] = hex_addr(p); reg["rozmiar"] = uint64_t(r); reg["przesuniecie"] = off; regs.push_back(reg);
            off += uint64_t(r); total += uint64_t(r); p += uint64_t(r);
            if (total > (uint64_t(1) << 30)) break;
        }
    }
    ::close(fd);
    out.close();
    // sąsiednie kawałki scalane w indeksie
    json merged = json::array();
    for (const auto& r : regs) {
        if (!merged.empty()) {
            auto& m = merged.back();
            const uint64_t ma = std::stoull(m["adres"].get<std::string>(), nullptr, 0), ms = m["rozmiar"].get<uint64_t>();
            if (ma + ms == std::stoull(r["adres"].get<std::string>(), nullptr, 0) && m["przesuniecie"].get<uint64_t>() + ms == r["przesuniecie"].get<uint64_t>()) {
                m["rozmiar"] = ms + r["rozmiar"].get<uint64_t>();
                continue;
            }
        }
        merged.push_back(r);
    }
    json moduly = mem_modules_map(pid);
    json ji = json::object(); ji["pid"] = pid; ji["plik"] = bin.string(); ji["obszary"] = merged; ji["moduly"] = moduly;
    std::ofstream(idx) << ji.dump(1);
    json res = json::object(); res["plik"] = bin.string(); res["indeks"] = idx.string(); res["bajty"] = total; res["obszary"] = merged.size();
    return json::array({text(res.dump(2))});
}

json tool_mem_read(const json& a) {
    const pid_t pid = game_mem_pid();
    json trace = json::array();
    uint64_t addr;
    if (a.contains("sciezka")) addr = resolve_path(pid, a["sciezka"], trace);
    else addr = parse_addr(a.at("adres"));
    size_t n = size_t(a.value("dlugosc", 64));
    n = std::min<size_t>(std::max<size_t>(n, 1), 4096);
    auto b = mem_read(pid, addr, n);
    json j;
    j["pid"] = pid;
    j["adres"] = hex_addr(addr);
    if (!trace.empty()) j["sciezka"] = trace;
    std::ostringstream hx;
    json rows = json::array();
    for (size_t i = 0; i < b.size(); i += 16) {
        std::ostringstream o;
        o << hex_addr(addr + i) << ":";
        for (size_t k = i; k < std::min(b.size(), i + 16); ++k) { char t[4]; std::snprintf(t, 4, " %02x", b[k]); o << t; }
        rows.push_back(o.str());
    }
    j["hex"] = rows;
    json vals = json::array();
    for (size_t i = 0; i + 4 <= b.size() && i < 256; i += 4) {
        uint32_t u; float f;
        std::memcpy(&u, &b[i], 4); std::memcpy(&f, &b[i], 4);
        std::ostringstream o;
        o << "+" << hex_addr(i) << " u32=" << hex_addr(u) << " f32=" << f;
        vals.push_back(o.str());
    }
    j["slowa"] = vals;
    return json::array({text(j.dump(2))});
}

json tool_mem_search(const json& a) {
    const pid_t pid = game_mem_pid();
    std::vector<uint8_t> pat;
    if (a.contains("bajty")) {
        std::string h = a["bajty"].get<std::string>();
        h.erase(std::remove_if(h.begin(), h.end(), ::isspace), h.end());
        if (h.size() % 2 || h.empty()) throw ToolError("bajty: parzysta liczba cyfr szesnastkowych");
        for (size_t i = 0; i < h.size(); i += 2) pat.push_back(uint8_t(std::stoul(h.substr(i, 2), nullptr, 16)));
    } else if (a.contains("u32")) {
        uint32_t v = uint32_t(parse_addr(a["u32"])); pat.resize(4); std::memcpy(pat.data(), &v, 4);
    } else if (a.contains("f32")) {
        float v = a["f32"].get<float>(); pat.resize(4); std::memcpy(pat.data(), &v, 4);
    } else throw ToolError("podaj bajty, u32 albo f32");
    const size_t limit = size_t(a.value("limit", 64));
    const bool only_w = a.value("tylko_zapisywalne", true);
    const size_t align = size_t(std::max(1, a.value("wyrownanie", 4)));
    json hits = json::array();
    size_t scanned = 0;
    for (const auto& r : mem_maps(pid)) {
        if (r.b > 0x100000000ull || r.perm.size() < 2 || r.perm[0] != 'r') continue;
        if (only_w && r.perm[1] != 'w') continue;
        for (uint64_t p = r.a; p < r.b && hits.size() < limit; p += 1 << 20) {
            const size_t n = size_t(std::min<uint64_t>(r.b - p, 1 << 20) + (pat.size() - 1));
            std::vector<uint8_t> b;
            try { b = mem_read(pid, p, n); } catch (...) { break; }
            scanned += b.size();
            for (size_t i = 0; i + pat.size() <= b.size() && hits.size() < limit; i += align)
                if (std::memcmp(&b[i], pat.data(), pat.size()) == 0) hits.push_back(hex_addr(p + i));
        }
        if (hits.size() >= limit) break;
    }
    json j = {{"pid", pid}, {"trafienia", hits}, {"przeszukano_B", scanned}};
    return json::array({text(j.dump(2))});
}

json tool_mem_write(const json& a) {
    if (!a.value("potwierdz", false)) throw ToolError("zapis pamięci wymaga potwierdz=true");
    const pid_t pid = game_mem_pid();
    json trace = json::array();
    uint64_t addr;
    if (a.contains("sciezka")) addr = resolve_path(pid, a["sciezka"], trace);
    else addr = parse_addr(a.at("adres"));
    std::vector<uint8_t> data;
    if (a.contains("f32")) { for (const auto& v : a["f32"]) { float f = v.get<float>(); uint8_t t[4]; std::memcpy(t, &f, 4); data.insert(data.end(), t, t + 4); } }
    else {
        std::string h = a.at("bajty").get<std::string>();
        h.erase(std::remove_if(h.begin(), h.end(), ::isspace), h.end());
        for (size_t i = 0; i + 1 < h.size(); i += 2) data.push_back(uint8_t(std::stoul(h.substr(i, 2), nullptr, 16)));
    }
    if (data.empty() || data.size() > 256) throw ToolError("1–256 bajtów");
    auto before = mem_read(pid, addr, data.size());
    const std::string f = "/proc/" + std::to_string(pid) + "/mem";
    int fd = ::open(f.c_str(), O_RDWR);
    if (fd < 0) throw ToolError("open " + f + ": " + std::strerror(errno));
    const ssize_t w = ::pwrite(fd, data.data(), data.size(), off_t(addr));
    const int e = errno;
    ::close(fd);
    if (w != ssize_t(data.size())) throw ToolError(std::string("pwrite: ") + std::strerror(e));
    std::ostringstream o;
    o << "zapisano " << data.size() << " B pod " << hex_addr(addr) << " (było:";
    for (auto c : before) { char t[4]; std::snprintf(t, 4, " %02x", c); o << t; }
    o << ")";
    return json::array({text(o.str())});
}

// ---------------------------------------------------------------- autopilot gracza (Etap 152)
// Sterowanie samolotem gracza przez pamięć gry. Pola AfVehicle z kodu (AfEngine 0x1001e468…0x1001e531: komunikaty
// sterowania zapisują wartość·skala, gdy +0x460 = 0, i przy wartości ≠ 0 zerują licznik spoczynku +0x458/+0x45c):
// +0x440 zmiana przepustnicy, +0x444 przepustnica 0..1, +0x448 ster wysokości, +0x44c lotki (±32·0.043 = ±1.376),
// +0x450 trzecia oś. Stan: +0x194 położenie, +0x1b0 macierz obrotu (wiersze), +0x294 pęd, +0x2a0 moment pędu,
// +0x204 pokój (CcSrtNode +0x110 → +0xf4), +0x464 „na ziemi”, +0x98 wytrzymałość.

struct ApState {
    float pos[3], R[9], p[3], L[3], hp, thr, elev, ail;
    uint32_t room;
    uint8_t ground;
};

static bool ap_read(int fd, uint64_t obj, ApState& s) {
    uint8_t b[0x470];
    if (::pread(fd, b, sizeof(b), off_t(obj)) != ssize_t(sizeof(b))) return false;
    auto f = [&](size_t o) { float v; std::memcpy(&v, b + o, 4); return v; };
    for (int i = 0; i < 3; ++i) { s.pos[i] = f(0x194 + 4 * i); s.p[i] = f(0x294 + 4 * i); s.L[i] = f(0x2a0 + 4 * i); }
    for (int i = 0; i < 9; ++i) s.R[i] = f(0x1b0 + 4 * i);
    s.hp = f(0x98); s.thr = f(0x444); s.elev = f(0x448); s.ail = f(0x44c);
    std::memcpy(&s.room, b + 0x204, 4);
    s.ground = b[0x464];
    return true;
}

static void ap_wf(int fd, uint64_t a, float v) { (void)!::pwrite(fd, &v, 4, off_t(a)); }

// obiekt gracza: AirCraft (tablica metod 0x1000d4d0 względem bazy AirCraft.type) z bajtem +0x460 = 0
static uint64_t ap_find_player(pid_t pid, int fd, json& info) {
    uint64_t base = 0;
    for (const auto& r : mem_maps(pid)) {
        std::string low = r.path;
        std::transform(low.begin(), low.end(), low.begin(), ::tolower);
        if (low.find("aircraft.type") != std::string::npos && (base == 0 || r.a < base)) base = r.a;
    }
    if (!base) throw ToolError("AirCraft.type nie jest wczytany (misja nie działa?)");
    const uint32_t vt = uint32_t(base + 0xd4d0);
    json cands = json::array();
    uint64_t player = 0;
    std::vector<uint8_t> buf(1 << 20);
    for (const auto& r : mem_maps(pid)) {
        if (r.perm.size() < 2 || r.perm[1] != 'w' || r.b > 0x100000000ULL) continue;
        for (uint64_t p = r.a; p < r.b; p += buf.size()) {
            const size_t n = size_t(std::min<uint64_t>(buf.size(), r.b - p));
            const ssize_t got = ::pread(fd, buf.data(), n, off_t(p));
            if (got <= 0) break;
            for (size_t i = 0; i + 4 <= size_t(got); i += 4) {
                uint32_t v; std::memcpy(&v, &buf[i], 4);
                if (v != vt) continue;
                uint8_t flag = 1;
                (void)!::pread(fd, &flag, 1, off_t(p + i + 0x460));
                float pp[3] = {0, 0, 0};
                (void)!::pread(fd, pp, 12, off_t(p + i + 0x194));
                char cb[96];
                std::snprintf(cb, sizeof cb, " poz=(%.2f, %.2f, %.2f)", pp[0], pp[1], pp[2]);
                cands.push_back(hex_addr(p + i) + (flag == 0 ? " (+0x460=0)" : "") + cb);
                if (flag == 0 && !player) player = p + i;
            }
        }
    }
    info["kandydaci"] = cands;
    if (!player) throw ToolError("nie znaleziono samolotu gracza (+0x460 = 0); kandydaci: " + cands.dump());
    return player;
}

// ---- antykolizja autopilota (Etap 154): geometria kolizji poziomu z danych portu
// godot/converted/collision/<świat>.json (BSP pokoi bez portali + obiekty z trójkątami), układ Godota → gra (z = −z).
struct ApWorld {
    std::vector<std::array<float, 9>> tris;
    float cell = 1.0f;
    std::unordered_map<int64_t, std::vector<int>> grid;
    mutable std::vector<int> stamp;
    mutable int gen = 0;
    static int64_t key(int x, int y, int z) { return (int64_t(x + 4096) << 42) ^ (int64_t(y + 4096) << 21) ^ int64_t(z + 4096); }
    void add(const float* t) {
        const int id = int(tris.size());
        std::array<float, 9> a; std::copy(t, t + 9, a.begin()); tris.push_back(a);
        int lo[3], hi[3];
        for (int k = 0; k < 3; ++k) {
            lo[k] = int(std::floor(std::min({t[k], t[3 + k], t[6 + k]}) / cell));
            hi[k] = int(std::floor(std::max({t[k], t[3 + k], t[6 + k]}) / cell));
        }
        for (int x = lo[0]; x <= hi[0]; ++x) for (int y = lo[1]; y <= hi[1]; ++y) for (int z = lo[2]; z <= hi[2]; ++z) grid[key(x, y, z)].push_back(id);
    }
    // najbliższe trafienie odcinka o + d·[0, L] (d jednostkowy); Möller–Trumbore, obie strony
    float ray(const float o[3], const float d[3], float L) const {
        if (stamp.size() != tris.size()) stamp.assign(tris.size(), 0);
        if (++gen == 0x7fffffff) { std::fill(stamp.begin(), stamp.end(), 0); gen = 1; }
        float best = L;
        const float step = cell * 0.25f;
        int pc[3] = {INT32_MIN, 0, 0};
        for (float s = 0; s <= L + step; s += step) {
            int c[3];
            for (int k = 0; k < 3; ++k) c[k] = int(std::floor((o[k] + d[k] * std::min(s, L)) / cell));
            if (c[0] == pc[0] && c[1] == pc[1] && c[2] == pc[2]) continue;
            std::copy(c, c + 3, pc);
            auto it = grid.find(key(c[0], c[1], c[2]));
            if (it == grid.end()) continue;
            for (int id : it->second) {
                if (stamp[id] == gen) continue;
                stamp[id] = gen;
                const auto& T = tris[id];
                const float e1[3] = {T[3] - T[0], T[4] - T[1], T[5] - T[2]}, e2[3] = {T[6] - T[0], T[7] - T[1], T[8] - T[2]};
                const float p[3] = {d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0]};
                const float det = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2];
                if (std::fabs(det) < 1e-9f) continue;
                const float inv = 1.0f / det;
                const float tv[3] = {o[0] - T[0], o[1] - T[1], o[2] - T[2]};
                const float u = (tv[0] * p[0] + tv[1] * p[1] + tv[2] * p[2]) * inv;
                if (u < 0 || u > 1) continue;
                const float q[3] = {tv[1] * e1[2] - tv[2] * e1[1], tv[2] * e1[0] - tv[0] * e1[2], tv[0] * e1[1] - tv[1] * e1[0]};
                const float v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) * inv;
                if (v < 0 || u + v > 1) continue;
                const float tt = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) * inv;
                if (tt > 1e-4f && tt < best) best = tt;
            }
            if (s > best) break;
        }
        return best;
    }
};

static std::shared_ptr<ApWorld> ap_world(const std::string& name, const std::vector<std::string>& skip, json& info) {
    static std::map<std::string, std::shared_ptr<ApWorld>> cache;
    std::string ck = name;
    for (const auto& s : skip) ck += "|" + s;
    if (cache.count(ck)) { info["antykolizja"]["trojkaty"] = cache[ck]->tris.size(); return cache[ck]; }
    const fs::path f = g_cfg.project / "godot" / "converted" / "collision" / (name + ".json");
    std::ifstream in(f);
    if (!in) throw ToolError("brak geometrii kolizji " + f.string());
    json j = json::parse(in);
    auto w = std::make_shared<ApWorld>();
    auto add_list = [&](const json& tr, const json* portal) {
        const size_t n = tr.size() / 9;
        for (size_t i = 0; i < n; ++i) {
            if (portal && i < portal->size() && (*portal)[i].get<int>() >= 0) continue;
            float t[9];
            for (int k = 0; k < 9; ++k) t[k] = tr[i * 9 + k].get<float>();
            t[2] = -t[2]; t[5] = -t[5]; t[8] = -t[8];
            w->add(t);
        }
    };
    for (const char* key : {"static", "portal_bsp"})
        for (const auto& r : j[key]) add_list(r["tris"], &r["portal"]);
    int skipped = 0;
    for (const auto& o : j["objects"]) {
        if (!o.contains("tris") || !o.value("collide", true)) continue;
        const std::string nm = o.value("name", std::string()) + " " + o.value("chain", std::string());
        bool sk = false;
        for (const auto& s : skip) if (!s.empty() && nm.find(s) != std::string::npos) sk = true;
        if (sk) { ++skipped; continue; }
        add_list(o["tris"], nullptr);
    }
    info["antykolizja"]["trojkaty"] = w->tris.size();
    info["antykolizja"]["pominiete_obiekty"] = skipped;
    cache[ck] = w;
    return w;
}

// przeszukanie obszarów [a, b) w poszukiwaniu u32 = vt; zwraca adresy i (opcjonalnie) obszary z trafieniami
static std::vector<uint64_t> ap_scan(int fd, const std::vector<std::pair<uint64_t, uint64_t>>& regs, uint32_t vt,
                                     std::vector<std::pair<uint64_t, uint64_t>>* hit_regs) {
    std::vector<uint64_t> out;
    std::vector<uint8_t> buf(1 << 20);
    for (const auto& [ra, rb] : regs) {
        bool hit = false;
        for (uint64_t p = ra; p < rb; p += buf.size()) {
            const size_t n = size_t(std::min<uint64_t>(buf.size(), rb - p));
            const ssize_t got = ::pread(fd, buf.data(), n, off_t(p));
            if (got <= 0) break;
            for (size_t i = 0; i + 4 <= size_t(got); i += 4) {
                uint32_t v; std::memcpy(&v, &buf[i], 4);
                if (v == vt) { out.push_back(p + i); hit = true; }
            }
        }
        if (hit && hit_regs) hit_regs->push_back({ra, rb});
    }
    return out;
}

static float ap_clamp(float v, float a) { return std::max(-a, std::min(a, v)); }
static float ap_wrap(float a) { while (a > float(M_PI)) a -= 2 * float(M_PI); while (a < -float(M_PI)) a += 2 * float(M_PI); return a; }

json tool_autopilot(const json& a) {
    const pid_t pid = game_mem_pid();
    const std::string mode = a.value("tryb", "log");
    const double dur = std::clamp(a.value("czas_s", 15.0), 0.1, 110.0);
    const int period_ms = std::clamp(a.value("okres_ms", 10), 2, 200);
    const std::string mf = "/proc/" + std::to_string(pid) + "/mem";
    int fd = ::open(mf.c_str(), O_RDWR);
    if (fd < 0) throw ToolError("open " + mf + ": " + std::strerror(errno));
    json info = json::object();
    uint64_t obj = 0;
    try { obj = a.contains("adres") ? parse_addr(a["adres"]) : ap_find_player(pid, fd, info); }
    catch (...) { ::close(fd); throw; }
    info["gracz"] = hex_addr(obj);
    // parametry regulatora (tryb trasa)
    const float s_ail = a.value("znak_lotek", 1.0f), s_elev = a.value("znak_wysokosci", 1.0f);
    const float kp_r = a.value("kp_przechyl", 1.5f), kd_r = a.value("kd_przechyl", 0.3f);
    const float kp_p = a.value("kp_pochylenie", 2.0f), kd_p = a.value("kd_pochylenie", 0.4f);
    const float k_yaw = a.value("k_kurs", 1.2f), max_roll = a.value("max_przechyl", 0.6f), max_pitch = a.value("max_pochylenie", 0.35f);
    const float max_ctl = a.value("max_ster", 1.376f), radius = a.value("promien", 0.6f);
    const float thr_fix = a.value("przepustnica", 1.0f);
    const float ff_r = a.value("ff_przechyl", 1.6f), v_start = a.value("v_start", 2.0f), roll_rec = a.value("przechyl_awaryjny", 1.2f);
    const float hp_hold = a.value("wytrzymalosc", 0.0f), min_y = a.value("min_y", -1e9f);
    const float shot_ang = a.value("kat_strzalu", 0.12f), shot_rng = a.value("zasieg", 10.0f), v_bullet = a.value("v_pocisku", 15.0f);
    const int scan_ms = std::clamp(a.value("skan_ms", 500), 100, 5000);
    const std::string fire_key = a.value("klawisz_strzalu", std::string("p"));
    const bool log_all = a.value("wszystkie", mode == "walka");
    const uint64_t target_fixed = a.contains("cel") ? parse_addr(a["cel"]) : 0;
    // antykolizja (Etap 154)
    std::shared_ptr<ApWorld> world;
    const bool ak_on = a.contains("swiat") && a.value("antykolizja", true);
    const float ak_look = a.value("unik_s", 1.2f), ak_clear = a.value("odstep", 0.7f), ak_k = a.value("k_unik", 1.5f);
    if (ak_on) {
        std::vector<std::string> skip;
        if (a.contains("pomin")) for (const auto& v : a["pomin"]) skip.push_back(v.get<std::string>());
        try { world = ap_world(a["swiat"].get<std::string>(), skip, info); }
        catch (...) { ::close(fd); throw; }
    }
    int ak_steps = 0; float ak_max = 0; float ak_last = 0;
    // strzał w trasie (Etap 154): po zaliczeniu punktu k z listy strzal_punkty klawisz strzału przez strzal_s
    std::set<int> fire_at;
    if (a.contains("strzal_punkty")) for (const auto& v : a["strzal_punkty"]) fire_at.insert(v.get<int>());
    const double fire_s = a.value("strzal_s", 0.8);
    double fire_until = -1;
    const float v_target = a.value("predkosc", 0.0f), k_v = a.value("k_predkosc", 0.5f);
    std::vector<std::array<float, 3>> wps;
    if (a.contains("punkty")) for (const auto& w : a["punkty"]) wps.push_back({w.at(0).get<float>(), w.at(1).get<float>(), w.at(2).get<float>()});
    json sched = a.value("harmonogram", json::array());
    if (mode == "trasa" && wps.empty()) { ::close(fd); throw ToolError("tryb trasa wymaga punktów"); }
    // inne samoloty (Etap 154): pełne przeszukanie raz, potem tylko obszary z trafieniami co scan_ms
    uint32_t vt_air = 0;
    std::vector<std::pair<uint64_t, uint64_t>> air_regs;
    std::vector<uint64_t> others;
    if (log_all || mode == "walka") {
        uint64_t base = 0;
        std::vector<std::pair<uint64_t, uint64_t>> all;
        for (const auto& r : mem_maps(pid)) {
            std::string low = r.path;
            std::transform(low.begin(), low.end(), low.begin(), ::tolower);
            if (low.find("aircraft.type") != std::string::npos && (base == 0 || r.a < base)) base = r.a;
            if (r.perm.size() >= 2 && r.perm[1] == 'w' && r.b <= 0x100000000ULL) all.push_back({r.a, r.b});
        }
        vt_air = uint32_t(base + 0xd4d0);
        for (uint64_t o : ap_scan(fd, all, vt_air, &air_regs)) if (o != obj) others.push_back(o);
    }
    std::map<uint64_t, std::array<float, 4>> oth_prev;   // poprzednie położenie i czas
    std::map<uint64_t, std::array<float, 3>> oth_vel;
    std::ofstream out2;
    if (log_all) {
        const fs::path f2 = g_cfg.results / "logi" / (a.value("nazwa", std::string("lot")) + "_inne_" + now_stamp() + ".csv");
        out2.open(f2);
        out2 << "t,adres,x,y,z,wytrz,pokoj,flaga460\n";
        info["plik_inne"] = f2.string();
    }
    bool fire_down = false;
    auto set_fire = [&](bool on) {
        if (on == fire_down) return;
        fire_down = on;
        run({"xdotool", on ? "keydown" : "keyup", fire_key}, 2);
    };
    if (mode == "walka" || a.contains("harmonogram") || a.contains("strzal_punkty")) { try { Geometry g = require_window(); activate(g.wid); } catch (...) {} }
    double last_scan = 0;
    json seen = json::object();
    // plik zapisu
    const fs::path logf = g_cfg.results / "logi" / (a.value("nazwa", std::string("lot")) + "_" + now_stamp() + ".csv");
    std::ofstream out(logf);
    // 0.3.5 (Etap 159): dodatkowe pola obiektu w zapisie — "0x414" (u32) albo "0x2f4:f" (f32)
    std::vector<std::pair<uint32_t, bool>> extra;
    if (a.contains("pola"))
        for (const auto& e : a["pola"]) {
            std::string f = e.get<std::string>();
            const bool fl = f.size() > 2 && f.substr(f.size() - 2) == ":f";
            if (fl) f.resize(f.size() - 2);
            extra.emplace_back(uint32_t(std::stoul(f, nullptr, 0)), fl);
        }
    out << "t,x,y,z,r00,r01,r02,r10,r11,r12,r20,r21,r22,px,py,pz,Lx,Ly,Lz,ziemia,pokoj,wytrz,przep,wys,lotki,punkt,cel_przech,cel_poch,unik";
    for (const auto& [o, fl] : extra) { char b[24]; std::snprintf(b, sizeof b, ",p%x%s", o, fl ? "f" : ""); out << b; }
    out << "\n";
    out << std::setprecision(6);
    using clk = std::chrono::steady_clock;
    const auto t0 = clk::now();
    auto next = t0;
    ApState s{}, prev{};
    bool have_prev = false;
    float roll_prev = 0, pitch_prev = 0, rr = 0, pr = 0, speed = 0, thr_cmd = thr_fix;
    size_t wi = 0, n = 0;
    bool lost = false;
    json marks = json::array();
    double last_mark = -1;
    while (true) {
        const double t = std::chrono::duration<double>(clk::now() - t0).count();
        if (t > dur) break;
        if (!ap_read(fd, obj, s)) { lost = true; break; }
        if (hp_hold > 0) ap_wf(fd, obj + 0x98, hp_hold);
        if (vt_air && t - last_scan >= scan_ms / 1000.0) {
            last_scan = t;
            std::vector<uint64_t> fresh;
            for (uint64_t o : ap_scan(fd, air_regs, vt_air, nullptr)) if (o != obj) fresh.push_back(o);
            others.swap(fresh);
        }
        struct Oth { uint64_t a; float p[3], hp; uint32_t room; uint8_t fl; };
        std::vector<Oth> oth;
        for (uint64_t o : others) {
            uint8_t b[0x470];
            if (::pread(fd, b, sizeof(b), off_t(o)) != ssize_t(sizeof(b))) continue;
            uint32_t v; std::memcpy(&v, b, 4);
            if (v != vt_air) continue;   // obiekt zwolniony
            Oth q{}; q.a = o;
            std::memcpy(q.p, b + 0x194, 12); std::memcpy(&q.hp, b + 0x98, 4); std::memcpy(&q.room, b + 0x204, 4); q.fl = b[0x460];
            oth.push_back(q);
            auto it = oth_prev.find(o);
            if (it != oth_prev.end() && t - it->second[3] > 0.05) {
                const float dt2 = float(t - it->second[3]);
                std::array<float, 3> vv{(q.p[0] - it->second[0]) / dt2, (q.p[1] - it->second[1]) / dt2, (q.p[2] - it->second[2]) / dt2};
                auto& ov = oth_vel[o];
                for (int i = 0; i < 3; ++i) ov[i] = 0.7f * ov[i] + 0.3f * vv[i];
                it->second = {q.p[0], q.p[1], q.p[2], float(t)};
            } else if (it == oth_prev.end()) oth_prev[o] = {q.p[0], q.p[1], q.p[2], float(t)};
            const std::string key = hex_addr(o);
            if (!seen.contains(key)) {
                char sb[120]; std::snprintf(sb, sizeof sb, "t=%.2f poz=(%.2f, %.2f, %.2f) wytrz=%.1f", t, q.p[0], q.p[1], q.p[2], q.hp);
                seen[key] = {{"pierwszy", sb}};
            }
            char eb[120]; std::snprintf(eb, sizeof eb, "t=%.2f poz=(%.2f, %.2f, %.2f) wytrz=%.1f", t, q.p[0], q.p[1], q.p[2], q.hp);
            seen[key]["ostatni"] = eb;
            if (log_all) out2 << t << ',' << key << ',' << q.p[0] << ',' << q.p[1] << ',' << q.p[2] << ',' << q.hp << ",0x" << std::hex << q.room << std::dec << ',' << int(q.fl) << '\n';
        }
        const float* X = s.R; const float* Y = s.R + 3; const float* Z = s.R + 6;
        const float roll = std::atan2(X[1], Y[1]);
        const float pitch = std::asin(std::clamp(Z[1], -1.0f, 1.0f));
        if (have_prev) {
            const float dt = float(period_ms) / 1000.0f;
            rr = 0.7f * rr + 0.3f * ap_wrap(roll - roll_prev) / dt;
            pr = 0.7f * pr + 0.3f * (pitch - pitch_prev) / dt;
            float d2 = 0; for (int i = 0; i < 3; ++i) d2 += (s.pos[i] - prev.pos[i]) * (s.pos[i] - prev.pos[i]);
            speed = 0.8f * speed + 0.2f * std::sqrt(d2) / dt;
        }
        float roll_des = 0, pitch_des = 0;
        bool drive = false;
        float c_thr = -1, c_elev = 0, c_ail = 0;
        bool set_thr = false, set_elev = false, set_ail = false;
        if (mode == "harmonogram") {
            bool want_fire = fire_down;
            for (const auto& st : sched) {
                if (st.value("t", 0.0) > t) break;
                if (st.contains("przepustnica")) { c_thr = st["przepustnica"].get<float>(); set_thr = true; }
                if (st.contains("wysokosc")) { c_elev = st["wysokosc"].get<float>(); set_elev = true; }
                if (st.contains("lotki")) { c_ail = st["lotki"].get<float>(); set_ail = true; }
                if (st.contains("strzal")) want_fire = st["strzal"].get<bool>();
            }
            drive = set_thr || set_elev || set_ail;
            set_fire(want_fire);
        } else if (mode == "trasa" || mode == "walka") {
            bool have_tgt = false;
            float aim[3] = {0, 0, 0};
            if (mode == "walka") {
                float best = 1e30f;
                for (const auto& q : oth) {
                    if (q.hp <= 0) continue;
                    if (target_fixed && q.a != target_fixed) continue;
                    float d2 = 0; for (int i = 0; i < 3; ++i) d2 += (q.p[i] - s.pos[i]) * (q.p[i] - s.pos[i]);
                    if (d2 < best) {
                        best = d2; have_tgt = true;
                        const float tf = std::sqrt(d2) / std::max(v_bullet, 1.0f);
                        const auto& ov = oth_vel[q.a];
                        for (int i = 0; i < 3; ++i) aim[i] = q.p[i] + ov[i] * tf;
                    }
                }
                if (!have_tgt && wps.empty()) { set_fire(false); }
            }
            if (mode == "walka" && have_tgt) {
                // jeden „punkt” = punkt wyprzedzenia; zaliczanie punktów trasy wyłączone
                wps.assign(1, {aim[0], aim[1], aim[2]});
                wi = 0;
                float d[3]; for (int i = 0; i < 3; ++i) d[i] = aim[i] - s.pos[i];
                const float dl = std::sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
                const float cosang = (d[0] * Z[0] + d[1] * Z[1] + d[2] * Z[2]) / std::max(dl, 1e-6f);
                set_fire(dl < shot_rng && std::acos(std::clamp(cosang, -1.0f, 1.0f)) < shot_ang);
            } else if (mode == "walka") {
                set_fire(false);
                if (wps.empty()) { wps.assign(1, {s.pos[0] + Z[0] * 5, s.pos[1], s.pos[2] + Z[2] * 5}); wi = 0; }
            }
            while (mode == "trasa" && wi < wps.size()) {
                float d2 = 0; for (int i = 0; i < 3; ++i) d2 += (wps[wi][i] - s.pos[i]) * (wps[wi][i] - s.pos[i]);
                if (std::sqrt(d2) > radius) break;
                marks.push_back({{"punkt", wi}, {"t", t}});
                if (fire_at.count(int(wi))) fire_until = t + fire_s;
                ++wi;
            }
            if (mode == "trasa" && !fire_at.empty()) set_fire(t < fire_until);
            if (wi >= wps.size()) { if (mode == "walka") wi = 0; else break; }
            float d[3]; for (int i = 0; i < 3; ++i) d[i] = wps[wi][i] - s.pos[i];
            const float dx = d[0] * X[0] + d[1] * X[1] + d[2] * X[2];
            const float dz = d[0] * Z[0] + d[1] * Z[1] + d[2] * Z[2];
            const float yaw_err = std::atan2(dx, dz);
            const bool rolling = s.ground && speed < v_start;   // rozbieg: tylko gaz (lotki na ziemi skręcają)
            roll_des = ap_clamp(-k_yaw * yaw_err, max_roll);
            if (std::fabs(roll) > roll_rec) roll_des = 0;       // wyprowadzenie z dużego przechylenia
            const float hd = std::sqrt(d[0] * d[0] + d[2] * d[2]);
            pitch_des = ap_clamp(std::atan2(d[1], std::max(hd, 0.3f)), max_pitch);
            if (s.pos[1] < min_y) pitch_des = std::max(pitch_des, 0.3f);
            ak_last = 0;
            if (world && !rolling) {
                // kierunek lotu: pęd (gdy szybko) albo nos
                float f[3]; const float pl = std::sqrt(s.p[0] * s.p[0] + s.p[1] * s.p[1] + s.p[2] * s.p[2]);
                if (speed > 0.5f && pl > 1e-3f) for (int i = 0; i < 3; ++i) f[i] = s.p[i] / pl; else for (int i = 0; i < 3; ++i) f[i] = Z[i];
                const float L = std::clamp(speed * ak_look, 1.2f, 5.0f);
                float uh[3] = {-f[0] * f[1], 1 - f[1] * f[1], -f[2] * f[1]};   // „góra” prostopadła do f
                { const float n = std::sqrt(uh[0] * uh[0] + uh[1] * uh[1] + uh[2] * uh[2]); if (n > 1e-4f) for (float& v : uh) v /= n; else { uh[0] = 0; uh[1] = 1; uh[2] = 0; } }
                const float c35 = std::cos(0.61f), s35 = std::sin(0.61f), c30 = std::cos(0.52f), s30 = std::sin(0.52f);
                auto yawr = [&](float sg, float out_[3]) { out_[0] = f[0] * c35 + sg * f[2] * s35; out_[1] = f[1]; out_[2] = -sg * f[0] * s35 + f[2] * c35; };
                struct Fe { float d[3]; float len, wgt; };
                std::vector<Fe> fe;
                fe.push_back({{f[0], f[1], f[2]}, L, 1.0f});
                { Fe e{}; yawr(1, e.d); e.len = 0.8f * L; e.wgt = 0.8f; fe.push_back(e); }
                { Fe e{}; yawr(-1, e.d); e.len = 0.8f * L; e.wgt = 0.8f; fe.push_back(e); }
                { Fe e{}; for (int i = 0; i < 3; ++i) e.d[i] = f[i] * c30 + uh[i] * s30; e.len = 0.8f * L; e.wgt = 0.8f; fe.push_back(e); }
                { Fe e{}; for (int i = 0; i < 3; ++i) e.d[i] = f[i] * c30 - uh[i] * s30; e.len = 0.8f * L; e.wgt = 0.8f; fe.push_back(e); }
                fe.push_back({{0, 1, 0}, ak_clear + 0.3f, 1.0f});
                fe.push_back({{0, -1, 0}, ak_clear + 0.3f, 1.0f});
                fe.push_back({{X[0], 0, X[2]}, ak_clear + 0.2f, 0.7f});
                fe.push_back({{-X[0], 0, -X[2]}, ak_clear + 0.2f, 0.7f});
                float A[3] = {0, 0, 0}, wmax = 0, dist[9];
                for (size_t k = 0; k < fe.size(); ++k) {
                    float dd[3]; float n = std::sqrt(fe[k].d[0] * fe[k].d[0] + fe[k].d[1] * fe[k].d[1] + fe[k].d[2] * fe[k].d[2]);
                    for (int i = 0; i < 3; ++i) dd[i] = fe[k].d[i] / std::max(n, 1e-6f);
                    const float h = world->ray(s.pos, dd, fe[k].len);
                    dist[k] = h;
                    if (h < fe[k].len) {
                        const float w = (1 - h / fe[k].len) * fe[k].wgt;
                        for (int i = 0; i < 3; ++i) A[i] -= dd[i] * w;
                        wmax = std::max(wmax, w);
                    }
                }
                if (wmax > 0) {
                    const float an = std::sqrt(A[0] * A[0] + A[1] * A[1] + A[2] * A[2]);
                    float lat = 0, ver = 0;
                    if (an > 1e-5f) { lat = (A[0] * X[0] + A[1] * X[1] + A[2] * X[2]) / an; ver = A[1] / an; }
                    // czołowo w przeszkodę: skręt w stronę wolniejszego promienia bocznego (1 = +35°, 2 = −35°)
                    const float front = dist[0] < fe[0].len ? 1 - dist[0] / fe[0].len : 0;
                    if (front > 0.4f && std::fabs(lat) < 0.3f) {
                        const float rdx = fe[1].d[0] * X[0] + fe[1].d[2] * X[2];   // czy +35° leży po prawej
                        const bool right_free = (dist[1] >= dist[2]) == (rdx > 0);
                        lat = right_free ? 1.0f : -1.0f;
                        ver = std::max(ver, 0.3f);
                    }
                    const float a_ = std::clamp(wmax * ak_k, 0.0f, 1.0f);
                    const float roll_av = ap_clamp(-2.0f * lat, max_roll), pitch_av = ap_clamp(1.5f * ver, max_pitch);
                    roll_des = (1 - a_) * roll_des + a_ * roll_av;
                    pitch_des = (1 - a_) * pitch_des + a_ * pitch_av;
                    ak_last = a_;
                    if (a_ > 0.3f) ++ak_steps;
                    ak_max = std::max(ak_max, a_);
                }
            }
            if (rolling) { roll_des = 0; pitch_des = 0; c_ail = 0; c_elev = 0; }
            else {
                // lotki ustawiają kąt przechylenia (≈ 0.63 rad na jednostkę, pomiar Etap 152) → sprzężenie w przód + PD
                c_ail = ap_clamp(s_ail * (ff_r * roll_des + kp_r * ap_wrap(roll_des - roll) - kd_r * rr), max_ctl);
                c_elev = ap_clamp(s_elev * (kp_p * (pitch_des - pitch) - kd_p * pr), max_ctl);
            }
            if (v_target > 0) thr_cmd = std::clamp(thr_cmd + k_v * (v_target - speed) * float(period_ms) / 1000.0f, 0.0f, 1.0f);
            c_thr = thr_cmd;
            set_thr = set_elev = set_ail = drive = true;
        }
        if (drive) {
            if (set_thr) { ap_wf(fd, obj + 0x444, std::clamp(c_thr, 0.0f, 1.0f)); ap_wf(fd, obj + 0x440, 0.0f); }
            if (set_elev) ap_wf(fd, obj + 0x448, c_elev);
            if (set_ail) ap_wf(fd, obj + 0x44c, c_ail);
            const uint64_t z = 0; (void)!::pwrite(fd, &z, 8, off_t(obj + 0x458));
        }
        out << t;
        for (float v : s.pos) out << ',' << v;
        for (float v : s.R) out << ',' << v;
        for (float v : s.p) out << ',' << v;
        for (float v : s.L) out << ',' << v;
        out << ',' << int(s.ground) << ",0x" << std::hex << s.room << std::dec << ',' << s.hp << ',' << s.thr << ',' << s.elev << ',' << s.ail
            << ',' << wi << ',' << roll_des << ',' << pitch_des << ',' << ak_last;
        for (const auto& [o, fl] : extra) {
            uint32_t w = 0; (void)!::pread(fd, &w, 4, off_t(obj + o));
            if (fl) { float f; std::memcpy(&f, &w, 4); out << ',' << f; } else out << ',' << w;
        }
        out << '\n';
        if (t - last_mark >= 1.0) {
            last_mark = t;
            char line[200];
            std::snprintf(line, sizeof line, "t=%.2f poz=(%.2f, %.2f, %.2f) przechyl=%.2f pochyl=%.2f v=%.2f ziemia=%d wytrz=%.1f punkt=%zu",
                          t, s.pos[0], s.pos[1], s.pos[2], roll, pitch, speed, int(s.ground), s.hp, wi);
            marks.push_back(line);
        }
        prev = s; have_prev = true; roll_prev = roll; pitch_prev = pitch; ++n;
        next += std::chrono::milliseconds(period_ms);
        std::this_thread::sleep_until(next);
    }
    set_fire(false);
    if (world) { info["antykolizja"]["kroki_unik"] = ak_steps; info["antykolizja"]["max"] = ak_max; }
    if (out2.is_open()) out2.close();
    if (vt_air) info["samoloty"] = seen;
    if (mode != "log" && !lost && !a.value("zostaw_stery", false)) { ap_wf(fd, obj + 0x448, 0.0f); ap_wf(fd, obj + 0x44c, 0.0f); }
    ::close(fd);
    out.close();
    info["probki"] = n;
    info["plik"] = logf.string();
    info["utracony_obiekt"] = lost;
    info["punkt_koncowy"] = wi;
    info["koniec"] = {{"poz", {s.pos[0], s.pos[1], s.pos[2]}}, {"ziemia", int(s.ground)}, {"wytrz", s.hp}, {"pokoj", hex_addr(s.room)}};
    info["przebieg"] = marks;
    return json::array({text(info.dump(2))});
}

// ---------------------------------------------------------------- rejestr narzędzi

struct Tool { std::string name, desc; json schema; json (*fn)(const json&); };

json props(std::initializer_list<std::pair<const char*, json>> p, std::vector<std::string> req = {}) {
    json o = {{"type", "object"}, {"properties", json::object()}};
    for (const auto& [k, v] : p) o["properties"][k] = v;
    if (!req.empty()) o["required"] = req;
    return o;
}
json T(const char* type, const char* d) { return {{"type", type}, {"description", d}}; }

const std::vector<Tool>& tools() {
    static const std::vector<Tool> t = {
        {"info", "Konfiguracja serwera, ścieżki gry i kopii roboczej, wykryte narzędzia (wine, xdotool, import/spectacle, Godot) i zmienne sesji graficznej.",
         props({}), tool_info},
        {"kopia_przygotuj", "Tworzy/odświeża kopię roboczą gry (work/gra_kopia, z prefiksem Wine) i ustawia w jej system.ini rozdzielczość oraz język. Oryginalna instalacja nie jest zmieniana.",
         props({{"odswiez", T("boolean", "skopiuj ponownie z oryginału (domyślnie false)")},
                {"szerokosc", T("integer", "domyślnie z konfiguracji (1024)")}, {"wysokosc", T("integer", "domyślnie 768")},
                {"jezyk", T("string", "Polski | English | ... (domyślnie bez zmian)")}}), tool_copy},
        {"gra_uruchom", "Uruchamia Dogfighter.exe w Wine na kopii roboczej (pulpit wirtualny o rozdzielczości gry) i czeka na okno; domyślnie zwraca zrzut. tryb=lutris uruchamia ORYGINAŁ przez Lutris (wymaga lutris_id).",
         props({{"tryb", T("string", "wine (domyślnie) | lutris")}, {"pulpit_wirtualny", T("boolean", "domyślnie z konfiguracji (true)")},
                {"czekaj_s", T("number", "maks. czas oczekiwania na okno (30)")}, {"zrzut_po", T("boolean", "zrzut po starcie (true)")},
                {"opoznienie_s", T("number", "opóźnienie przed zrzutem (3)")}}), tool_launch},
        {"gra_stan", "Czy gra działa, okno (id, rozmiar), okna awarii Wine, błędy z logu Wine, liczba zrzutów w ScreenShots.", props({}), tool_state},
        {"gra_zakoncz", "Kończy grę (wineserver -k dla prefiksu kopii roboczej).", props({}), tool_stop},
        {"gra_zrzut", "Zrzut okna gry (import → spectacle wg konfiguracji), zapisany w work/test_mcp/zrzuty. Ustala układ współrzędnych dla gra_klik.",
         props({{"opoznienie_s", T("number", "opóźnienie przed zrzutem (0)")}}), tool_shot},
        {"gra_zrzut_wewnetrzny", "Zrzut przez samą grę (klawisz Print → ScreenShots kopii roboczej): dokładny bufor ramki, niezależny od kompozytora.",
         props({{"czekaj_s", T("number", "maks. czas oczekiwania na plik (6)")}}), tool_internal_shot},
        {"gra_klik", "Kliknięcie w oknie gry; x, y = piksele OSTATNIEGO zrzutu (gra_zrzut / zrzut po akcji). Przejmuje mysz użytkownika.",
         props({{"x", T("number", "")}, {"y", T("number", "")}, {"przycisk", T("string", "lewy | prawy | srodkowy")},
                {"podwojny", T("boolean", "")}, {"zrzut_po", T("boolean", "zrzut po akcji (true)")}, {"opoznienie_s", T("number", "przed zrzutem (1)")},
                {"tryb", T("string", "absolutny (domyślnie) | wzgledny — dla gier z DirectInput i własnym kursorem")},
                {"czulosc", T("number", "tryb względny: piksele X11 na piksel gry (1.0)")}},
               {"x", "y"}), tool_click},
        {"gra_mysz", "Sekwencja myszy do kalibracji: opcjonalny skok do (x, y) ostatniego zrzutu, ruchy względne 'dx,dy dx,dy …' (piksele X11), opcjonalny klik albo przeciągnięcie (wciśnięcie, ruchy, puszczenie).",
         props({{"x", T("number", "")}, {"y", T("number", "")}, {"ruchy", T("string", "np. '10,0 10,0 0,-5'")},
                {"krok_ms", T("number", "przerwa między ruchami (10)")}, {"przycisk", T("string", "lewy | prawy | srodkowy (bez = bez kliku)")},
                {"przeciagnij", T("boolean", "wciśnij przed ruchami, puść po nich (bez ruchów: samo wciśnięcie)")},
                {"pusc", T("boolean", "samo puszczenie przycisku (po przeciagnij bez ruchów)")},
                {"zrzut_po", T("boolean", "(true)")}, {"opoznienie_s", T("number", "(0.5)")}}), tool_mouse},
        {"gra_klawisze", "Naciśnięcia klawiszy (nazwy X11, spacją), np. 'Return', 'Escape', 'Down Down Return', 'ctrl+s', 'F1'.",
         props({{"sekwencja", T("string", "")}, {"powtorz", T("integer", "(1)")}, {"odstep_ms", T("integer", "między klawiszami (120)")},
                {"zrzut_po", T("boolean", "(true)")}, {"opoznienie_s", T("number", "(1)")}}, {"sekwencja"}), tool_keys},
        {"gra_przytrzymaj", "Przytrzymuje klawisze przez zadany czas (sterowanie samolotem), np. 'x' (gaz), 'Up', 'Left v'.",
         props({{"klawisze", T("string", "nazwy X11 spacją")}, {"czas_s", T("number", "0,05–60 (1)")},
                {"zrzut_po", T("boolean", "(true)")}, {"opoznienie_s", T("number", "(0,2)")}}, {"klawisze"}), tool_hold},
        {"gra_pisz", "Wpisuje tekst (np. nazwę gracza).", props({{"tekst", T("string", "")}, {"zrzut_po", T("boolean", "(true)")}}, {"tekst"}), tool_type},
        {"pamiec_moduly", "Pamięć działającej gry (Etap 150): pid procesu Dogfighter.exe i adresy bazowe modułów (AfEngine.dll, Cc.dll, *.type); sprawdza, czy odczyt /proc/<pid>/mem działa.",
         props({}), tool_mem_modules},
        {"pamiec_czytaj", "Odczyt pamięci gry: adres (np. '0x1009b84c') albo sciezka wskaźników [baza, +p1, +p2…] (adres = u32[adres] + p), dlugosc ≤ 4096; zwraca hex oraz słowa u32 / f32.",
         props({{"adres", T("string", "adres szesnastkowy")}, {"sciezka", {{"type", "array"}, {"items", {{"type", "string"}}}, {"description", "[baza, przesunięcie…]"}}},
                {"dlugosc", T("integer", "bajty (64)")}}), tool_mem_read},
        {"pamiec_szukaj", "Szukanie w pamięci gry wzorca: bajty (hex), u32 albo f32; domyślnie tylko obszary zapisywalne poniżej 4 GB, wyrównanie 4.",
         props({{"bajty", T("string", "np. 'ac 08 01 10'")}, {"u32", T("string", "np. '0x100108ac'")}, {"f32", T("number", "")},
                {"limit", T("integer", "(64)")}, {"tylko_zapisywalne", T("boolean", "(true)")}, {"wyrownanie", T("integer", "(4)")}}), tool_mem_search},
        {"siec_udp", "Datagramy UDP na hoście (Etap 188, gra sieciowa z oryginałem w Wine): gniazdo port_lokalny (0 = ulotne; ten sam numer w kolejnych wywołaniach = to samo gniazdo), wyslij [{host, port, hex}], nasłuch nasluch_ms (≤ 30000), odpowiedzi {typ_hex: hex} — automatyczna odpowiedź na datagram o typie (pierwszy u32 LE; „{NUM}” = kolejny numer pewny), potwierdzaj / pong / raz (0.3.9); zwraca odebrane datagramy (hex, nadawca, czas).",
         props({{"port_lokalny", T("integer", "(0)")}, {"wyslij", {{"type", "array"}, {"items", {{"type", "object"}}}, {"description", "[{host, port, hex}]"}}},
                {"nasluch_ms", T("integer", "(1000)")}, {"odpowiedzi", {{"type", "object"}, {"description", "{\"20000002\": \"hex\"}"}}},
                {"zamknij", T("boolean", "(false)")}, {"potwierdzaj", T("boolean", "Verified na komunikaty pewne (false)")},
                {"pong", T("boolean", "Pong na Ping (false)")}, {"raz", T("boolean", "odpowiedź tylko na pierwszy taki datagram (false)")},
                {"bez_powtorzen", T("boolean", "nie zwracaj powtórzonych datagramów (false)")},
                {"num_start", T("integer", "numer {NUM} od (1)")}}), tool_udp},
        {"siec_serwer", "Serwer UDP gry sieciowej w wątku tła (Etap 194, 0.4.1; reguly_plik, {PLIK:…}): akcja start (port 19400, reguly, num_start, gracz_start, id_start) | stan (nowe wpisy dziennika) | stop; reguly [{nazwa, wzor hex z ?? , od, odpowiedzi [szablony: {NUM} {R:od:dł} {ID:od:dł} {GRACZ} {GRACZ8}], raz}] — można podmienić w każdym wywołaniu; wyslij [{hex, do}] — do połączenia (indeks; bez = wszystkie). Sam: Verified, Pong, Ping co 1 s, ponawianie pewnych. Dziennik w work/test_mcp/siec.",
         props({{"akcja", T("string", "start | stan | stop (stan)")}, {"port", T("integer", "(19400)")},
                {"reguly", {{"type", "array"}, {"items", {{"type", "object"}}}, {"description", "[{nazwa, wzor, od, odpowiedzi, raz}]"}}},
                {"wyslij", {{"type", "array"}, {"items", {{"type", "object"}}}, {"description", "[{hex, do}]"}}},
                {"num_start", T("integer", "(1)")}, {"gracz_start", T("integer", "(2)")}, {"id_start", T("integer", "(1)")},
                {"bez_pingow", T("boolean", "bez Ping/Pong/Verified w wyniku (true)")}, {"limit", T("integer", "(300)")},
                {"ping", T("string", "bezczynny | zawsze | wylacz (bezczynny)")}, {"po_jednym", T("boolean", "komunikaty pewne po jednym — następny po Verified (true)")}, {"opoznienie_ms", T("integer", "opóźnienie odpowiedzi z reguł (20)")},
                {"reguly_plik", T("string", "reguły z pliku JSON (ścieżka względem projektu); szablon {PLIK:ścieżka:od:dł}")}}), tool_srv},
        {"pamiec_zrzut", "Zrzut pamięci gry do pliku (Etap 178): adres + dlugosc (≤ 256 MB) albo bez adresu wszystkie obszary zapisywalne < 4 GB; plik .bin i indeks .json (adres, rozmiar, przesunięcie) w work/test_mcp/pamiec.",
         props({{"adres", T("string", "")}, {"dlugosc", T("integer", "bajty (1 MB)")}, {"nazwa", T("string", "przedrostek (zrzut)")}}), tool_mem_dump},
        {"pamiec_zapisz", "Zapis pamięci DZIAŁAJĄCEGO procesu gry (kopia robocza; pliki bez zmian): adres albo sciezka, bajty (hex) albo f32 (lista); wymaga potwierdz=true.",
         props({{"adres", T("string", "")}, {"sciezka", {{"type", "array"}, {"items", {{"type", "string"}}}}}, {"bajty", T("string", "")},
                {"f32", {{"type", "array"}, {"items", {{"type", "number"}}}}}, {"potwierdz", T("boolean", "")}}, {"potwierdz"}), tool_mem_write},
        {"lot_autopilot", "Sterowanie samolotem gracza przez pamięć gry (Etap 152) w pętli co okres_ms przez czas_s (≤ 110): tryb log (tylko zapis stanu), harmonogram (lista {t, przepustnica, wysokosc, lotki} — stery od chwili t), trasa (punkty [[x,y,z]…] w układzie gry, regulator PD przechylenia i pochylenia). Zapis CSV w work/test_mcp/logi (położenie, macierz, pęd, moment pędu, pokój, ziemia, stery).",
         props({{"tryb", T("string", "log | harmonogram | trasa | walka (log)")}, {"czas_s", T("number", "(15, ≤ 110)")}, {"okres_ms", T("integer", "(10)")},
                {"adres", T("string", "obiekt gracza (domyślnie wyszukiwany)")}, {"nazwa", T("string", "przedrostek pliku CSV (lot)")},
                {"harmonogram", {{"type", "array"}, {"items", {{"type", "object"}}}, {"description", "[{t, przepustnica?, wysokosc?, lotki?}] (ster ±1.376)"}}},
                {"punkty", {{"type", "array"}, {"items", {{"type", "array"}, {"items", {{"type", "number"}}}}}}},
                {"promien", T("number", "zaliczenie punktu (0.6)")}, {"przepustnica", T("number", "(1.0)")}, {"predkosc", T("number", "docelowa j./s (0 = stała przepustnica)")},
                {"k_predkosc", T("number", "(0.5)")}, {"znak_lotek", T("number", "(1)")}, {"znak_wysokosci", T("number", "(1)")},
                {"kp_przechyl", T("number", "(1.5)")}, {"kd_przechyl", T("number", "(0.3)")}, {"kp_pochylenie", T("number", "(2.0)")}, {"kd_pochylenie", T("number", "(0.4)")},
                {"k_kurs", T("number", "(1.2)")}, {"max_przechyl", T("number", "rad (0.6)")}, {"max_pochylenie", T("number", "rad (0.35)")}, {"max_ster", T("number", "(1.376)")},
                {"zostaw_stery", T("boolean", "nie zerować sterów na końcu (false)")},
                {"ff_przechyl", T("number", "sprzężenie w przód lotek: ster na rad przechylenia (1.6)")}, {"v_start", T("number", "rozbieg: bez lotek i steru wysokości na ziemi poniżej tej prędkości (2.0)")},
                {"przechyl_awaryjny", T("number", "|przechylenie| rad, powyżej którego cel = 0 (1.2)")},
                {"wytrzymalosc", T("number", "podtrzymywana wytrzymałość gracza +0x98 (0 = nie)")}, {"min_y", T("number", "poniżej: wymuszone wznoszenie")},
                {"wszystkie", T("boolean", "zapis wszystkich samolotów do *_inne_*.csv (domyślnie w trybie walka)")}, {"pola", json{{"type", "array"}, {"items", {{"type", "string"}}}, {"description", "dodatkowe pola obiektu gracza w zapisie: \"0x414\" (u32) albo \"0x2f4:f\" (f32)"}}}, {"skan_ms", T("integer", "ponowne szukanie samolotów (500)")},
                {"cel", T("string", "walka: adres celu (domyślnie najbliższy)")}, {"kat_strzalu", T("number", "rad (0.12)")}, {"zasieg", T("number", "(10)")},
                {"v_pocisku", T("number", "do wyprzedzenia (15)")},
                {"strzal_punkty", {{"type", "array"}, {"items", {{"type", "integer"}}}, {"description", "trasa: po zaliczeniu punktu o tym indeksie strzał przez strzal_s"}}},
                {"strzal_s", T("number", "(0.8)")},
                {"swiat", T("string", "antykolizja: nazwa świata, np. axis_10, allied_1 (geometria z godot/converted/collision)")},
                {"antykolizja", T("boolean", "(true, gdy podano swiat)")}, {"unik_s", T("number", "horyzont promienia przedniego w s lotu (1.2)")},
                {"odstep", T("number", "odstęp od sufitu / podłogi / ścian bocznych (0.7)")}, {"k_unik", T("number", "siła unikania (1.5)")},
                {"pomin", {{"type", "array"}, {"items", {{"type", "string"}}}, {"description", "obiekty pomijane (fragment nazwy / łańcucha), np. otwarte drzwi"}}}, {"klawisz_strzalu", T("string", "(p — user.ini kopii gry)")}}), tool_autopilot},
        {"oa_render", "Render konwersji OpenAirfix w Godocie z kamerą w UKŁADZIE GRY (jak .level): poziom (scena z level2godot) albo sam dom. Do porównań z gra_zrzut.",
         props({{"poziom", T("string", "np. allied1, Trench_War")}, {"dom", T("string", "np. allied_1 (zamiast poziomu)")},
                {"kamera", T("array", "[x,y,z] w układzie gry")}, {"cel", T("array", "[x,y,z] punkt, na który patrzy kamera")},
                {"fov", T("number", "pionowe pole widzenia w stopniach (75)")}, {"szerokosc", T("integer", "(1024)")}, {"wysokosc", T("integer", "(768)")},
                {"otoczenie", T("number", "energia światła otoczenia (0,6)")}, {"slonce", T("number", "energia światła kierunkowego (0,9)")}},
               {"kamera", "cel"}), tool_render},
        {"port_uruchom", "Uruchamia port OpenAirfix (Godot, scena misji, --game z konfiguracji) w tle na tym komputerze, np. serwer gry sieciowej dla klienta oryginału w Wine: argumenty [\"--dogfight=A_Clean_Fight\", \"--net-host\"]. Log w work/test_mcp/logi/port_*.log.",
         props({{"argumenty", {{"type", "array"}, {"items", {{"type", "string"}}}, {"description", "argumenty portu po --"}}},
                {"headless", T("boolean", "bez okna (true)")}, {"scena", T("string", "(res://scenes/mission.tscn)")},
                {"srodowisko", {{"type", "object"}, {"description", "zmienne OA_* (np. {\"OA_NET_LOG\": \"1\"})"}}},
                {"czekaj_s", T("number", "(3)")}}), tool_port_start},
        {"port_zakoncz", "Zatrzymuje port uruchomiony przez port_uruchom (akcja stan — tylko koniec logu).",
         props({{"akcja", T("string", "stop | stan | sieroty (wszystkie procesy portu uruchomione przez narzędzie) (stop)")}, {"linie", T("integer", "linie końca logu (40)")}}), tool_port_stop},
        {"obraz_porownaj", "Zestawia dwa obrazy obok siebie (domyślnie ostatni zrzut gry i ostatni render) i podaje średnią różnicę.",
         props({{"a", T("string", "ostatni_zrzut | ostatni_render | ścieżka (względna = w work/test_mcp)")}, {"b", T("string", "jak a")}}), tool_compare},
    };
    return t;
}

// ---------------------------------------------------------------- JSON-RPC

void send(const json& m) {
    std::cout << m.dump(-1, ' ', false, json::error_handler_t::replace) << "\n";
    std::cout.flush();
}

void handle(const json& req) {
    const bool has_id = req.contains("id");
    const std::string method = req.value("method", "");
    auto reply = [&](const json& result) { if (has_id) send({{"jsonrpc", "2.0"}, {"id", req["id"]}, {"result", result}}); };
    auto error = [&](int code, const std::string& msg) { if (has_id) send({{"jsonrpc", "2.0"}, {"id", req["id"]}, {"error", {{"code", code}, {"message", msg}}}}); };
    if (method == "initialize") {
        std::string pv = "2025-06-18";
        if (req.contains("params") && req["params"].contains("protocolVersion")) pv = req["params"]["protocolVersion"].get<std::string>();
        reply({{"protocolVersion", pv}, {"capabilities", {{"tools", {{"listChanged", false}}}}},
               {"serverInfo", {{"name", kName}, {"version", kVersion}}},
               {"instructions", "Testy czarnej skrzynki Airfix Dogfighter w Wine (kopia robocza gry) i porównania z konwersją OpenAirfix. "
                                "Zacznij od info, potem gra_uruchom; współrzędne gra_klik odnoszą się do ostatniego zrzutu."}});
    } else if (method == "ping") {
        reply(json::object());
    } else if (method == "tools/list") {
        json arr = json::array();
        for (const auto& t : tools()) arr.push_back({{"name", t.name}, {"description", t.desc}, {"inputSchema", t.schema}});
        reply({{"tools", arr}});
    } else if (method == "tools/call") {
        const std::string name = req["params"].value("name", "");
        const json args = req["params"].contains("arguments") && req["params"]["arguments"].is_object() ? req["params"]["arguments"] : json::object();
        auto it = std::find_if(tools().begin(), tools().end(), [&](const Tool& t) { return t.name == name; });
        if (it == tools().end()) { error(-32602, "nieznane narzędzie: " + name); return; }
        try {
            load_config();   // konfiguracja czytana przy każdym wywołaniu — zmiany bez restartu klienta
            reply({{"content", it->fn(args)}, {"isError", false}});
        } catch (const std::exception& e) {
            reply({{"content", json::array({text(std::string("Błąd: ") + e.what())})}, {"isError", true}});
        }
    } else if (method.rfind("notifications/", 0) == 0) {
        // brak odpowiedzi
    } else {
        error(-32601, "nieobsługiwana metoda: " + method);
    }
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        if (a == "--config" && i + 1 < argc) g_config_path = argv[++i];
        else if (a == "--project" && i + 1 < argc) g_cfg.project = argv[++i];
        else if (a == "--version") { std::cout << kName << " " << kVersion << "\n"; return 0; }
        else { std::cerr << "użycie: oa_test_mcp --project <katalog OpenAirfix> [--config <plik.json>]\n"; return 2; }
    }
    if (g_cfg.project.empty()) {   // domyślnie: <projekt>/work/bin/oa_test_mcp lub <projekt>/build/tools/oa_test_mcp/oa_test_mcp
        std::error_code ec;
        fs::path exe = fs::read_symlink("/proc/self/exe", ec);
        for (fs::path p = exe.parent_path(); !p.empty() && p != p.root_path(); p = p.parent_path())
            if (fs::exists(p / "libs/oaformats") && fs::exists(p / "godot")) { g_cfg.project = p; break; }
        if (g_cfg.project.empty()) { std::cerr << "nie można ustalić katalogu projektu (--project)\n"; return 2; }
    }
    if (g_config_path.empty() && fs::exists(g_cfg.project / "work/test_mcp/config.json")) g_config_path = g_cfg.project / "work/test_mcp/config.json";
    try { load_config(); } catch (const std::exception& e) { log_err(std::string("konfiguracja: ") + e.what()); return 1; }
    adopt_session_env();
    log_err(std::string("start, projekt ") + g_cfg.project.string() + ", DISPLAY=" + (getenv("DISPLAY") ? getenv("DISPLAY") : "(brak)"));
    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.empty()) continue;
        json req;
        try { req = json::parse(line); } catch (...) { send({{"jsonrpc", "2.0"}, {"id", nullptr}, {"error", {{"code", -32700}, {"message", "parse error"}}}}); continue; }
        if (req.is_array()) { for (const auto& r : req) handle(r); } else handle(req);
    }
    return 0;
}
