// OpenAirfix Launcher — natywna aplikacja (SDL3 + Dear ImGui), niezależna od Godota.
// Wygląd według makiety „OpenAirfix Launcher” (docs/LAUNCHER.md). Ilustracje są lokalne (work/launcher_art).

#include <SDL3/SDL.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <string>
#include <vector>

#include "imgui.h"
#include "imgui_impl_sdl3.h"
#include "imgui_impl_sdlrenderer3.h"

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include <stb_image.h>
#include <stb_image_write.h>

#include "launcher_core.hpp"

namespace fs = std::filesystem;
using namespace oa::launcher;

namespace {

constexpr int kW = 1280, kH = 800;
constexpr const char* kVersion = "0.1.0";

// ---------------------------------------------------------------- kolory makiety
ImU32 C(unsigned rgb, int a = 255) { return IM_COL32((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255, a); }
const unsigned kFrame = 0x343b2b, kDark = 0x1a1e15, kPanel = 0x3d4533, kBanner = 0x3b4331, kLine = 0x5d6650,
               kNav = 0x454d3a, kNavHi = 0x525b45, kRed = 0xa32a1f, kRedHi = 0xb8342a, kRedDark = 0x5c150f, kRedLine = 0xc2453a,
               kCream = 0xefe6cf, kCreamDim = 0xcfc6ad, kGold = 0xe0bb63, kParch = 0xe9ddbd, kInk = 0x2b2418, kInkDim = 0x4f412b,
               kBlue = 0x24406f, kWhite = 0xf4efe2, kRoundelRed = 0xb3261e, kGreen = 0x8fbf6a, kBtn = 0x4d5641, kField = 0x2c3224;

struct Fonts { ImFont *oswaldBold = nullptr, *oswaldSemi = nullptr, *oswaldMed = nullptr, *barlow = nullptr, *barlowSemi = nullptr, *elite = nullptr; } F;

struct Tex { SDL_Texture* t = nullptr; int w = 0, h = 0; };

enum class Screen { Home, Settings, Tools, Mods, Editor, About };

struct App {
    SDL_Window* win = nullptr;
    SDL_Renderer* ren = nullptr;
    Settings s;
    GameInfo game;
    AssetCounts counts;
    Screen screen = Screen::Home;
    Tex hero, hangar, grain, logo;
    ImVec2 O{0, 0};                 // przesunięcie treści 1280×800 w oknie
    std::string toast;
    double toast_until = 0;
    char path_buf[1024] = {};
    bool quit = false;
    fs::path exe_dir;
    Conversion conv;
    bool conv_seen_running = false;
    std::vector<std::string> missions;   // misje kampanii z Resource.up
} A;

ImVec2 P(float x, float y) { return ImVec2(A.O.x + x, A.O.y + y); }
double now_s() { return double(SDL_GetTicks()) / 1000.0; }
void say(const std::string& m, double secs = 4) { A.toast = m; A.toast_until = now_s() + secs; }

// ---------------------------------------------------------------- tekstury
Tex make_texture(const unsigned char* rgba, int w, int h) {
    Tex t;
    SDL_Surface* s = SDL_CreateSurfaceFrom(w, h, SDL_PIXELFORMAT_ABGR8888, const_cast<unsigned char*>(rgba), w * 4);
    if (!s) return t;
    t.t = SDL_CreateTextureFromSurface(A.ren, s);
    SDL_DestroySurface(s);
    if (t.t) { t.w = w; t.h = h; SDL_SetTextureBlendMode(t.t, SDL_BLENDMODE_BLEND); }
    return t;
}

Tex load_texture(const fs::path& p) {
    int w, h, n;
    unsigned char* d = stbi_load(p.string().c_str(), &w, &h, &n, 4);
    if (!d) { std::fprintf(stderr, "launcher: brak obrazu %s (%s)\n", p.string().c_str(), stbi_failure_reason()); return {}; }
    Tex t = make_texture(d, w, h);
    stbi_image_free(d);
    if (!t.t) std::fprintf(stderr, "launcher: tekstura %s %dx%d: %s\n", p.string().c_str(), w, h, SDL_GetError());
    return t;
}

Tex make_grain() {   // szum „blachy” jak w makiecie (feTurbulence → szum wartości)
    const int N = 256;
    std::vector<unsigned char> px(N * N * 4);
    uint32_t r = 0x9e3779b9u;
    for (int i = 0; i < N * N; ++i) {
        r ^= r << 13; r ^= r >> 17; r ^= r << 5;
        const unsigned char v = (unsigned char)(r & 255);
        px[i * 4 + 0] = px[i * 4 + 1] = px[i * 4 + 2] = v;
        px[i * 4 + 3] = 30;
    }
    return make_texture(px.data(), N, N);
}

ImTextureRef tex_ref(const Tex& t) { return ImTextureRef((ImTextureID)(intptr_t)t.t); }

// Obraz jako siatka mniejszych kafli: renderer programowy SDL gubi duże teksturowane trójkąty.
void image_grid(ImDrawList* d, const Tex& t, ImVec2 a, ImVec2 b, ImVec2 uv0, ImVec2 uv1, int nx = 8, int ny = 6, ImU32 col = IM_COL32_WHITE) {
    for (int j = 0; j < ny; ++j)
        for (int i = 0; i < nx; ++i) {
            const float x0 = a.x + (b.x - a.x) * i / nx, x1 = a.x + (b.x - a.x) * (i + 1) / nx;
            const float y0 = a.y + (b.y - a.y) * j / ny, y1 = a.y + (b.y - a.y) * (j + 1) / ny;
            const float u0 = uv0.x + (uv1.x - uv0.x) * i / nx, u1 = uv0.x + (uv1.x - uv0.x) * (i + 1) / nx;
            const float v0 = uv0.y + (uv1.y - uv0.y) * j / ny, v1 = uv0.y + (uv1.y - uv0.y) * (j + 1) / ny;
            d->AddImage(tex_ref(t), ImVec2(x0, y0), ImVec2(x1, y1), ImVec2(u0, v0), ImVec2(u1, v1), col);
        }
}

// ---------------------------------------------------------------- rysowanie
ImDrawList* DL() { return ImGui::GetWindowDrawList(); }

void text(ImFont* f, float size, float x, float y, unsigned col, const char* s, int alpha = 255) {
    DL()->AddText(f, size, P(x, y), C(col, alpha), s);
}
float text_w(ImFont* f, float size, const char* s) { return f->CalcTextSizeA(size, FLT_MAX, 0, s).x; }

// Pochylenie (skewX) wierzchołków dodanych po `from`: x += (oś − y)·tg(kąt)
void skew_from(int from, float axis_y, float deg) {
    const float t = std::tan(deg * 3.14159265f / 180.f);
    auto& vb = DL()->VtxBuffer;
    for (int i = from; i < vb.Size; ++i) vb[i].pos.x += (axis_y - vb[i].pos.y) * t;
}

void rotate_from(int from, ImVec2 c, float deg) {
    const float a = deg * 3.14159265f / 180.f, cs = std::cos(a), sn = std::sin(a);
    auto& vb = DL()->VtxBuffer;
    for (int i = from; i < vb.Size; ++i) {
        const ImVec2 d(vb[i].pos.x - c.x, vb[i].pos.y - c.y);
        vb[i].pos = ImVec2(c.x + d.x * cs - d.y * sn, c.y + d.x * sn + d.y * cs);
    }
}

void skewed_text(ImFont* f, float size, float x, float y, unsigned col, const char* s, float shadow) {
    const float axis = A.O.y + y + size * 0.85f;
    if (shadow > 0) {
        const int from = DL()->VtxBuffer.Size;
        text(f, size, x, y + shadow, kDark, s);
        skew_from(from, axis + shadow, 10);
    }
    const int from = DL()->VtxBuffer.Size;
    text(f, size, x, y, col, s);
    skew_from(from, axis, 10);
}

void rivet(float x, float y, float r = 4.5f) { DL()->AddCircleFilled(P(x, y), r, C(kDark)); }

void roundel(float cx, float cy, float r, bool ring = true) {
    if (ring) { DL()->AddCircleFilled(P(cx, cy), r + 4, C(kDark), 48); DL()->AddCircleFilled(P(cx, cy), r, C(kCream), 48); }
    DL()->AddCircleFilled(P(cx, cy), r * 0.917f, C(kBlue), 48);
    DL()->AddCircleFilled(P(cx, cy), r * 0.597f, C(kWhite), 48);
    DL()->AddCircleFilled(P(cx, cy), r * 0.305f, C(kRoundelRed), 48);
}

void panel(float x, float y, float w, float h, unsigned fill, float rounding = 14) {
    DL()->AddRect(P(x - 2, y - 2), P(x + w + 2, y + h + 2), C(kLine), rounding + 2, 2.0f);
    DL()->AddRectFilled(P(x, y), P(x + w, y + h), C(fill), rounding);
    DL()->AddRect(P(x, y), P(x + w, y + h), C(kDark), rounding, 3.0f);
}

bool hit(const char* id, float x, float y, float w, float h, bool* hovered = nullptr) {
    ImGui::SetCursorScreenPos(P(x, y));
    const bool c = ImGui::InvisibleButton(id, ImVec2(w, h));
    if (hovered) *hovered = ImGui::IsItemHovered();
    if (ImGui::IsItemHovered()) ImGui::SetMouseCursor(ImGuiMouseCursor_Hand);
    return c;
}

// Przycisk w stylu makiety (oliwkowy lub czerwony)
bool button(const char* id, const char* label, float x, float y, float w, float h, bool red, float size = 18) {
    bool hov;
    const bool c = hit(id, x, y, w, h, &hov);
    const unsigned fill = red ? (hov ? kRedHi : kRed) : (hov ? kNavHi : kBtn);
    DL()->AddRectFilled(P(x, y), P(x + w, y + h), C(fill), 9);
    DL()->AddLine(P(x + 6, y + 3), P(x + w - 6, y + 3), C(red ? kRedLine : 0x65705a), 2);
    DL()->AddRect(P(x, y), P(x + w, y + h), C(red ? kRedDark : kDark), 9, 2.0f);
    ImFont* f = red ? F.oswaldSemi : F.oswaldMed;
    text(f, size, x + (w - text_w(f, size, label)) / 2, y + (h - size * 1.2f) / 2, kCream, label);
    return c;
}

// ---------------------------------------------------------------- ikony (obrys 2 px w polu 24×24)
void icon(int kind, float x, float y, float s, unsigned col) {
    auto Q = [&](float u, float v) { return P(x + u * s / 24, y + v * s / 24); };
    const ImU32 c = C(col);
    const float t = 2.0f * s / 24;
    ImDrawList* d = DL();
    switch (kind) {
    case 0: d->AddTriangleFilled(Q(6, 4), Q(6, 20), Q(20, 12), c); break;                       // graj
    case 1:                                                                                       // ustawienia
        d->AddCircle(Q(12, 12), 3.2f * s / 24, c, 20, t);
        for (int i = 0; i < 8; ++i) {
            const float a = i * 3.14159265f / 4;
            d->AddLine(Q(12 + 5.5f * std::cos(a), 12 + 5.5f * std::sin(a)), Q(12 + 9.5f * std::cos(a), 12 + 9.5f * std::sin(a)), c, t);
        }
        break;
    case 2: {                                                                                     // mody (warstwy)
        ImVec2 pts[4] = {Q(12, 3), Q(21, 8), Q(12, 13), Q(3, 8)};
        d->AddPolyline(pts, 4, c, t, ImDrawFlags_Closed);
        ImVec2 a[3] = {Q(3, 12.5f), Q(12, 17.5f), Q(21, 12.5f)}, b[3] = {Q(3, 16.5f), Q(12, 21.5f), Q(21, 16.5f)};
        d->AddPolyline(a, 3, c, t); d->AddPolyline(b, 3, c, t);
        break;
    }
    case 3: {                                                                                     // edytor (mapa)
        ImVec2 pts[8] = {Q(3, 6), Q(9, 4), Q(15, 6), Q(21, 4), Q(21, 18), Q(15, 20), Q(9, 18), Q(3, 20)};
        d->AddPolyline(pts, 8, c, t, ImDrawFlags_Closed);
        d->AddLine(Q(9, 4), Q(9, 18), c, t); d->AddLine(Q(15, 6), Q(15, 20), c, t);
        break;
    }
    case 4:                                                                                       // narzędzia (klucz)
        d->AddCircle(Q(16, 8), 4.5f * s / 24, c, 20, t);
        d->AddLine(Q(13, 11), Q(4.5f, 19.5f), c, t * 1.6f);
        break;
    case 5:                                                                                       // o projekcie
        d->AddCircle(Q(12, 12), 9 * s / 24, c, 28, t);
        d->AddLine(Q(12, 11), Q(12, 17), c, t);
        d->AddCircleFilled(Q(12, 7.6f), 1.3f * s / 24, c);
        break;
    case 6: {                                                                                     // wyjście
        ImVec2 door[4] = {Q(14, 4), Q(19, 4), Q(19, 20), Q(14, 20)};
        d->AddPolyline(door, 4, c, t);
        d->AddLine(Q(3, 12), Q(14, 12), c, t);
        ImVec2 ar[3] = {Q(10, 8), Q(14, 12), Q(10, 16)};
        d->AddPolyline(ar, 3, c, t);
        break;
    }
    }
}

// ---------------------------------------------------------------- elementy wspólne
void frame_background() {
    ImDrawList* d = DL();
    d->AddRectFilled(P(0, 0), P(kW, kH), C(kFrame), 16);
    if (A.grain.t)
        for (int y = 0; y < kH; y += 256)
            for (int x = 0; x < kW; x += 256)
                d->AddImage(tex_ref(A.grain), P(x, y), P(std::min(x + 256, kW), std::min(y + 256, kH)), ImVec2(0, 0),
                            ImVec2(std::min(256, kW - x) / 256.f, std::min(256, kH - y) / 256.f));
    d->AddRect(P(1, 1), P(kW - 1, kH - 1), C(kDark), 16, 3.0f);
    for (auto [x, y] : std::initializer_list<std::pair<float, float>>{{12, 12}, {1268, 12}, {12, 788}, {1268, 788}, {12, 300}, {12, 560},
                                                                       {1268, 300}, {1268, 560}, {400, 788}, {880, 788}})
        rivet(x, y, 4);
}

void banner_big() {
    ImDrawList* d = DL();
    d->PathLineTo(P(18, 18)); d->PathLineTo(P(848, 18));
    d->PathBezierCubicCurveTo(P(866, 18), P(868, 32), P(858, 44));
    d->PathLineTo(P(710, 256));
    d->PathBezierCubicCurveTo(P(700, 270), P(690, 276), P(672, 277));
    d->PathLineTo(P(18, 290));
    d->PathFillConvex(C(kBanner));
    d->PathLineTo(P(18, 18)); d->PathLineTo(P(848, 18));
    d->PathBezierCubicCurveTo(P(866, 18), P(868, 32), P(858, 44));
    d->PathLineTo(P(710, 256));
    d->PathBezierCubicCurveTo(P(700, 270), P(690, 276), P(672, 277));
    d->PathLineTo(P(18, 290));
    d->PathStroke(C(kDark), 4.0f, ImDrawFlags_Closed);
    d->PathLineTo(P(26, 26)); d->PathLineTo(P(846, 26));
    d->PathBezierCubicCurveTo(P(856, 26), P(858, 34), P(852, 42));
    d->PathLineTo(P(705, 252));
    d->PathBezierCubicCurveTo(P(697, 263), P(689, 268), P(674, 269));
    d->PathLineTo(P(26, 281));
    d->PathStroke(C(kLine), 1.5f);
    for (auto [x, y] : std::initializer_list<std::pair<float, float>>{{36, 36}, {830, 36}, {700, 250}, {36, 272}, {300, 270}, {520, 266}}) rivet(x, y);
    if (A.s.game_logo && A.logo.t) {   // logo z instalacji gracza zamiast napisu
        image_grid(d, A.logo, P(190, 26), P(190 + 560, 26 + 139), ImVec2(0, 0), ImVec2(1, 1), 8, 2);
        skewed_text(F.oswaldSemi, 30, 300, 178, kCream, "OpenAirfix Launcher", 3);
        text(F.barlow, 15, 304, 218, 0xd3caae, "niezależna reimplementacja · Godot 4 · C++20");
        return;
    }
    // jaskółka pod napisem
    d->PathLineTo(P(196, 156));
    d->PathBezierCubicCurveTo(P(330, 148), P(520, 128), P(736, 96));
    d->PathBezierCubicCurveTo(P(540, 140), P(360, 160), P(196, 164));
    d->PathFillConcave(C(0xe7d9b5));
    roundel(772, 104, 26, false);
    d->AddCircle(P(772, 104), 28, C(kCream), 48, 4);
    skewed_text(F.oswaldBold, 92, 200, 22, kCream, "OpenAirfix", 4);
    skewed_text(F.oswaldSemi, 34, 376, 172, kCream, "Launcher", 3);
    text(F.barlow, 15, 380, 216, 0xd3caae, "niezależna reimplementacja · Godot 4 · C++20");
}

void banner_small() {
    ImDrawList* d = DL();
    auto path = [&]() {
        d->PathLineTo(P(18, 18)); d->PathLineTo(P(848, 18));
        d->PathBezierCubicCurveTo(P(866, 18), P(868, 32), P(858, 44));
        d->PathLineTo(P(826, 98));
        d->PathBezierCubicCurveTo(P(818, 110), P(810, 114), P(794, 114));
        d->PathLineTo(P(18, 114));
    };
    path(); d->PathFillConvex(C(kBanner));
    path(); d->PathStroke(C(kDark), 4.0f, ImDrawFlags_Closed);
    rivet(830, 36); rivet(420, 98); rivet(790, 98);
    if (A.s.game_logo && A.logo.t) {
        image_grid(d, A.logo, P(196, 22), P(196 + 328, 22 + 81), ImVec2(0, 0), ImVec2(1, 1), 6, 2);
        text(F.oswaldMed, 17, 548, 50, kGold, "O P E N A I R F I X   L A U N C H E R");
        return;
    }
    roundel(732, 60, 22, true);
    skewed_text(F.oswaldBold, 58, 204, 20, kCream, "OpenAirfix", 3);
    text(F.oswaldMed, 17, 210, 86, kGold, "L A U N C H E R");
}

void window_buttons() {
    const float y = 20, w = 50, h = 42;
    float x = kW - 20 - 3 * w - 16;
    for (int i = 0; i < 3; ++i, x += w + 8) {
        bool hov;
        const char* ids[3] = {"##min", "##max", "##close"};
        const bool c = hit(ids[i], x, y, w, h, &hov);
        const bool red = i == 2;
        DL()->AddRectFilled(P(x, y), P(x + w, y + h), C(red ? (hov ? kRedHi : kRed) : (hov ? kNavHi : kBtn)), 8);
        DL()->AddLine(P(x + 6, y + 3), P(x + w - 6, y + 3), C(red ? kRedLine : 0x65705a), 2);
        DL()->AddRect(P(x, y), P(x + w, y + h), C(red ? kRedDark : kDark), 8, 2.0f);
        const float cx = x + w / 2, cy = y + h / 2;
        if (i == 0) DL()->AddLine(P(cx - 7, cy + 5), P(cx + 7, cy + 5), C(kCream), 2.8f);
        if (i == 1) DL()->AddRect(P(cx - 7, cy - 7), P(cx + 7, cy + 7), C(kCream), 1, 2.6f);
        if (i == 2) { DL()->AddLine(P(cx - 6, cy - 6), P(cx + 6, cy + 6), C(kCream), 2.8f); DL()->AddLine(P(cx + 6, cy - 6), P(cx - 6, cy + 6), C(kCream), 2.8f); }
        if (c) {
            if (i == 0) SDL_MinimizeWindow(A.win);
            if (i == 1) { if (SDL_GetWindowFlags(A.win) & SDL_WINDOW_MAXIMIZED) SDL_RestoreWindow(A.win); else SDL_MaximizeWindow(A.win); }
            if (i == 2) A.quit = true;
        }
    }
}

void do_launch() {
    try { say(launch(A.s), 6); } catch (const std::exception& e) { say(std::string("Nie udało się: ") + e.what(), 8); }
}

void nav() {
    struct Item { const char* label; int icon; Screen sc; };
    static const Item items[] = {{"Graj", 0, Screen::Home}, {"Ustawienia", 1, Screen::Settings}, {"Mody", 2, Screen::Mods},
                                 {"Edytor misji", 3, Screen::Editor}, {"Narzędzia", 4, Screen::Tools}, {"O projekcie", 5, Screen::About},
                                 {"Wyjście", 6, Screen::Home}};
    float y = 302;
    for (int i = 0; i < 7; ++i) {
        const bool active = items[i].sc == A.screen && i != 6;
        const bool big = i == 0 && A.screen == Screen::Home;
        const float h = big ? 60 : 54, x = 14, w = 266;
        bool hov;
        char id[32];
        std::snprintf(id, sizeof id, "##nav%d", i);
        const bool c = hit(id, x, y, w, h, &hov);
        unsigned fill = active ? (hov ? kRedHi : kRed) : (hov ? kNavHi : kNav);
        DL()->AddRectFilled(P(x, y + 3), P(x + w, y + h + 3), C(kDark), 12);
        DL()->AddRectFilled(P(x, y), P(x + w, y + h), C(fill), 12, ImDrawFlags_RoundCornersRight);
        DL()->AddRectFilled(P(x, y), P(x + 6, y + h), C(fill), 4, ImDrawFlags_RoundCornersLeft);
        DL()->AddLine(P(x + 4, y + 3), P(x + w - 8, y + 3), C(active ? kRedLine : kLine), 2);
        DL()->AddRect(P(x, y), P(x + w, y + h), C(active ? kRedDark : kDark), 12, 2.0f, ImDrawFlags_RoundCornersRight);
        const float fs = big ? 30 : 25, is = big ? 30 : 28;
        icon(items[i].icon, x + 22, y + (h - is) / 2, is, kCream);
        text(active ? F.oswaldSemi : F.oswaldMed, fs, x + 22 + is + 22, y + (h - fs * 1.25f) / 2, kCream, items[i].label);
        if (c) {
            if (i == 6) A.quit = true;
            else if (i == 0 && A.screen == Screen::Home) do_launch();
            else A.screen = items[i].sc;
        }
        if (i == 0 && A.screen == Screen::Home && hov) ImGui::SetTooltip("Uruchom: %s", engine_title(A.s.engine).c_str());
        y += h + 8;
    }
}

void footer() {
    text(F.barlow, 14, 18, 746, 0xe8dfc6, (std::string("OpenAirfix v") + kVersion + " (dev)").c_str());
    const std::string st = A.game.exe ? "Zasoby: z oryginalnej gry (wykryto)" : "Zasoby: nie znaleziono gry — Ustawienia";
    text(F.barlow, 14, 18, 764, A.game.exe ? kCreamDim : 0xf0a08f, st.c_str());
    ImDrawList* d = DL();
    const float cx = 640, cy = 768;
    d->AddRectFilled(P(cx - 260, cy - 3), P(cx - 48, cy + 3), C(0x8f2219));
    d->AddRectFilled(P(cx + 48, cy - 3), P(cx + 260, cy + 3), C(0x8f2219));
    roundel(cx, cy, 15, true);
    std::string right;
    if (!A.toast.empty() && now_s() < A.toast_until) right = A.toast;
    else {
        char b[128];
        std::snprintf(b, sizeof b, "%d modeli · %d domów · %d poziomów", A.counts.models, A.counts.houses, A.counts.levels);
        right = b;
    }
    text(F.barlow, 14, kW - 18 - text_w(F.barlow, 14, right.c_str()), 760, kCreamDim, right.c_str());
}

// ---------------------------------------------------------------- ekran główny
void screen_home() {
    const float px = 297, py = 93, pw = 962, ph = 640;
    panel(px, py, pw, ph, kPanel);
    const float ix = px + 3, iy = py + 3;     // wnętrze ramki 956×634
    DL()->PushClipRect(P(ix, iy), P(ix + 956, iy + 634), true);
    if (A.hero.t) {
        // przycięcie przez UV (nie przez clip rect — renderer programowy SDL pomija wtedy trójkąty)
        const float h = 956.f * A.hero.h / A.hero.w, vis = std::min(h, 634.f);
        image_grid(DL(), A.hero, P(ix, iy), P(ix + 956, iy + vis), ImVec2(0, 0), ImVec2(1, vis / h), 12, 8);
    } else {
        text(F.barlow, 15, ix + 540, iy + 200, kCreamDim, "Ilustracja: work/launcher_art/hero.png (plik lokalny)");
    }
    // wybór silnika
    const float ex = ix + 14, ey = iy + 398;
    DL()->AddRectFilled(P(ex, ey + 4), P(ex + 340, ey + 56), C(0x000000, 90), 10);
    DL()->AddRectFilled(P(ex, ey), P(ex + 340, ey + 52), C(0x23281c), 10);
    DL()->AddRect(P(ex, ey), P(ex + 340, ey + 52), C(kDark), 10, 2.0f);
    const char* labels[2] = {"Classic 1.0", "Rozszerzona"};
    const char* ids[2] = {"classic", "rozszerzona"};
    for (int i = 0; i < 2; ++i) {
        const float bx = ex + 6 + i * 167, by = ey + 6, bw = 161, bh = 40;
        const bool on = A.s.engine == ids[i];
        if (hit(i ? "##eng1" : "##eng0", bx, by, bw, bh)) { A.s.engine = ids[i]; save_settings(A.s); }
        DL()->AddRectFilled(P(bx, by), P(bx + bw, by + bh), C(on ? kCream : kFrame), 7);
        DL()->AddRect(P(bx, by), P(bx + bw, by + bh), C(on ? kCream : 0x59624b), 7, 2.0f);
        const float tw = text_w(F.oswaldSemi, 16, labels[i]);
        text(F.oswaldSemi, 16, bx + (bw - tw) / 2, by + 9, on ? 0x23281c : kCream, labels[i]);
    }
    // wybór misji (OpenAirfix): strzałki przewijają misje kampanii z Resource.up gracza
    {   // wybór misji — obie gry
        const float mx = ex, my = ey - 60, mw = 340, mh = 52;
        DL()->AddRectFilled(P(mx, my + 4), P(mx + mw, my + mh + 4), C(0x000000, 90), 10);
        DL()->AddRectFilled(P(mx, my), P(mx + mw, my + mh), C(0x23281c), 10);
        DL()->AddRect(P(mx, my), P(mx + mw, my + mh), C(kDark), 10, 2.0f);
        // pozycja 0 = cała gra (menu główne i kampania, scenes/frontend.tscn), dalej pojedyncze misje (Etap 55)
        std::vector<std::string> opts = {""};
        opts.insert(opts.end(), A.missions.begin(), A.missions.end());
        int idx = 0;
        for (size_t k = 0; k < opts.size(); ++k) if (opts[k] == A.s.mission) idx = int(k);
        const int n = int(opts.size());
        auto arrow = [&](const char* id, float x, bool left) {
            bool hov = false;
            const bool c = hit(id, x, my + 6, 40, 40, &hov);
            DL()->AddRectFilled(P(x, my + 6), P(x + 40, my + 46), C(hov ? kNavHi : kFrame), 7);
            const float cx = x + 20, cy = my + 26;
            if (left) DL()->AddTriangleFilled(P(cx + 6, cy - 9), P(cx + 6, cy + 9), P(cx - 7, cy), C(kCream));
            else DL()->AddTriangleFilled(P(cx - 6, cy - 9), P(cx - 6, cy + 9), P(cx + 7, cy), C(kCream));
            return c;
        };
        if (arrow("##mprev", mx + 6, true)) { A.s.mission = opts[(idx <= 0 ? n : idx) - 1]; save_settings(A.s); }
        if (arrow("##mnext", mx + mw - 46, false)) { A.s.mission = opts[(idx + 1) % n]; save_settings(A.s); }
        const std::string t = A.s.mission.empty() ? std::string("Kampania (menu gry)") : mission_title(A.s.mission);
        const float tw = text_w(F.oswaldSemi, 17, t.c_str());
        text(F.oswaldSemi, 17, mx + (mw - tw) / 2, my + 14, kCream, t.c_str());
    }
    // zdjęcie (polaroid)
    {
        const int from = DL()->VtxBuffer.Size;
        const float fx = ix + 12, fy = iy + 466, fw = 352, fh = 156;
        DL()->AddRectFilled(P(fx, fy + 5), P(fx + fw, fy + fh + 5), C(0x000000, 100));
        DL()->AddRectFilled(P(fx, fy), P(fx + fw, fy + fh), C(0xece4cf));
        if (A.hangar.t) image_grid(DL(), A.hangar, P(fx + 8, fy + 8), P(fx + fw - 8, fy + fh - 28), ImVec2(0, 0), ImVec2(1, 1), 4, 2, C(0xf2e6cc));
        else DL()->AddRectFilled(P(fx + 8, fy + 8), P(fx + fw - 8, fy + fh - 28), C(0x8b7d62));
        const char* cap = "Hangar — mody i dodatki";
        text(F.elite, 13, fx + (fw - text_w(F.elite, 13, cap)) / 2, fy + fh - 22, 0x3d3324, cap);
        rotate_from(from, P(fx + fw / 2, fy + fh / 2), -1.5f);
    }
    // dziennik projektu
    {
        const int from = DL()->VtxBuffer.Size;
        const float nx = ix + 372, ny = iy + 364, nw = 956 - 372 - 10, nh = 634 - 364 - 10;
        DL()->AddRectFilled(P(nx, ny + 6), P(nx + nw, ny + nh + 6), C(0x000000, 115), 6);
        DL()->AddRectFilled(P(nx, ny), P(nx + nw, ny + nh), C(kParch), 6);
        DL()->AddRect(P(nx, ny), P(nx + nw, ny + nh), C(0xc8b88e), 6, 1.0f);
        DL()->AddCircleFilled(P(nx + 14, ny + 14), 4, C(0x6b5a3c));
        DL()->AddCircleFilled(P(nx + nw - 14, ny + 14), 4, C(0x6b5a3c));
        // samolocik
        const float ax = nx + 24, ay = ny + 26;
        ImVec2 plane[] = {P(ax + 2, ay + 19), P(ax + 22, ay + 17), P(ax + 30, ay + 2), P(ax + 35, ay + 2), P(ax + 31, ay + 17), P(ax + 45, ay + 16),
                          P(ax + 51, ay + 10), P(ax + 55, ay + 10), P(ax + 52, ay + 18), P(ax + 62, ay + 19), P(ax + 52, ay + 21), P(ax + 55, ay + 29),
                          P(ax + 51, ay + 29), P(ax + 45, ay + 23), P(ax + 31, ay + 22), P(ax + 35, ay + 37), P(ax + 30, ay + 37), P(ax + 22, ay + 22),
                          P(ax + 2, ay + 21)};
        DL()->AddConcavePolyFilled(plane, IM_ARRAYSIZE(plane), C(kInk));
        {
            const int f2 = DL()->VtxBuffer.Size;
            text(F.oswaldBold, 26, nx + 102, ny + 16, 0x7a1d14, "OpenAirfix");
            skew_from(f2, A.O.y + ny + 16 + 22, 8);
        }
        text(F.oswaldMed, 18, nx + 102, ny + 46, kInk, "Dziennik projektu");
        DL()->AddLine(P(nx + 24, ny + 76), P(nx + nw - 24, ny + 76), C(0xa8966a), 1.5f);
        struct E { const char* t; const char* s; const char* d; };
        static const E es[] = {{"Etap 19: gra w launcherze", "wybór misji, skrypty wprost z Resource.up", "21.11.2026"},
                               {"Etap 18: czołgi i działa", "celowanie, ostrzał i patrole jak w oryginale", "21.11.2026"},
                               {"Etap 17: pierwsza grywalna misja", "AlliedMission1: skrypt, lot, karabin", "21.11.2026"}};
        float y = ny + 86;
        for (int i = 0; i < 3; ++i) {
            DL()->AddRectFilled(P(nx + 26, y + 9), P(nx + 37, y + 20), C(0x4a4e3e));
            text(F.barlowSemi, 17, nx + 54, y + 2, kInk, es[i].t);
            const float tw = text_w(F.barlowSemi, 17, es[i].t);
            // znacznik ✓
            DL()->AddLine(P(nx + 60 + tw, y + 13), P(nx + 64 + tw, y + 18), C(0x2f6b2a), 2.4f);
            DL()->AddLine(P(nx + 64 + tw, y + 18), P(nx + 72 + tw, y + 7), C(0x2f6b2a), 2.4f);
            text(F.elite, 14, nx + nw - 24 - text_w(F.elite, 14, es[i].d), y + 5, kInkDim, es[i].d);
            text(F.barlow, 14, nx + 54, y + 25, 0x4a3f2c, es[i].s);
            if (i < 2) DL()->AddLine(P(nx + 24, y + 50), P(nx + nw - 24, y + 50), C(0xc9b88e), 1);
            y += 52;
        }
        rotate_from(from, P(nx + nw / 2, ny + nh / 2), 0.5f);
    }
    DL()->PopClipRect();
    DL()->AddRect(P(px, py), P(px + pw, py + ph), C(kDark), 14, 3.0f);
    banner_big();
    roundel(108, 118, 72, true);
}

// ---------------------------------------------------------------- formularze
void style_widgets() {
    ImGuiStyle& st = ImGui::GetStyle();
    st.FrameRounding = 7; st.FrameBorderSize = 2; st.FramePadding = ImVec2(12, 10); st.PopupRounding = 7; st.GrabRounding = 6;
    st.GrabMinSize = 16; st.ItemSpacing = ImVec2(10, 8); st.WindowBorderSize = 0; st.PopupBorderSize = 2;
    ImVec4* c = st.Colors;
    auto V = [](unsigned rgb, float a = 1) { return ImVec4(((rgb >> 16) & 255) / 255.f, ((rgb >> 8) & 255) / 255.f, (rgb & 255) / 255.f, a); };
    c[ImGuiCol_Text] = V(kCream); c[ImGuiCol_TextDisabled] = V(kCreamDim);
    c[ImGuiCol_WindowBg] = V(kFrame, 0); c[ImGuiCol_PopupBg] = V(0x2c3224);
    c[ImGuiCol_Border] = V(0x59624b); c[ImGuiCol_FrameBg] = V(kField); c[ImGuiCol_FrameBgHovered] = V(0x353d2c); c[ImGuiCol_FrameBgActive] = V(0x3a4330);
    c[ImGuiCol_CheckMark] = V(kRedLine); c[ImGuiCol_SliderGrab] = V(kRedLine); c[ImGuiCol_SliderGrabActive] = V(0xd65a4e);
    c[ImGuiCol_Button] = V(kBtn); c[ImGuiCol_ButtonHovered] = V(kNavHi); c[ImGuiCol_ButtonActive] = V(0x5d6650);
    c[ImGuiCol_Header] = V(0x4d5641); c[ImGuiCol_HeaderHovered] = V(0x5d6650); c[ImGuiCol_HeaderActive] = V(kRed);
    c[ImGuiCol_PopupBg] = V(0x2c3224);
}

void label(float x, float y, const char* s) { text(F.barlowSemi, 14, x, y, 0xe8dfc6, s); }
void section(float x, float y, float w, const char* s) {
    text(F.oswaldSemi, 15, x, y, kGold, s);
    DL()->AddLine(P(x, y + 26), P(x + w, y + 26), C(0x59624b), 1);
}

bool combo(const char* id, float x, float y, float w, std::string& value, const std::vector<std::string>& opts) {
    ImGui::SetCursorScreenPos(P(x, y));
    ImGui::SetNextItemWidth(w);
    bool changed = false;
    if (ImGui::BeginCombo(id, value.c_str())) {
        for (const auto& o : opts)
            if (ImGui::Selectable(o.c_str(), o == value)) { value = o; changed = true; }
        ImGui::EndCombo();
    }
    return changed;
}

bool check(const char* lbl, float x, float y, bool& v) {
    ImGui::SetCursorScreenPos(P(x, y));
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(3, 3));
    const bool c = ImGui::Checkbox(lbl, &v);
    ImGui::PopStyleVar();
    return c;
}

void subpage_frame(const char* title, const char* subtitle) {
    panel(297, 128, 962, 605, kPanel);
    text(F.oswaldSemi, 32, 327, 148, kCream, title);
    text(F.barlow, 15, 327 + text_w(F.oswaldSemi, 32, title) + 14, 162, kCreamDim, subtitle);
}

void screen_settings() {
    subpage_frame("Ustawienia", "zapisywane w pliku konfiguracji launchera; oryginalna gra pozostaje bez zmian");
    ImGui::PushFont(F.barlow, 15);
    const float L = 327, R = 792, cw = 442, rw = 442;
    section(L, 200, cw, "G R A");
    label(L, 240, "Katalog oryginalnej gry");
    ImGui::SetCursorScreenPos(P(L, 262));
    ImGui::SetNextItemWidth(cw - 122);
    if (ImGui::InputText("##path", A.path_buf, sizeof A.path_buf)) { A.s.game_dir = A.path_buf; A.game = detect_game(A.s.game_dir); A.missions = list_missions(A.s); }
    if (button("##pick", "Wybierz…", L + cw - 112, 262, 112, 42, false, 17)) {
        SDL_ShowOpenFolderDialog([](void*, const char* const* list, int) {
            if (list && list[0]) { std::snprintf(A.path_buf, sizeof A.path_buf, "%s", list[0]); A.s.game_dir = list[0]; A.game = detect_game(A.s.game_dir); A.missions = list_missions(A.s); }
        }, nullptr, A.win, A.s.game_dir.c_str(), false);
    }
    text(F.barlow, 14, L + 22, 314, A.game.exe ? 0xcfe3b8 : 0xf0a08f, A.game.summary().c_str());
    if (A.game.exe) { DL()->AddLine(P(L + 2, 322), P(L + 7, 327), C(0xcfe3b8), 2.4f); DL()->AddLine(P(L + 7, 327), P(L + 15, 317), C(0xcfe3b8), 2.4f); }
    label(L, 344, "Język gry");
    std::vector<std::string> langs = A.game.languages.empty() ? std::vector<std::string>{"Polski", "English"} : A.game.languages;
    combo("##lang", L, 366, cw, A.s.language, langs);
    label(L, 424, "Gra uruchamiana przyciskiem Graj");
    int eng = A.s.engine == "rozszerzona" ? 1 : 0;
    ImGui::SetCursorScreenPos(P(L, 448));
    ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(3, 3));
    if (ImGui::RadioButton("OpenAirfix Classic 1.0 — wierna oryginałowi", &eng, 0)) A.s.engine = "classic";
    ImGui::SetCursorScreenPos(P(L, 476));
    if (ImGui::RadioButton("OpenAirfix Rozszerzona", &eng, 1)) A.s.engine = "rozszerzona";
    ImGui::PopStyleVar();
    text(F.barlow, 14, L, 512, kCreamDim, "Dwie niezależne gry: osobny kod, osobni piloci i zapisy;");
    text(F.barlow, 14, L, 532, kCreamDim, "wspólne są tylko zasoby skonwertowane z Twojej instalacji.");

