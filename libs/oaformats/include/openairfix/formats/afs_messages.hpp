#pragma once
// Komunikaty misji w skryptach AFS (tekst źródłowy, C-podobny, CP1252, CRLF).
// Dwie postacie wywołania:
//   Message( 1100, "Start with picking up paint and glue.", 10.0 );   // id → <Język>.loc (tłumaczone)
//   Message( "Laundry room accessible", 8 );                          // tylko angielski, bez tłumaczeń w oryginale
// Komentarze // i /* */ są pomijane (w skryptach są zakomentowane wywołania).

#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace oa::formats {

struct AfsMessage {
    std::optional<int> loc_id;   // brak = komunikat nielokalizowany
    std::string text;            // tekst z wywołania (UTF-8; w oryginale angielski)
    double duration = 0;         // czas wyświetlania w sekundach
    int line = 0;                // wiersz w skrypcie (1…)
};

// Rzuca std::runtime_error tylko przy niezamkniętym napisie/komentarzu; wywołania o innej postaci są pomijane
// i liczone w `skipped`.
std::vector<AfsMessage> afs_find_messages(std::string_view source, int* skipped = nullptr);

} // namespace oa::formats
