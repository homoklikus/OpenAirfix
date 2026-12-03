// Logika launchera niezależna od interfejsu: ustawienia, wykrywanie gry, liczniki zasobów, uruchamianie.
#pragma once

#include <atomic>
#include <deque>
#include <filesystem>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace oa::launcher {

namespace fs = std::filesystem;

struct Settings {
    std::string game_dir = "/media/precell/Gry_Programy/Games/Airfix Dogfighter";
    std::string project_dir;          // katalog OpenAirfix (konwersje, projekt Godota)
    std::string language = "Polski";
    // Etap 278: dwie niezależne gry w jednym launcherze — „classic” (Classic 1.0, <projekt>/classic/godot, zamrożona)
    // i „rozszerzona” (<projekt>/godot, rozwijana). Uruchamianie oryginału przez Wine usunięte.
    std::string engine = "classic";    // classic | rozszerzona
    std::string resolution = "1920x1080";
    int window_mode = 0;               // 0 pełny ekran, 1 okno, 2 okno bez ramki
    bool vsync = true, shadows = true, lightmaps = true, trails = true;
    int gamma = 50, view_distance = 250;
    std::string godot;                 // pusty = wykryj
    std::string art_dir;               // lokalne ilustracje (domyślnie <projekt>/work/launcher_art)
    bool game_logo = true;             // logo wycinane w locie z menu głównego gry (nie trafia do repozytorium)
    std::string voice_language;        // dubbing: kod paczki głosowej (pl, en…) albo pusty = bez głosu (same napisy)
    bool subtitles = true;             // napisy kwestii (zawsze włączone, gdy brak nagrania)
    std::string mission;  // misja uruchamiana przez Graj (OpenAirfix); pusta = cała gra (menu i kampania)
};

// Paczki głosowe: <projekt>/godot/voice/<kod>/ z co najmniej jednym nagraniem (.ogg/.opus/.wav).
struct VoicePack { std::string code; int files = 0; };
std::vector<VoicePack> find_voice_packs(const fs::path& project);

fs::path config_path();
Settings load_settings(bool* existed = nullptr);
bool save_settings(const Settings& s, std::string* error = nullptr);

// Wartości początkowe z plików ustawień oryginalnej gry (tylko odczyt: user.ini, system.ini).
void import_game_defaults(Settings& s);

struct GameInfo {
    bool exe = false, resource = false;
    std::vector<std::string> languages;   // nazwy do wyświetlenia (Polski, English, Deutsch, …)
    std::string summary() const;
};
GameInfo detect_game(const fs::path& dir);

// Logo gry z instalacji gracza: kafle menu głównego (Graphics\\Frontend\\MainMenu\\mainmenu1-3.gti),
// wycięte z tła tapety kluczem barwnym. Zwraca pusty obraz, gdy się nie da.
struct RgbaPixels { int w = 0, h = 0; std::vector<unsigned char> rgba; };
RgbaPixels extract_game_logo(const Settings& s);

struct AssetCounts { int models = 0, houses = 0, levels = 0; std::vector<std::string> log; };
AssetCounts count_assets(const fs::path& project);

std::string detect_godot(const Settings& s);

// Misje kampanii ze skryptów w Resource.up gracza (Game\\Missions\\*.afs bez *_setup i Multiplayer),
// w kolejności: alianckie 1–10, potem Oś 1–10.
std::vector<std::string> list_missions(const Settings& s);
std::string mission_title(const std::string& mission);   // „Alianci — misja 1”

// Katalog projektu Godota wybranej gry (classic/godot albo godot) i jej nazwa do wyświetlenia.
fs::path game_project(const Settings& s);
std::string engine_title(const std::string& engine);

// Gotowość projektu Godota wybranej gry: pusty napis = gotowy, inaczej opis braku.
std::string check_godot_project(const Settings& s);

// Uruchamia wybrany silnik w tle; zwraca opis albo rzuca std::runtime_error.
std::string launch(const Settings& s);

// ---------------------------------------------------------------- konwersja zasobów
// Kolejka wywołań konwerterów (ccf2gltf, gti2png, level2godot) w osobnym wątku.
enum class Group { Models = 0, Houses, Textures, Levels };
enum class JobState { Pending, Running, Ok, Failed, Cancelled };

struct Job {
    Group group;
    std::string title;
    std::vector<std::string> argv;
    JobState state = JobState::Pending;
};

// Szuka binarki narzędzia: obok launchera, w drzewie budowania, w <projekt>/build i <projekt>/work/bin, w PATH.
std::string find_tool(const std::string& name, const fs::path& exe_dir, const fs::path& project);

class Conversion {
public:
    ~Conversion();
    // Zwraca brakujące narzędzia (pusta lista = start).
    std::vector<std::string> start(const Settings& s, const fs::path& exe_dir);
    void cancel();
    bool running() const { return running_; }
    struct Snapshot {
        std::vector<Job> jobs;
        std::vector<std::string> lines;   // ostatnie wiersze (najwyżej 400)
        size_t total_lines = 0;            // ile wierszy przybyło od startu (lines = ostatnie z nich)
        bool running = false, finished = false;
        int failed = 0;
    };
    Snapshot snapshot();
    // Postęp grupy: wykonane / wszystkie zadania (−1 gdy grupa nie ma zadań)
    static float group_progress(const std::vector<Job>& jobs, Group g, JobState* worst = nullptr);

private:
    void run();
    void add_line(std::string l);
    std::vector<Job> jobs_;
    std::deque<std::string> lines_;
    size_t total_lines_ = 0;
    std::mutex m_;
    std::thread th_;
    std::atomic<bool> running_{false}, cancel_{false}, finished_{false};
    std::atomic<int> pid_{-1};
};

} // namespace oa::launcher