    section(R, 200, rw, "G R A F I K A");
    label(R, 240, "Rozdzielczość");
    combo("##res", R, 262, 216, A.s.resolution, {"1024x768", "1280x1024", "1920x1080", "2560x1440", "3440x1440"});
    label(R + 226, 240, "Tryb okna");
    static const std::vector<std::string> modes = {"Pełny ekran", "Okno", "Okno bez ramki"};
    std::string mode = modes[std::clamp(A.s.window_mode, 0, 2)];
    if (combo("##mode", R + 226, 262, 216, mode, modes)) A.s.window_mode = int(std::find(modes.begin(), modes.end(), mode) - modes.begin());
    check("Synchronizacja pionowa", R, 326, A.s.vsync);
    check("Cienie samolotów", R + 232, 326, A.s.shadows);
    check("Wypalone oświetlenie", R, 362, A.s.lightmaps);
    check("Smugi kondensacyjne", R + 232, 362, A.s.trails);
    // dubbing: paczki głosowe znalezione w godot/voice/<kod>; pusty = same napisy
    {
        static std::vector<VoicePack> packs;
        static bool scanned = false;
        if (!scanned) { packs = find_voice_packs(A.s.project_dir); scanned = true; }
        static const std::vector<std::pair<std::string, std::string>> names = {
            {"pl", "Polski"}, {"en", "English"}, {"de", "Deutsch"}, {"fr", "Français"}, {"it", "Italiano"}};
        auto label_of = [&](const std::string& code) {
            if (code.empty()) return std::string("Bez głosu (napisy)");
            for (const auto& [c, n] : names) if (c == code) return n;
            return code;
        };
        std::vector<std::string> opts = {label_of("")};
        for (const auto& p : packs) opts.push_back(label_of(p.code) + " (" + std::to_string(p.files) + " nagrań)");
        label(R, 596, packs.empty() ? "Dubbing (brak paczek głosowych w godot/voice)" : "Dubbing");
        std::string cur = label_of(A.s.voice_language);
        for (size_t i = 0; i < packs.size(); ++i) if (packs[i].code == A.s.voice_language) cur = opts[i + 1];
        if (combo("##voice", R, 618, 216, cur, opts)) {
            const size_t i = size_t(std::find(opts.begin(), opts.end(), cur) - opts.begin());
            A.s.voice_language = i == 0 || i > packs.size() ? "" : packs[i - 1].code;
        }
        check("Napisy", R + 232, 628, A.s.subtitles);
    }
    if (check("Logo z instalacji gry w launcherze", R, 556, A.s.game_logo) && A.s.game_logo && !A.logo.t) {
        const RgbaPixels lp = extract_game_logo(A.s);
        if (lp.w) A.logo = make_texture(lp.rgba.data(), lp.w, lp.h); else say("Nie znaleziono logo w plikach gry");
    }
    label(R, 408, "Gamma");
    ImGui::SetCursorScreenPos(P(R, 430)); ImGui::SetNextItemWidth(rw);
    ImGui::SliderInt("##gamma", &A.s.gamma, 0, 100);
    label(R, 478, "Odległość widzenia");
    ImGui::SetCursorScreenPos(P(R, 500)); ImGui::SetNextItemWidth(rw);
    ImGui::SliderInt("##view", &A.s.view_distance, 50, 500);
    ImGui::PopFont();
    if (button("##reset", "Przywróć domyślne", 897, 663, 200, 50, false, 18)) {
        const std::string g = A.s.game_dir, pr = A.s.project_dir;
        A.s = Settings{}; A.s.game_dir = g; A.s.project_dir = pr;
        import_game_defaults(A.s);
        say("Przywrócono ustawienia z plików gry");
    }
    if (button("##save", "Zapisz", 1107, 663, 128, 50, true, 20)) {
        std::string err;
        say(save_settings(A.s, &err) ? "Zapisano: " + config_path().string() : err);
    }
}

