#include "openairfix/formats/up_archive.hpp"

#include <algorithm>
#include <fstream>
#include <iterator>
#include <stdexcept>

#include <kaitai/kaitaistream.h>
#include "up_package.h"

namespace oa::formats {

std::string normalize_path(std::string_view path) {
    std::string out(path);
    for (char& c : out) {
        if (c == '/') c = '\\';
        else if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    }
    while (!out.empty() && out.front() == '\\') out.erase(out.begin());
    return out;
}

std::string cp1252_to_utf8(std::string_view s) {
    // 0x80–0x9F: tabela Windows-1252 (0 = niezdefiniowane -> U+FFFD); 0xA0–0xFF = U+00A0–U+00FF.
    static const uint16_t hi[32] = {0x20AC, 0, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160,
                                    0x2039, 0x0152, 0, 0x017D, 0, 0, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013,
                                    0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0, 0x017E, 0x0178};
    std::string out;
    out.reserve(s.size());
    for (unsigned char c : s) {
        uint32_t cp = c < 0x80 ? c : c < 0xA0 ? (hi[c - 0x80] ? hi[c - 0x80] : 0xFFFD) : c;
        if (cp < 0x80) out += char(cp);
        else if (cp < 0x800) { out += char(0xC0 | (cp >> 6)); out += char(0x80 | (cp & 0x3F)); }
        else { out += char(0xE0 | (cp >> 12)); out += char(0x80 | ((cp >> 6) & 0x3F)); out += char(0x80 | (cp & 0x3F)); }
    }
    return out;
}

std::vector<uint8_t> up_decompress(std::span<const uint8_t> in, size_t expected_size) {
    std::vector<uint8_t> out;
    out.reserve(expected_size);
    size_t p = 0;
    while (p < in.size()) {
        if (p + 2 > in.size()) throw std::runtime_error("up_decompress: ucięty nagłówek bloku");
        const uint8_t op = in[p];
        const size_t n = in[p + 1];
        if (op == 0x66 || op == 0x67) {            // literały (0x67 = ostatni blok)
            if (p + 2 + n > in.size()) throw std::runtime_error("up_decompress: ucięte literały");
            out.insert(out.end(), in.begin() + p + 2, in.begin() + p + 2 + n);
            p += 2 + n;
        } else if (op == 0x65) {                   // n bajtów wypełnionych 4-bajtowym wzorcem
            if (p + 6 > in.size()) throw std::runtime_error("up_decompress: ucięty wzorzec");
            for (size_t i = 0; i < n; ++i) out.push_back(in[p + 2 + (i % 4)]);
            p += 6;
        } else {
            throw std::runtime_error("up_decompress: nieznany opkod " + std::to_string(op));
        }
    }
    if (out.size() != expected_size)
        throw std::runtime_error("up_decompress: rozmiar " + std::to_string(out.size()) +
                                 " != oczekiwany " + std::to_string(expected_size));
    return out;
}

UpArchive::UpArchive(const std::filesystem::path& file) : file_(file) {
    std::ifstream ifs(file, std::ios::binary);
    if (!ifs) throw std::runtime_error("nie można otworzyć " + file.string());
    kaitai::kstream ks(&ifs);
    up_package_t pkg(&ks);
    version_ = pkg.header()->version();
    for (const auto& dir : *pkg.dirs()) {
        const std::string dname = dir->entry()->name()->value();
        for (const auto& f : *dir->files()) {
            const auto* e = f->entry();
            UpEntry ue;
            ue.path = dname.empty() ? e->name()->value() : dname + "\\" + e->name()->value();
            ue.name_hash = e->name_hash();
            ue.compressed = e->is_compressed() != 0;
            ue.size = e->size();
            ue.size_compressed = e->size_compressed();
            ue.offset = e->offset();
            index_.emplace(normalize_path(ue.path), entries_.size());
            entries_.push_back(std::move(ue));
        }
    }
}

UpArchive::~UpArchive() = default;

const UpEntry* UpArchive::find(std::string_view path) const {
    auto it = index_.find(normalize_path(path));
    return it == index_.end() ? nullptr : &entries_[it->second];
}

std::vector<uint8_t> UpArchive::read(const UpEntry& e) const {
    std::ifstream ifs(file_, std::ios::binary);
    if (!ifs) throw std::runtime_error("nie można otworzyć " + file_.string());
    ifs.seekg(e.offset);
    std::vector<uint8_t> raw(e.size_compressed);
    ifs.read(reinterpret_cast<char*>(raw.data()), static_cast<std::streamsize>(raw.size()));
    if (static_cast<size_t>(ifs.gcount()) != raw.size())
        throw std::runtime_error("ucięty plik w archiwum: " + e.path);
    if (!e.compressed) return raw;
    return up_decompress(raw, e.size);
}

// Etap 226 (R84): lista pakietów z Packlist.ini jak AfEngine 0x100454b0 [kod]: każdy wiersz bez białych znaków
// (spacje, tabulatory, CR, LF usuwane w całym wierszu); „;” albo pusty — pominięty; „@zmienna” — wartość zmiennej konsoli
// (w plikach gry tylko „@language” = nazwa języka), bez niej wiersz pominięty; nazwa bez końcówki „.up” (dłuższa niż
// 3 znaki) dostaje „.up”; każdy pakiet staje się głową listy (ostatni wygrywa przy odczycie — UpFile 0x10002280).
// Bez Packlist.ini oryginał bierze wszystkie „*.up” z katalogu (FindFirstFile, 0x10045673…) — port wtedy Resource.up
// i pakiet języka [uproszczenie]. Plików szuka bez rozróżniania wielkości liter (system plików Windows) [projekt własny].
static std::filesystem::path find_ci(const std::filesystem::path& dir, const std::string& name) {
    const auto direct = dir / name;
    if (std::filesystem::exists(direct)) return direct;
    auto low = [](std::string s) { for (char& c : s) if (c >= 'A' && c <= 'Z') c = char(c - 'A' + 'a'); return s; };
    std::error_code ec;
    for (const auto& e : std::filesystem::directory_iterator(dir, ec))
        if (low(e.path().filename().string()) == low(name)) return e.path();
    return {};
}

std::vector<std::string> PackageSet::packlist_names(const std::filesystem::path& game_dir, std::string_view language) {
    std::vector<std::string> out;
    const auto pl = find_ci(game_dir, "Packlist.ini");
    if (pl.empty()) return out;
    std::ifstream ifs(pl);
    std::string line;
    auto low = [](std::string s) { for (char& c : s) if (c >= 'A' && c <= 'Z') c = char(c - 'A' + 'a'); return s; };
    while (std::getline(ifs, line)) {
        std::string w;
        for (char c : line) if (c != ' ' && c != '\t' && c != '\r' && c != '\n') w += c;
        if (w.empty() || w[0] == ';') continue;
        if (w[0] == '@') {
            if (low(w.substr(1)) != "language" || language.empty()) continue;   // inne zmienne: brak w plikach gry
            w = std::string(language);
        }
        if (w.size() <= 3 || low(w.substr(w.size() - 3)) != ".up") w += ".up";
        out.push_back(w);
    }
    return out;
}

PackageSet PackageSet::open_game_dir(const std::filesystem::path& game_dir, std::string_view language) {
    PackageSet set;
    set.game_dir_ = game_dir;
    auto names = packlist_names(game_dir, language);
    if (names.empty()) {
        names.push_back("Resource.up");
        if (!language.empty()) names.push_back(std::string(language) + ".up");
    }
    for (const auto& n : names) {
        const auto p = find_ci(game_dir, n);
        if (!p.empty()) set.add(std::make_shared<UpArchive>(p));
    }
    if (set.archives_.empty()) set.add(std::make_shared<UpArchive>(game_dir / "Resource.up"));   // błąd jak dotąd
    return set;
}

std::filesystem::path PackageSet::loose(std::string_view path) const {
    if (game_dir_.empty() || path.empty()) return {};
    std::filesystem::path cur = game_dir_;
    std::string part;
    for (std::size_t i = 0; i <= path.size(); ++i) {
        if (i < path.size() && path[i] != '\\' && path[i] != '/') { part += path[i]; continue; }
        if (part.empty() || part == ".") { part.clear(); continue; }
        if (part == "..") return {};
        cur = find_ci(cur, part);
        if (cur.empty()) return {};
        part.clear();
    }
    std::error_code ec;
    return std::filesystem::is_regular_file(cur, ec) ? cur : std::filesystem::path();
}

std::optional<std::vector<uint8_t>> PackageSet::read(std::string_view path) const {
    for (auto it = archives_.rbegin(); it != archives_.rend(); ++it)
        if (const UpEntry* e = (*it)->find(path)) return (*it)->read(*e);
    if (const auto lp = loose(path); !lp.empty()) {
        std::ifstream f(lp, std::ios::binary);
        if (f) return std::vector<uint8_t>(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
    }
    return std::nullopt;
}

bool PackageSet::exists(std::string_view path) const {
    return std::any_of(archives_.begin(), archives_.end(),
                       [&](const auto& a) { return a->find(path) != nullptr; }) || !loose(path).empty();
}

} // namespace oa::formats
