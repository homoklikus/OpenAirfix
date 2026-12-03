#include "openairfix/formats/game_text.hpp"

#include <cctype>
#include <regex>
#include <stdexcept>

#include "openairfix/formats/af_chunks.hpp"
#include "openairfix/formats/up_archive.hpp"

namespace oa::formats {

namespace {

const char16_t kCp1250[128] = {
    0x20AC, 0xFFFD, 0x201A, 0xFFFD, 0x201E, 0x2026, 0x2020, 0x2021,
    0xFFFD, 0x2030, 0x0160, 0x2039, 0x015A, 0x0164, 0x017D, 0x0179,
    0xFFFD, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0xFFFD, 0x2122, 0x0161, 0x203A, 0x015B, 0x0165, 0x017E, 0x017A,
    0x00A0, 0x02C7, 0x02D8, 0x0141, 0x00A4, 0x0104, 0x00A6, 0x00A7,
    0x00A8, 0x00A9, 0x015E, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x017B,
    0x00B0, 0x00B1, 0x02DB, 0x0142, 0x00B4, 0x00B5, 0x00B6, 0x00B7,
    0x00B8, 0x0105, 0x015F, 0x00BB, 0x013D, 0x02DD, 0x013E, 0x017C,
    0x0154, 0x00C1, 0x00C2, 0x0102, 0x00C4, 0x0139, 0x0106, 0x00C7,
    0x010C, 0x00C9, 0x0118, 0x00CB, 0x011A, 0x00CD, 0x00CE, 0x010E,
    0x0110, 0x0143, 0x0147, 0x00D3, 0x00D4, 0x0150, 0x00D6, 0x00D7,
    0x0158, 0x016E, 0x00DA, 0x0170, 0x00DC, 0x00DD, 0x0162, 0x00DF,
    0x0155, 0x00E1, 0x00E2, 0x0103, 0x00E4, 0x013A, 0x0107, 0x00E7,
    0x010D, 0x00E9, 0x0119, 0x00EB, 0x011B, 0x00ED, 0x00EE, 0x010F,
    0x0111, 0x0144, 0x0148, 0x00F3, 0x00F4, 0x0151, 0x00F6, 0x00F7,
    0x0159, 0x016F, 0x00FA, 0x0171, 0x00FC, 0x00FD, 0x0163, 0x02D9
};

void put_utf8(std::string& o, uint32_t cp) {
    if (cp < 0x80) o += char(cp);
    else if (cp < 0x800) { o += char(0xC0 | (cp >> 6)); o += char(0x80 | (cp & 0x3F)); }
    else { o += char(0xE0 | (cp >> 12)); o += char(0x80 | ((cp >> 6) & 0x3F)); o += char(0x80 | (cp & 0x3F)); }
}

uint32_t polish_game_char(uint8_t b) {
    switch (b) {
    case 0x24: return 0x015B;  // $ → ś
    case 0x7B: return 0x0107;  // { → ć
    case 0x5B: return 0x0142;  // [ → ł
    case 0x5D: return 0x0141;  // ] → Ł
    case 0xA7: return 0x015A;  // § → Ś
    case 0xA8: return 0x0144;  // ¨ → ń
    case 0xE4: return 0x0119;  // ä → ę
    case 0xE5: return 0x0105;  // å → ą
    case 0xF6: return 0x00F3;  // ö → ó
    case 0xF8: return 0x017A;  // ø → ź
    case 0xFC: return 0x017C;  // ü → ż
    case 0xDC: return 0x017B;  // Ü → Ż
    case 0xD6: return 0x00D3;  // Ö → Ó
    case 0xC5: return 0x0104;  // Å → Ą
    case 0x7D: return 0x0106;  // } → Ć  (tylko glif w czcionce aeroplane.fnt)
    case 0xC4: return 0x0118;  // Ä → Ę  (tylko glif w czcionce aeroplane.fnt)
    default: return b < 0x80 ? b : kCp1250[b - 0x80];
    }
}

bool is_polish(std::string_view language) {
    std::string l(language);
    for (char& c : l) c = char(std::tolower(static_cast<unsigned char>(c)));
    return l == "polski" || l == "polish" || l == "pl";
}

} // namespace

std::string game_text_to_utf8(std::string_view raw, std::string_view language) {
    if (!is_polish(language)) return cp1252_to_utf8(raw);
    std::string o;
    o.reserve(raw.size() + raw.size() / 8);
    for (char c : raw) put_utf8(o, polish_game_char(static_cast<uint8_t>(c)));
    return o;
}

LocTable loc_parse(std::span<const uint8_t> data, std::string_view language) {
    LocTable t;
    std::string_view s(reinterpret_cast<const char*>(data.data()), data.size());
    size_t pos = 0;
    while (pos < s.size()) {
        size_t nl = s.find('\n', pos);
        if (nl == std::string_view::npos) nl = s.size();
        std::string_view line = s.substr(pos, nl - pos);
        pos = nl + 1;
        while (!line.empty() && (line.back() == '\r' || line.back() == ' ' || line.back() == '\t')) line.remove_suffix(1);
        size_t i = 0;
        while (i < line.size() && (line[i] == ' ' || line[i] == '\t')) ++i;
        if (i == line.size() || line[i] == '#') continue;              // pusty wiersz albo komentarz
        size_t j = i;
        while (j < line.size() && std::isdigit(static_cast<unsigned char>(line[j]))) ++j;
        const size_t q1 = line.find('"', j), q2 = line.rfind('"');    // tekst do OSTATNIEGO cudzysłowu
        if (j == i || q1 == std::string_view::npos || q2 <= q1) { ++t.bad_lines; continue; }
        if (q2 != line.size() - 1) ++t.trailing_junk;                  // np. Polski.loc id 2000: `"…".`
        const int id = std::stoi(std::string(line.substr(i, j - i)));
        std::string raw(line.substr(q1 + 1, q2 - q1 - 1));
        std::string txt = game_text_to_utf8(raw, language);
        for (size_t k = 0; (k = txt.find("\\n", k)) != std::string::npos;) txt.replace(k, 2, "\n");
        t.text[id] = std::move(txt);
    }
    return t;
}

std::string resolve_loc_refs(const std::string& s, const LocTable& loc) {
    static const std::regex ref("@([0-9]+)");
    std::string out;
    auto it = std::sregex_iterator(s.begin(), s.end(), ref);
    size_t last = 0;
    for (; it != std::sregex_iterator(); ++it) {
        out += s.substr(last, size_t(it->position()) - last);
        const std::string* t = loc.find(std::stoi((*it)[1]));
        out += t ? *t : it->str();
        last = size_t(it->position() + it->length());
    }
    return out + s.substr(last);
}

Briefing briefing_parse(std::span<const uint8_t> data, std::string_view language) {
    const AfContainer c = af_parse(data);
    if (c.root_tag != "BRIF") throw std::runtime_error("to nie jest odprawa BRIF: " + c.root_tag);
    Briefing b;
    for (const auto& ch : c.children) {
        std::string raw(reinterpret_cast<const char*>(ch.data.data()), ch.data.size());
        if (const auto z = raw.find('\0'); z != std::string::npos) raw.resize(z);
        const std::string t = game_text_to_utf8(raw, language);
        if (ch.tag == "NAME") b.name = t;
        else if (ch.tag == "TEXT") b.text = t;
        else if (ch.tag == "TXT2") b.text2 = t;
        else if (ch.tag == "OUTL") b.outline = t;
        else if (ch.tag == "OUT2") b.outline2 = t;
        else if (ch.tag == "PRIM") b.primary = t;
        else if (ch.tag == "SCND") b.secondary = t;
        else if (ch.tag == "SELA") b.selected_aircraft = t;
        else if (ch.tag == "AIRS") b.aircraft.push_back(t);
        else b.unknown_tags.push_back(ch.tag);
    }
    return b;
}

std::string briefing_markup_to_plain(const std::string& s) {
    static const std::regex br("<br>", std::regex::icase), img("<img\\s+'[^']*'>", std::regex::icase), endimg("</img>", std::regex::icase);
    return std::regex_replace(std::regex_replace(std::regex_replace(s, br, "\n"), img, ""), endimg, "");
}

} // namespace oa::formats