void screen_tools() {
    subpage_frame("Narzędzia", "konwersja zasobów z Twojej kopii gry; wyniki zostają na tym komputerze");
    const Conversion::Snapshot snap = A.conv.snapshot();
    if (A.conv_seen_running && !snap.running) {   // zakończenie: przelicz pliki
        A.conv_seen_running = false;
        A.counts = count_assets(A.s.project_dir);
        say(snap.failed ? "Konwersja zakończona z błędami: " + std::to_string(snap.failed) : "Konwersja zakończona", 8);
    }
    char b1[160], b2[160], b3[160];
    std::snprintf(b1, sizeof b1, "%d plików GLB: samoloty, meble, przedmioty i jednostki", A.counts.models);
    std::snprintf(b2, sizeof b2, "%d domów (misje i mapy dogfight), wypalone oświetlenie", A.counts.houses);
    std::snprintf(b3, sizeof b3, "%d scen poziomów z rozstawionymi obiektami", A.counts.levels);
    struct Card { const char* name; const char* tool; std::string desc; bool have; Group g; };
    const Card cards[4] = {{"Modele", "ccf2gltf", b1, A.counts.models > 0, Group::Models}, {"Domy", "ccf2gltf", b2, A.counts.houses > 0, Group::Houses},
                           {"Tekstury, teksty, dubbing", "gti2png, text2json, dialogue2json", "obrazy PNG, teksty i odprawy, kwestie i scenariusz dubbingu", true, Group::Textures},
                           {"Poziomy", "level2godot", b3, A.counts.levels > 0, Group::Levels}};
    for (int i = 0; i < 4; ++i) {
        const float x = 327 + (i % 2) * 457, y = 196 + (i / 2) * 104, w = 445, h = 92;
        DL()->AddRectFilled(P(x, y), P(x + w, y + h), C(kField), 10);
        DL()->AddRect(P(x, y), P(x + w, y + h), C(kDark), 10, 2.0f);
        text(F.oswaldSemi, 20, x + 16, y + 10, kCream, cards[i].name);
        text(F.barlow, 13, x + 24 + text_w(F.oswaldSemi, 20, cards[i].name), y + 17, kCreamDim, cards[i].tool);
        JobState worst = JobState::Ok;
        const float prog = Conversion::group_progress(snap.jobs, cards[i].g, &worst);
        const char* st;
        unsigned stc = 0xcfe3b8, bar = kGreen;
        float frac;
        if (prog < 0) { st = cards[i].have ? "gotowe" : "brak wyników"; stc = cards[i].have ? 0xcfe3b8 : 0xf0a08f; frac = cards[i].have ? 1.f : 0.f; }
        else {
            frac = prog;
            switch (worst) {
            case JobState::Running: st = "trwa…"; stc = kGold; bar = kGold; break;
            case JobState::Pending: st = "w kolejce"; stc = kCreamDim; bar = kGold; break;
            case JobState::Failed: st = "błąd"; stc = 0xf0a08f; bar = 0xd0644f; break;
            case JobState::Cancelled: st = "przerwano"; stc = 0xf0a08f; bar = 0xd0644f; break;
            default: st = "gotowe"; break;
            }
        }
        text(F.barlow, 14, x + w - 16 - text_w(F.barlow, 14, st), y + 15, stc, st);
        text(F.barlow, 15, x + 16, y + 42, 0xe8dfc6, cards[i].desc.c_str());
        DL()->AddRectFilled(P(x + 16, y + 72), P(x + w - 16, y + 80), C(kDark), 4);
        if (frac > 0) DL()->AddRectFilled(P(x + 16, y + 72), P(x + 16 + (w - 32) * frac, y + 80), C(bar), 4);
    }
    // dziennik: ostatnie wiersze konwersji albo podsumowanie plików
    DL()->AddRectFilled(P(327, 408), P(1229, 636), C(kDark), 8);
    DL()->PushClipRect(P(335, 412), P(1221, 632), true);
    const std::vector<std::string>& lines = snap.lines.empty() ? A.counts.log : snap.lines;
    const size_t first = lines.size() > 9 ? lines.size() - 9 : 0;
    float y = 418;
    for (size_t i = first; i < lines.size(); ++i) {
        const bool head = lines[i].rfind("»", 0) == 0, bad = lines[i].rfind("×", 0) == 0;
        text(F.barlow, 14, 341, y, bad ? 0xf0a08f : head ? kGold : 0xd6ceb4, lines[i].c_str());
        y += 23;
    }
    DL()->PopClipRect();
    if (snap.running) {
        int done = 0;
        for (const auto& j : snap.jobs) if (j.state == JobState::Ok || j.state == JobState::Failed) ++done;
        char b[96];
        std::snprintf(b, sizeof b, "Konwersja: zadanie %d z %zu", std::min<int>(done + 1, int(snap.jobs.size())), snap.jobs.size());
        text(F.barlow, 14, 327, 664, kGold, b);
    } else {
        text(F.barlow, 14, 327, 664, kCreamDim, "Konwerterom wystarcza kopia gry z Ustawień; pliki w godot/converted są nadpisywane.");
    }
    if (button("##open", "Otwórz folder wyników", 783, 652, 200, 48, false, 17)) {
        const std::string url = "file://" + (fs::path(A.s.project_dir) / "godot" / "converted").string();
        if (!SDL_OpenURL(url.c_str())) say(std::string("Nie można otworzyć: ") + SDL_GetError());
    }
    if (button("##scan", "Sprawdź pliki", 993, 652, 140, 48, false, 17)) { A.counts = count_assets(A.s.project_dir); say("Przeliczono pliki"); }
    if (snap.running) {
        if (button("##stop", "Przerwij", 1143, 652, 92, 48, true, 17)) { A.conv.cancel(); say("Przerywam konwersję…"); }
    } else if (button("##conv", "Konwertuj", 1143, 652, 92, 48, true, 17)) {
        const auto missing = A.conv.start(A.s, A.exe_dir);
        if (missing.empty()) { A.conv_seen_running = true; say("Konwersja rozpoczęta", 4); }
        else {
            std::string m = "Brak: ";
            for (size_t i = 0; i < missing.size(); ++i) m += (i ? ", " : "") + missing[i];
            say(m, 8);
        }
    }
}

