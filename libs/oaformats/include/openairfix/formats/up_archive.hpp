#pragma once
// Archiwa UDSP (*.up) — UpPackage z UdsPack.dll.
// Struktura: tools/cc_formats/ksy/up_package.ksy; kompresja: docs/FILE_FORMATS.md.

#include <cstdint>
#include <filesystem>
#include <memory>
#include <optional>
#include <span>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace oa::formats {

struct UpEntry {
    std::string path;          // np. "Graphics\\Models\\AcSpitfire\\acspitfire.ccf"
    uint32_t name_hash = 0;
    bool compressed = false;
    uint32_t size = 0;         // po rozpakowaniu
    uint32_t size_compressed = 0;
    uint32_t offset = 0;
};

// Ujednolicenie ścieżki do wyszukiwania: małe litery, separator '\'.
std::string normalize_path(std::string_view path);

// Nazwy w archiwach są w Windows-1252 (np. "Geschütz", "Engin_Autoguidé"; także polskie "…Samonaprowadzajåcy"
// z bajtem 0xE5 — w CP1250 byłoby to "ĺ"). Konwersja do UTF-8 na potrzeby nazw plików wyjściowych.
std::string cp1252_to_utf8(std::string_view s);

// Dekompresja (opkody 0x65/0x66/0x67). Rzuca std::runtime_error przy niezgodności rozmiaru.
std::vector<uint8_t> up_decompress(std::span<const uint8_t> in, size_t expected_size);

class UpArchive {
public:
    explicit UpArchive(const std::filesystem::path& file);
    ~UpArchive();
    UpArchive(const UpArchive&) = delete;
    UpArchive& operator=(const UpArchive&) = delete;

    const std::filesystem::path& file() const { return file_; }
    uint32_t version() const { return version_; }
    const std::vector<UpEntry>& entries() const { return entries_; }
    const UpEntry* find(std::string_view path) const;
    std::vector<uint8_t> read(const UpEntry& e) const;

private:
    std::filesystem::path file_;
    uint32_t version_ = 0;
    std::vector<UpEntry> entries_;
    std::unordered_map<std::string, size_t> index_;
};

// Zestaw pakietów nakładanych w kolejności dodawania: późniejszy wygrywa
// (jak Packlist.ini: Resource.up, potem pakiet językowy — ostatni wygrywa, AfEngine 0x100454b0 / UdsPack 0x10002280 [kod]).
class PackageSet {
public:
    void add(std::shared_ptr<UpArchive> archive) { archives_.push_back(std::move(archive)); }
    // Otwiera pakiety z Packlist.ini katalogu gry (bez niego: Resource.up + <język>.up).
    static PackageSet open_game_dir(const std::filesystem::path& game_dir, std::string_view language = {});
    // nazwy pakietów z Packlist.ini (Etap 226, AfEngine 0x100454b0); pusta lista — brak pliku
    static std::vector<std::string> packlist_names(const std::filesystem::path& game_dir, std::string_view language = {});

    std::optional<std::vector<uint8_t>> read(std::string_view path) const;
    bool exists(std::string_view path) const;
    const std::vector<std::shared_ptr<UpArchive>>& archives() const { return archives_; }
    // A loose file in the game folder (case-insensitive) when the archives do not have it.
    // The original reads those from disk. Empty when there is no game folder or no such file.
    std::filesystem::path loose(std::string_view path) const;
    const std::filesystem::path& game_dir() const { return game_dir_; }

private:
    std::vector<std::shared_ptr<UpArchive>> archives_;
    std::filesystem::path game_dir_;
};

} // namespace oa::formats
