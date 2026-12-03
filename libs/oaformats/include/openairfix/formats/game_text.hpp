#pragma once
// Teksty gry: pliki językowe <Język>.loc i odprawy misji (*.brf).
//
// Kodowanie: angielski, niemiecki, francuski, włoski — CP1252. Polski — WŁASNA TABLICA GRY (czcionka bitmapowa):
// polskie litery leżą pod innymi bajtami ($=ś, {=ć, [=ł, ]=Ł, §=Ś, ¨=ń, ä=ę, å=ą, ö=ó, ø=ź, ü=ż, Ü=Ż, Ö=Ó, Å=Ą, }=Ć, Ä=Ę).
// Potwierdzone glifami polskich czcionek gry (Polski.up: Graphics/Fonts/typewriter.fnt, aeroplane.fnt).
// Wyjątek: napisy okien systemowych Windows (np. id 3, 280–293 w Polski.loc) są w prawdziwym CP1250 —
// ich bajty nie pokrywają się z tablicą gry, więc pozostałe bajty ≥ 0x80 dekodujemy jako CP1250.
// Potwierdzone statystycznie na Polski.loc i 21 odprawach (docs/FILE_FORMATS.md, Etap 8).

#include <cstdint>
#include <map>
#include <span>
#include <string>
#include <string_view>
#include <vector>

namespace oa::formats {

std::string game_text_to_utf8(std::string_view raw, std::string_view language);

struct LocTable {
    std::map<int, std::string> text;     // id → UTF-8 (sekwencje \n zamienione na znak nowej linii)
    int bad_lines = 0;                   // wiersze niepasujące do `id "tekst"` (bez komentarzy #)
    int trailing_junk = 0;               // znaki po zamykającym cudzysłowie (literówki w plikach gry)
    const std::string* find(int id) const { auto it = text.find(id); return it == text.end() ? nullptr : &it->second; }
};
LocTable loc_parse(std::span<const uint8_t> data, std::string_view language);

// Odwołania @NNNN do tablicy językowej zamieniane na tekst (brak w tablicy → bez zmian).
std::string resolve_loc_refs(const std::string& s, const LocTable& loc);

struct Briefing {
    std::string name;                    // NAME
    std::string text, text2;             // TEXT, TXT2 (druga strona)
    std::string outline, outline2;       // OUTL, OUT2
    std::string primary, secondary;      // PRIM, SCND — cele
    std::string selected_aircraft;       // SELA
    std::vector<std::string> aircraft;   // AIRS (każdy chunk = jeden dozwolony samolot)
    std::vector<std::string> unknown_tags;
};
Briefing briefing_parse(std::span<const uint8_t> data, std::string_view language);   // rzuca std::runtime_error

// Znaczniki odpraw: <br> → nowa linia, <img 'ikona'>tekst</img> → tekst.
std::string briefing_markup_to_plain(const std::string& s);

} // namespace oa::formats