void screen_placeholder(const char* title, const char* body) {
    subpage_frame(title, "");
    text(F.barlow, 17, 327, 210, 0xe8dfc6, body);
}

void screen_about() {
    subpage_frame("O projekcie", "OpenAirfix — otwarta, niezależna implementacja gry Airfix Dogfighter");
    const char* lines[] = {
        "Projekt nie zawiera zasobów oryginalnej gry: modele i tekstury są konwertowane lokalnie z Twojej kopii.",
        "Nazwy i znaki towarowe należą do ich właścicieli; projekt nie jest z nimi powiązany.",
        "Logo gry (opcja w Ustawieniach) jest wczytywane z Twojej instalacji i nie jest rozpowszechniane z projektem.",
        "",
        "Biblioteki i czcionki:",
        "  SDL 3.4 — licencja zlib (libsdl.org)",
        "  Dear ImGui 1.92.9b — licencja MIT (Omar Cornut)",
        "  Oswald, Barlow — SIL Open Font License 1.1",
        "  Special Elite — Apache License 2.0",
        "  nlohmann/json, stb_image — MIT / domena publiczna",
        "",
        "Ustawienia launchera: " };
    const int cfg_line = int(IM_ARRAYSIZE(lines)) - 1;
    float y = 206;
    for (const char* l : lines) { text(F.barlow, 16, 327, y, 0xe8dfc6, l); y += 26; }
    text(F.barlow, 16, 327 + text_w(F.barlow, 16, lines[cfg_line]), y - 26, kCreamDim, config_path().string().c_str());
}

