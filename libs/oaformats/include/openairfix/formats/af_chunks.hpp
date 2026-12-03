#pragma once
// Kontener chunków Airfix (AfChunkContainer): char[4] tag, u32 rozmiar (bez nagłówka), dane.
// Używany przez .object/.level/.world/.brf/.roster. Tu: minimalny odczyt pól tekstowych .object.

#include <cstdint>
#include <optional>
#include <span>
#include <string>
#include <vector>

namespace oa::formats {

struct AfChunk {
    std::string tag;
    std::span<const uint8_t> data;
};

// Chunk główny + jego bezpośrednie dzieci. Rzuca std::runtime_error przy niespójnych rozmiarach.
struct AfContainer {
    std::string root_tag;
    std::vector<AfChunk> children;
    std::optional<std::string> string_of(std::string_view tag) const;  // pierwszy chunk jako napis \0
};

AfContainer af_parse(std::span<const uint8_t> data);

} // namespace oa::formats
