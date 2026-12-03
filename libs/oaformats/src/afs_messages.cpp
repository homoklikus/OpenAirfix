#include "openairfix/formats/afs_messages.hpp"

#include <cctype>
#include <cstdlib>
#include <stdexcept>

#include "openairfix/formats/up_archive.hpp"

namespace oa::formats {

namespace {

struct Lexer {
    std::string_view s;
    size_t i = 0;
    int line = 1;

    void skip_ws_comments() {
        for (;;) {
            while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) { if (s[i] == '\n') ++line; ++i; }
            if (i + 1 < s.size() && s[i] == '/' && s[i + 1] == '/') { while (i < s.size() && s[i] != '\n') ++i; continue; }
            if (i + 1 < s.size() && s[i] == '/' && s[i + 1] == '*') {
                const size_t e = s.find("*/", i + 2);
                if (e == std::string_view::npos) throw std::runtime_error("niezamknięty komentarz /*");
                for (size_t k = i; k < e; ++k) if (s[k] == '\n') ++line;
                i = e + 2;
                continue;
            }
            return;
        }
    }
    bool eat(char c) { skip_ws_comments(); if (i < s.size() && s[i] == c) { ++i; return true; } return false; }
    std::optional<std::string> string_lit() {
        skip_ws_comments();
        if (i >= s.size() || s[i] != '"') return std::nullopt;
        std::string out;
        for (++i; i < s.size() && s[i] != '"'; ++i) {
            if (s[i] == '\\' && i + 1 < s.size()) { ++i; out += s[i] == 'n' ? '\n' : s[i]; continue; }
            if (s[i] == '\n') throw std::runtime_error("niezamknięty napis w wierszu " + std::to_string(line));
            out += s[i];
        }
        if (i >= s.size()) throw std::runtime_error("niezamknięty napis");
        ++i;
        return out;
    }
    std::optional<double> number(bool integer_only) {
        skip_ws_comments();
        const char* b = s.data() + i;
        char* e = nullptr;
        const double v = std::strtod(b, &e);
        if (e == b) return std::nullopt;
        if (integer_only && std::string_view(b, size_t(e - b)).find_first_of(".eE") != std::string_view::npos) return std::nullopt;
        i += size_t(e - b);
        return v;
    }
};

} // namespace

std::vector<AfsMessage> afs_find_messages(std::string_view source, int* skipped) {
    std::vector<AfsMessage> out;
    int skip = 0;
    Lexer L{source};
    while (true) {
        L.skip_ws_comments();
        if (L.i >= source.size()) break;
        const char c = source[L.i];
        if (c == '"') { L.string_lit(); continue; }   // napisy poza Message() — nie szukamy w nich słów
        if (std::isalpha(static_cast<unsigned char>(c)) || c == '_') {
            const size_t b = L.i;
            while (L.i < source.size() && (std::isalnum(static_cast<unsigned char>(source[L.i])) || source[L.i] == '_')) ++L.i;
            if (source.substr(b, L.i - b) != "Message") continue;
            const int line = L.line;
            const size_t save = L.i;
            const int save_line = L.line;
            AfsMessage m;
            m.line = line;
            bool ok = L.eat('(');
            if (ok) {
                if (auto id = L.number(true)) { m.loc_id = int(*id); ok = L.eat(','); }
                if (ok) { auto t = L.string_lit(); ok = bool(t); if (ok) m.text = cp1252_to_utf8(*t); }
                if (ok) ok = L.eat(',');
                if (ok) { auto d = L.number(false); ok = bool(d); if (ok) m.duration = *d; }
                if (ok) ok = L.eat(')');
            }
            if (ok) out.push_back(std::move(m));
            else { ++skip; L.i = save; L.line = save_line; }
            continue;
        }
        ++L.i;
    }
    if (skipped) *skipped = skip;
    return out;
}

} // namespace oa::formats