// ---------------------------------------------------------------- pętla
SDL_HitTestResult hit_test(SDL_Window*, const SDL_Point* p, void*) {
    const float x = p->x - A.O.x, y = p->y - A.O.y;
    if (y >= 0 && y < 110 && x >= 0 && x < 1080 && !(x < 190 && y > 40)) return SDL_HITTEST_DRAGGABLE;
    return SDL_HITTEST_NORMAL;
}

void frame() {
    int ww, wh;
    SDL_GetWindowSize(A.win, &ww, &wh);
    A.O = ImVec2(std::floor((ww - kW) / 2.f), std::floor((wh - kH) / 2.f));
    if (A.O.x < 0) A.O.x = 0;
    if (A.O.y < 0) A.O.y = 0;
    ImGui::SetNextWindowPos(ImVec2(0, 0));
    ImGui::SetNextWindowSize(ImVec2(float(ww), float(wh)));
    ImGui::Begin("##root", nullptr, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoSavedSettings |
                                        ImGuiWindowFlags_NoBringToFrontOnFocus | ImGuiWindowFlags_NoScrollWithMouse);
    frame_background();
    switch (A.screen) {
    case Screen::Home: screen_home(); break;
    case Screen::Settings: screen_settings(); break;
    case Screen::Tools: screen_tools(); break;
    case Screen::Mods: screen_placeholder("Mody", "Zarządzanie modami pojawi się w kolejnych wersjach."); break;
    case Screen::Editor: screen_placeholder("Edytor misji", "Edytor misji (pliki .level) pojawi się w kolejnych wersjach."); break;
    case Screen::About: screen_about(); break;
    }
    if (A.screen != Screen::Home) { banner_small(); roundel(108, 118, 72, true); }
    window_buttons();
    nav();
    footer();
    ImGui::End();
}

