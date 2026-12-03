#include "openairfix/formats/af_chunks.hpp"

#include <cstring>
#include <stdexcept>

namespace oa::formats {
namespace {
uint32_t rd32(const uint8_t* p) { uint32_t v; std::memcpy(&v, p, 4); return v; }  // little-endian host
}

AfContainer af_parse(std::span<const uint8_t> d) {
    if (d.size() < 8) throw std::runtime_error("af: plik za krótki");
    AfContainer c;
    c.root_tag.assign(reinterpret_cast<const char*>(d.data()), 4);
    const uint32_t size = rd32(d.data() + 4);
    if (size_t(size) + 8 != d.size()) throw std::runtime_error("af: rozmiar chunka głównego niezgodny");
    size_t o = 8;
    while (o < d.size()) {
        if (o + 8 > d.size()) throw std::runtime_error("af: ucięty nagłówek");
        const uint32_t s = rd32(d.data() + o + 4);
        if (o + 8 + s > d.size()) throw std::runtime_error("af: chunk poza plikiem");
        c.children.push_back({std::string(reinterpret_cast<const char*>(d.data() + o), 4), d.subspan(o + 8, s)});
        o += 8 + s;
    }
    return c;
}

std::optional<std::string> AfContainer::string_of(std::string_view tag) const {
    for (const auto& ch : children) {
        if (ch.tag != tag) continue;
        std::string s(reinterpret_cast<const char*>(ch.data.data()), ch.data.size());
        if (auto z = s.find('\0'); z != std::string::npos) s.resize(z);
        return s;
    }
    return std::nullopt;
}

} // namespace oa::formats