fs::path find_dir(const char* rel, const fs::path& exe_dir) {
    for (fs::path p = exe_dir; !p.empty() && p != p.root_path(); p = p.parent_path()) {
        if (fs::exists(p / rel)) return p / rel;
        if (fs::exists(p / "share/openairfix" / fs::path(rel).filename())) return p / "share/openairfix" / fs::path(rel).filename();
    }
#ifdef OA_SOURCE_DIR
    if (fs::exists(fs::path(OA_SOURCE_DIR) / rel)) return fs::path(OA_SOURCE_DIR) / rel;
#endif
    return {};
}

bool save_screenshot(const char* path) {
    SDL_Surface* s = SDL_RenderReadPixels(A.ren, nullptr);
    if (!s) return false;
    SDL_Surface* c = SDL_ConvertSurface(s, SDL_PIXELFORMAT_ABGR8888);
    SDL_DestroySurface(s);
    if (!c) return false;
    const bool ok = stbi_write_png(path, c->w, c->h, 4, c->pixels, c->pitch) != 0;
    SDL_DestroySurface(c);
    return ok;
}

} // namespace

int main(int argc, char** argv) {
    const char* shot = nullptr;
    std::string start_screen;
    bool convert_only = false, play = false, list_only = false;
    std::string play_mission, play_engine;
    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        if (a == "--screenshot" && i + 1 < argc) shot = argv[++i];
        else if (a == "--screen" && i + 1 < argc) start_screen = argv[++i];
        else if (a == "--version") { std::printf("openairfix-launcher %s\n", kVersion); return 0; }
        else if (a == "--convert") convert_only = true;
        else if (a == "--list-missions") list_only = true;
        else if (a == "--play") { play = true; if (i + 1 < argc && argv[i + 1][0] != '-') play_mission = argv[++i]; }
        else if (a == "--gra" && i + 1 < argc) play_engine = argv[++i];   // classic | rozszerzona (z --play)
        else { std::fprintf(stderr, "użycie: openairfix-launcher [--screen glowny|ustawienia|narzedzia|o_projekcie] [--screenshot plik.png] | --convert | --list-missions | --play [misja] [--gra classic|rozszerzona]\n"); return 2; }
    }
    A.exe_dir = fs::path(SDL_GetBasePath() ? SDL_GetBasePath() : ".");
    if (A.exe_dir.filename().empty()) A.exe_dir = A.exe_dir.parent_path();   // SDL zwraca ścieżkę z końcowym „/”
    if (play || list_only) {   // bez okna: lista misji albo uruchomienie gry jak przycisk Graj
        A.s = load_settings();
        if (A.s.project_dir.empty()) {
            for (fs::path p = A.exe_dir; !p.empty() && p != p.root_path(); p = p.parent_path())
                if (fs::exists(p / "libs/oaformats") && fs::exists(p / "godot/project.godot")) { A.s.project_dir = p.string(); break; }
#ifdef OA_SOURCE_DIR
            if (A.s.project_dir.empty()) A.s.project_dir = OA_SOURCE_DIR;
#endif
        }
        if (list_only) {
            for (const auto& m : list_missions(A.s)) std::printf("%s\t%s\n", m.c_str(), mission_title(m).c_str());
            return 0;
        }
        if (!play_mission.empty()) A.s.mission = play_mission;
        if (!play_engine.empty()) A.s.engine = play_engine;
        try { std::printf("%s\n", launch(A.s).c_str()); return 0; }
        catch (const std::exception& e) { std::fprintf(stderr, "Nie udało się: %s\n", e.what()); return 1; }
    }
    if (convert_only) {   // konwersja bez okna (testy, skrypty)
        bool existed = false;
        A.s = load_settings(&existed);
        if (A.s.project_dir.empty()) {
            for (fs::path p = A.exe_dir; !p.empty() && p != p.root_path(); p = p.parent_path())
                if (fs::exists(p / "libs/oaformats") && fs::exists(p / "godot/project.godot")) { A.s.project_dir = p.string(); break; }
#ifdef OA_SOURCE_DIR
            if (A.s.project_dir.empty()) A.s.project_dir = OA_SOURCE_DIR;
#endif
        }
        const auto missing = A.conv.start(A.s, A.exe_dir);
        if (!missing.empty()) { for (const auto& m : missing) std::fprintf(stderr, "brak: %s\n", m.c_str()); return 2; }
        size_t printed = 0;
        for (;;) {
            const auto sn = A.conv.snapshot();
            const size_t base = sn.total_lines - sn.lines.size();
            if (printed < base) printed = base;
            for (; printed < sn.total_lines; ++printed) std::printf("%s\n", sn.lines[printed - base].c_str());
            std::fflush(stdout);
            if (!sn.running && sn.finished) {
                const AssetCounts c = count_assets(A.s.project_dir);
                std::printf("wynik: %d modeli, %d domów, %d scen poziomów; zadań z błędem: %d\n", c.models, c.houses, c.levels, sn.failed);
                return sn.failed ? 1 : 0;
            }
            SDL_Delay(100);
        }
    }
    if (!SDL_Init(SDL_INIT_VIDEO)) { std::fprintf(stderr, "SDL_Init: %s\n", SDL_GetError()); return 1; }
    A.win = SDL_CreateWindow("OpenAirfix Launcher", kW, kH, SDL_WINDOW_BORDERLESS | SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY);
    if (!A.win) { std::fprintf(stderr, "SDL_CreateWindow: %s\n", SDL_GetError()); return 1; }
    SDL_SetWindowMinimumSize(A.win, kW, kH);
    A.ren = SDL_CreateRenderer(A.win, nullptr);
    if (!A.ren) { std::fprintf(stderr, "SDL_CreateRenderer: %s\n", SDL_GetError()); return 1; }
    SDL_SetRenderVSync(A.ren, 1);
    SDL_SetWindowHitTest(A.win, hit_test, nullptr);

    const fs::path exe_dir = A.exe_dir;
    bool existed = false;
    A.s = load_settings(&existed);
    if (A.s.project_dir.empty()) {
        for (fs::path p = exe_dir; !p.empty() && p != p.root_path(); p = p.parent_path())
            if (fs::exists(p / "libs/oaformats") && fs::exists(p / "godot/project.godot")) { A.s.project_dir = p.string(); break; }
#ifdef OA_SOURCE_DIR
        if (A.s.project_dir.empty()) A.s.project_dir = OA_SOURCE_DIR;
#endif
    }
    if (!existed) import_game_defaults(A.s);
    if (A.s.art_dir.empty()) A.s.art_dir = (fs::path(A.s.project_dir) / "work" / "launcher_art").string();
    std::snprintf(A.path_buf, sizeof A.path_buf, "%s", A.s.game_dir.c_str());
    A.game = detect_game(A.s.game_dir);
    A.counts = count_assets(A.s.project_dir);
    A.missions = list_missions(A.s);

    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGuiIO& io = ImGui::GetIO();
    io.IniFilename = nullptr;
    const fs::path fonts = find_dir("third_party/fonts", exe_dir);
    auto font = [&](const char* f) -> ImFont* {
        ImFont* r = fonts.empty() ? nullptr : io.Fonts->AddFontFromFileTTF((fonts / f).string().c_str());
        return r ? r : io.Fonts->AddFontDefault();
    };
    F.barlow = font("Barlow-Regular.ttf");     // pierwsza = domyślna
    F.barlowSemi = font("Barlow-SemiBold.ttf");
    F.oswaldBold = font("Oswald-Bold.ttf");
    F.oswaldSemi = font("Oswald-SemiBold.ttf");
    F.oswaldMed = font("Oswald-Medium.ttf");
    F.elite = font("SpecialElite-Regular.ttf");
    ImGui::GetStyle().FontSizeBase = 16;
    style_widgets();
    ImGui_ImplSDL3_InitForSDLRenderer(A.win, A.ren);
    ImGui_ImplSDLRenderer3_Init(A.ren);

    A.grain = make_grain();
    const fs::path art(A.s.art_dir);
    A.hero = load_texture(art / "hero.png");
    A.hangar = load_texture(art / "hangar.jpg");
    if (A.s.game_logo) {
        const RgbaPixels lp = extract_game_logo(A.s);
        if (lp.w) A.logo = make_texture(lp.rgba.data(), lp.w, lp.h);
    }
    if (std::getenv("OA_LAUNCHER_DEBUG"))
        std::fprintf(stderr, "launcher: renderer %s, hero %p %dx%d, hangar %p %dx%d, art %s\n", SDL_GetRendererName(A.ren),
                     (void*)A.hero.t, A.hero.w, A.hero.h, (void*)A.hangar.t, A.hangar.w, A.hangar.h, art.string().c_str());
    if (start_screen == "ustawienia") A.screen = Screen::Settings;
    else if (start_screen == "narzedzia") A.screen = Screen::Tools;
    else if (start_screen == "o_projekcie") A.screen = Screen::About;

    int frames = 0;
    while (!A.quit) {
        SDL_Event e;
        while (SDL_PollEvent(&e)) {
            ImGui_ImplSDL3_ProcessEvent(&e);
            if (e.type == SDL_EVENT_QUIT || e.type == SDL_EVENT_WINDOW_CLOSE_REQUESTED) A.quit = true;
        }
        if (SDL_GetWindowFlags(A.win) & SDL_WINDOW_MINIMIZED) { SDL_Delay(30); continue; }
        ImGui_ImplSDLRenderer3_NewFrame();
        ImGui_ImplSDL3_NewFrame();
        ImGui::NewFrame();
        frame();
        ImGui::Render();
        SDL_SetRenderDrawColor(A.ren, 0x1a, 0x1e, 0x15, 255);
        SDL_RenderClear(A.ren);
        ImGui_ImplSDLRenderer3_RenderDrawData(ImGui::GetDrawData(), A.ren);
        if (shot && ++frames == 4) { const bool ok = save_screenshot(shot); std::printf("%s %s\n", ok ? "zapisano" : "BŁĄD zapisu", shot); A.quit = true; }
        SDL_RenderPresent(A.ren);
    }
    ImGui_ImplSDLRenderer3_Shutdown();
    ImGui_ImplSDL3_Shutdown();
    ImGui::DestroyContext();
    SDL_DestroyRenderer(A.ren);
    SDL_DestroyWindow(A.win);
    SDL_Quit();
    return 0;
}
