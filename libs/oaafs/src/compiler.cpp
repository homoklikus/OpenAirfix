// Kompilator AFS: lekser → drzewo składni → sprawdzanie typów → kod bajtowy.
#include <openairfix/afs/afs.hpp>

#include "bytecode.hpp"

#include <algorithm>
#include <cctype>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <set>
#include <sstream>

namespace openairfix::afs {

namespace fs = std::filesystem;

namespace {

bool iequals(std::string_view a, std::string_view b) {
  if (a.size() != b.size()) return false;
  for (std::size_t i = 0; i < a.size(); ++i)
    if (std::tolower(static_cast<unsigned char>(a[i])) != std::tolower(static_cast<unsigned char>(b[i])))
      return false;
  return true;
}

// ------------------------------------------------------------------ lekser

enum class Tok { End, Ident, Int, Float, String, Punct, Include };

struct Token {
  Tok kind = Tok::End;
  std::string text;  // identyfikator / napis (po rozwinięciu \x) / znak przestankowy
  std::int32_t ival = 0;
  float fval = 0;
  int file = 0;
  int line = 0;
};

struct SourceSet {
  std::vector<std::string> files;  // ścieżki do komunikatów
};

class Lexer {
 public:
  Lexer(const std::string& src, int file, std::vector<Diagnostic>& diag, const std::string& fname)
      : s_(src), file_(file), diag_(diag), fname_(fname) {}

  std::vector<Token> run() {
    std::vector<Token> out;
    for (;;) {
      skip_ws();
      Token t;
      t.file = file_;
      t.line = line_;
      if (p_ >= s_.size()) break;
      char c = s_[p_];
      if (c == '#') {
        std::size_t q = p_ + 1;
        while (q < s_.size() && std::isalpha(static_cast<unsigned char>(s_[q]))) ++q;
        std::string word = s_.substr(p_ + 1, q - p_ - 1);
        p_ = q;
        if (word != "include") {
          error("nieznana dyrektywa #" + word);
          skip_line();
          continue;
        }
        skip_ws_line();
        if (p_ < s_.size() && s_[p_] == '"') {
          t.kind = Tok::Include;
          t.text = read_string();
          out.push_back(t);
        } else {
          error("#include bez nazwy pliku");
          skip_line();
        }
        continue;
      }
      if (std::isalpha(static_cast<unsigned char>(c)) || c == '_') {
        std::size_t q = p_;
        while (q < s_.size() && (std::isalnum(static_cast<unsigned char>(s_[q])) || s_[q] == '_')) ++q;
        t.kind = Tok::Ident;
        t.text = s_.substr(p_, q - p_);
        p_ = q;
        out.push_back(t);
        continue;
      }
      if (std::isdigit(static_cast<unsigned char>(c)) ||
          (c == '.' && p_ + 1 < s_.size() && std::isdigit(static_cast<unsigned char>(s_[p_ + 1])))) {
        std::size_t q = p_;
        bool is_float = false;
        while (q < s_.size() && std::isdigit(static_cast<unsigned char>(s_[q]))) ++q;
        if (q < s_.size() && s_[q] == '.' &&
            !(q + 1 < s_.size() && std::isalpha(static_cast<unsigned char>(s_[q + 1])))) {
          is_float = true;
          ++q;
          while (q < s_.size() && std::isdigit(static_cast<unsigned char>(s_[q]))) ++q;
        }
        if (q < s_.size() && (s_[q] == 'e' || s_[q] == 'E') && q + 1 < s_.size() &&
            (std::isdigit(static_cast<unsigned char>(s_[q + 1])) || s_[q + 1] == '-' || s_[q + 1] == '+')) {
          is_float = true;
          q += 2;
          while (q < s_.size() && std::isdigit(static_cast<unsigned char>(s_[q]))) ++q;
        }
        std::string num = s_.substr(p_, q - p_);
        if (q < s_.size() && (s_[q] == 'f' || s_[q] == 'F')) { is_float = true; ++q; }
        p_ = q;
        if (is_float) { t.kind = Tok::Float; t.fval = std::strtof(num.c_str(), nullptr); }
        else { t.kind = Tok::Int; t.ival = static_cast<std::int32_t>(std::strtol(num.c_str(), nullptr, 10)); }
        out.push_back(t);
        continue;
      }
      if (c == '"') {
        t.kind = Tok::String;
        t.text = read_string();
        out.push_back(t);
        continue;
      }
      static const char* two[] = {"&&", "||", "==", "!=", "<=", ">=", "<<", ">>"};
      bool matched = false;
      for (const char* op : two) {
        if (s_.compare(p_, 2, op) == 0) {
          t.kind = Tok::Punct; t.text = op; p_ += 2; out.push_back(t); matched = true; break;
        }
      }
      if (matched) continue;
      if (std::strchr("{}()[];,.=+-*/%<>!&|^~:", c)) {
        t.kind = Tok::Punct; t.text = std::string(1, c); ++p_; out.push_back(t);
        continue;
      }
      error(std::string("nieznany znak '") + c + "'");
      ++p_;
    }
    Token e;
    e.kind = Tok::End;
    e.file = file_;
    e.line = line_;
    out.push_back(e);
    return out;
  }

 private:
  void error(const std::string& m) { diag_.push_back({fname_, line_, true, m}); }
  void skip_line() { while (p_ < s_.size() && s_[p_] != '\n') ++p_; }
  void skip_ws_line() { while (p_ < s_.size() && (s_[p_] == ' ' || s_[p_] == '\t')) ++p_; }
  void skip_ws() {
    for (;;) {
      while (p_ < s_.size() && std::isspace(static_cast<unsigned char>(s_[p_]))) { if (s_[p_] == '\n') ++line_; ++p_; }
      if (s_.compare(p_, 2, "//") == 0) { skip_line(); continue; }
      if (s_.compare(p_, 2, "/*") == 0) {
        std::size_t e = s_.find("*/", p_ + 2);
        std::size_t stop = e == std::string::npos ? s_.size() : e + 2;
        line_ += static_cast<int>(std::count(s_.begin() + static_cast<long>(p_), s_.begin() + static_cast<long>(stop), '\n'));
        if (e == std::string::npos) error("niezamknięty komentarz /*");
        p_ = stop;
        continue;
      }
      break;
    }
  }
  std::string read_string() {
    std::string r;
    ++p_;  // "
    while (p_ < s_.size() && s_[p_] != '"') {
      char c = s_[p_++];
      if (c == '\n') { ++line_; error("napis przez koniec linii"); break; }
      if (c == '\\' && p_ < s_.size()) {
        char e = s_[p_++];
        switch (e) {
          case 'n': r += '\n'; break;
          case 't': r += '\t'; break;
          case 'r': r += '\r'; break;
          case '"': r += '"'; break;
          case '\\': r += '\\'; break;
          default: r += '\\'; r += e; break;
        }
        continue;
      }
      r += c;
    }
    if (p_ < s_.size()) ++p_;
    return r;
  }

  const std::string& s_;
  std::size_t p_ = 0;
  int line_ = 1;
  int file_;
  std::vector<Diagnostic>& diag_;
  std::string fname_;
};

// ------------------------------------------------------------------ AST

struct Expr;
using ExprP = std::unique_ptr<Expr>;
enum class EK { Int, Float, Str, Name, Call, Member, Unary, Binary, Vec };
struct Expr {
  EK k;
  int file = 0, line = 0;
  std::int32_t ival = 0;
  float fval = 0;
  std::string text;  // nazwa / napis / operator / składowa
  std::vector<ExprP> args;
};

struct Stmt;
using StmtP = std::unique_ptr<Stmt>;
enum class SK { Block, Decl, Assign, ExprS, If, While, Break, Continue, Return, Kill, Wait, Sync, Solitare, Empty };
struct Stmt {
  SK k;
  int file = 0, line = 0;
  std::vector<StmtP> body;      // Block
  Type type = Type::Void;       // Decl
  std::string name;             // Decl / Assign (cel)
  std::string member;           // Assign do .x/.y/.z
  ExprP a, b;                   // wyrażenia
  StmtP then_s, else_s;         // If / While(then_s)
};

struct EventAst {
  std::string name;
  EventKind kind = EventKind::Event;
  std::vector<Variable> params;
  ExprP cond;  // akcja: warunek, timer: czas
  StmtP body;
  int file = 0, line = 0;
};

struct ObjectAst {
  std::string name;
  std::vector<std::string> inherits;
  std::vector<Variable> vars;
  std::vector<int> var_lines;
  std::vector<EventAst> events;
  int file = 0, line = 0;
};

std::optional<Type> type_from_word(const std::string& w) {
  if (w == "int" || w == "bool") return Type::Int;
  if (w == "float") return Type::Float;
  if (w == "string") return Type::Str;
  if (w == "coord3d") return Type::Vec;
  if (w == "trigger") return Type::Trig;
  return std::nullopt;
}

// ------------------------------------------------------------------ parser

class Parser {
 public:
  Parser(std::vector<Token>&& toks, SourceSet& src, std::vector<Diagnostic>& diag)
      : t_(std::move(toks)), src_(src), diag_(diag) {}

  std::vector<ObjectAst> run() {
    std::vector<ObjectAst> objs;
    while (!at_end()) {
      if (is_word("object")) {
        objs.push_back(parse_object());
      } else {
        error("oczekiwano 'object'");
        sync_to_brace_level0();
      }
      if (errors_ > 50) break;
    }
    return objs;
  }

 private:
  const Token& cur() const { return t_[i_]; }
  const Token& peek(int n = 1) const { return t_[std::min(i_ + n, t_.size() - 1)]; }
  bool at_end() const { return cur().kind == Tok::End; }
  bool is_word(const char* w) const { return cur().kind == Tok::Ident && cur().text == w; }
  bool is_punct(const char* p) const { return cur().kind == Tok::Punct && cur().text == p; }
  void next() { if (!at_end()) ++i_; }
  bool accept(const char* p) { if (is_punct(p)) { next(); return true; } return false; }
  void expect(const char* p) {
    if (!accept(p)) error(std::string("oczekiwano '") + p + "', jest '" + describe(cur()) + "'");
  }
  static std::string describe(const Token& t) {
    switch (t.kind) {
      case Tok::End: return "koniec pliku";
      case Tok::Int: return std::to_string(t.ival);
      case Tok::Float: return std::to_string(t.fval);
      case Tok::String: return "\"" + t.text + "\"";
      default: return t.text;
    }
  }
  std::string ident() {
    if (cur().kind != Tok::Ident) { error("oczekiwano nazwy, jest '" + describe(cur()) + "'"); return "?"; }
    std::string s = cur().text;
    next();
    return s;
  }
  void error(const std::string& m) {
    ++errors_;
    diag_.push_back({src_.files[cur().file], cur().line, true, m});
  }
  void sync_to_brace_level0() {
    int depth = 0;
    while (!at_end()) {
      if (is_punct("{")) ++depth;
      if (is_punct("}")) { --depth; if (depth <= 0) { next(); return; } }
      next();
    }
  }
  void sync_stmt() {
    while (!at_end() && !is_punct(";") && !is_punct("}")) next();
    accept(";");
  }

  ObjectAst parse_object() {
    ObjectAst o;
    o.file = cur().file;
    o.line = cur().line;
    next();  // object
    o.name = ident();
    expect("{");
    bool members_started = false;
    while (!at_end() && !is_punct("}")) {
      if (is_word("inherit")) {
        if (members_started) error("inherit musi być przed innymi deklaracjami obiektu");
        next();
        o.inherits.push_back(ident());
        while (accept(",")) o.inherits.push_back(ident());
        expect(";");
        continue;
      }
      members_started = true;
      if (is_word("event")) { o.events.push_back(parse_event(EventKind::Event)); continue; }
      if (is_word("action")) { o.events.push_back(parse_event(EventKind::Action)); continue; }
      if (is_word("timer")) { o.events.push_back(parse_event(EventKind::Timer)); continue; }
      if (cur().kind == Tok::Ident) {
        if (auto ty = type_from_word(cur().text)) {
          next();
          do {
            int line = cur().line;
            o.vars.push_back({ident(), *ty});
            o.var_lines.push_back(line);
          } while (accept(","));
          expect(";");
          continue;
        }
      }
      error("nieoczekiwane '" + describe(cur()) + "' w obiekcie " + o.name);
      sync_stmt();
    }
    expect("}");
    accept(";");
    return o;
  }

  EventAst parse_event(EventKind kind) {
    EventAst e;
    e.kind = kind;
    e.file = cur().file;
    e.line = cur().line;
    next();
    e.name = ident();
    if (kind == EventKind::Event) {
      if (accept("(")) {
        while (!at_end() && !is_punct(")")) {
          auto ty = cur().kind == Tok::Ident ? type_from_word(cur().text) : std::nullopt;
          if (!ty) { error("oczekiwano typu parametru"); sync_stmt(); continue; }
          next();
          e.params.push_back({ident(), *ty});
          if (!accept(";")) accept(",");
        }
        expect(")");
      }
    } else {
      expect("(");
      if (!is_punct(")")) e.cond = parse_expr();
      expect(")");
      if (!e.cond)
        error(kind == EventKind::Action ? "akcja bez warunku" : "timer bez czasu");
    }
    e.body = parse_block();
    return e;
  }

  StmtP make(SK k) {
    auto s = std::make_unique<Stmt>();
    s->k = k;
    s->file = cur().file;
    s->line = cur().line;
    return s;
  }

  StmtP parse_block() {
    auto b = make(SK::Block);
    expect("{");
    while (!at_end() && !is_punct("}")) {
      std::size_t before = i_;
      b->body.push_back(parse_stmt());
      if (i_ == before) next();  // ochrona przed zapętleniem
      if (errors_ > 50) break;
    }
    expect("}");
    return b;
  }

  StmtP parse_stmt() {
    if (is_punct("{")) return parse_block();
    if (accept(";")) return make(SK::Empty);
    if (cur().kind == Tok::Ident) {
      const std::string& w = cur().text;
      if (auto ty = type_from_word(w)) {
        // deklaracja (może być kilka: int a, b = 1;) → blok deklaracji
        auto blk = make(SK::Block);
        next();
        do {
          auto d = make(SK::Decl);
          d->type = *ty;
          d->name = ident();
          if (accept("=")) d->a = parse_expr();
          blk->body.push_back(std::move(d));
        } while (accept(","));
        expect(";");
        if (blk->body.size() == 1) return std::move(blk->body[0]);
        blk->k = SK::Block;
        blk->name = "decl";  // znacznik: bez nowego zakresu
        return blk;
      }
      if (w == "if") {
        auto s = make(SK::If);
        next();
        expect("(");
        s->a = parse_expr();
        expect(")");
        s->then_s = parse_stmt();
        if (is_word("else")) { next(); s->else_s = parse_stmt(); }
        return s;
      }
      if (w == "while") {
        auto s = make(SK::While);
        next();
        expect("(");
        s->a = parse_expr();
        expect(")");
        s->then_s = parse_stmt();
        return s;
      }
      if (w == "break") { auto s = make(SK::Break); next(); expect(";"); return s; }
      if (w == "continue") { auto s = make(SK::Continue); next(); expect(";"); return s; }
      if (w == "return") { auto s = make(SK::Return); next(); expect(";"); return s; }
      if (w == "kill") { auto s = make(SK::Kill); next(); expect(";"); return s; }
      if (w == "wait") {
        auto s = make(SK::Wait);
        next();
        expect("(");
        s->a = parse_expr();
        expect(")");
        expect(";");
        return s;
      }
      if (w == "sync") {
        auto s = make(SK::Sync);
        next();
        expect("(");
        s->a = parse_expr();
        if (accept(",")) s->b = parse_expr();
        expect(")");
        expect(";");
        return s;
      }
      if (w == "solitare") {
        auto s = make(SK::Solitare);
        next();
        s->then_s = parse_stmt();
        return s;
      }
      // przypisanie: nazwa [.x] = wyrażenie
      if (peek().kind == Tok::Punct && peek().text == "=") {
        auto s = make(SK::Assign);
        s->name = ident();
        next();  // =
        s->a = parse_expr();
        expect(";");
        return s;
      }
      if (peek().kind == Tok::Punct && peek().text == "." && peek(2).kind == Tok::Ident &&
          peek(3).kind == Tok::Punct && peek(3).text == "=") {
        auto s = make(SK::Assign);
        s->name = ident();
        next();  // .
        s->member = ident();
        next();  // =
        s->a = parse_expr();
        expect(";");
        return s;
      }
    }
    auto s = make(SK::ExprS);
    s->a = parse_expr();
    expect(";");
    return s;
  }

  ExprP mk(EK k) {
    auto e = std::make_unique<Expr>();
    e->k = k;
    e->file = cur().file;
    e->line = cur().line;
    return e;
  }
  ExprP binary(std::string op, ExprP l, ExprP r) {
    auto e = std::make_unique<Expr>();
    e->k = EK::Binary;
    e->file = l->file;
    e->line = l->line;
    e->text = std::move(op);
    e->args.push_back(std::move(l));
    e->args.push_back(std::move(r));
    return e;
  }
  bool is_op(std::initializer_list<const char*> ops, std::string& which) {
    for (const char* o : ops) {
      if (is_punct(o) || (cur().kind == Tok::Ident && cur().text == o)) { which = o; return true; }
    }
    return false;
  }

  ExprP parse_expr() { return parse_or(); }
  ExprP parse_or() {
    auto l = parse_and();
    std::string op;
    while (is_op({"||", "or", "OR"}, op)) { next(); l = binary("||", std::move(l), parse_and()); }
    return l;
  }
  ExprP parse_and() {
    auto l = parse_bor();
    std::string op;
    while (is_op({"&&", "and", "AND"}, op)) { next(); l = binary("&&", std::move(l), parse_bor()); }
    return l;
  }
  ExprP parse_bor() {
    auto l = parse_band();
    while (is_punct("|")) { next(); l = binary("|", std::move(l), parse_band()); }
    return l;
  }
  ExprP parse_band() {
    auto l = parse_eq();
    while (is_punct("&")) { next(); l = binary("&", std::move(l), parse_eq()); }
    return l;
  }
  ExprP parse_eq() {
    auto l = parse_rel();
    std::string op;
    while (is_op({"==", "!="}, op)) { next(); l = binary(op, std::move(l), parse_rel()); }
    return l;
  }
  ExprP parse_rel() {
    auto l = parse_shift();
    std::string op;
    while (is_op({"<=", ">=", "<", ">"}, op)) { next(); l = binary(op, std::move(l), parse_shift()); }
    return l;
  }
  // '<<' joins strings, as in the original ("$unique" << n). Below + and -, above the comparisons,
  // which is C++ precedence. The lexer already has the token.
  ExprP parse_shift() {
    auto l = parse_add();
    std::string op;
    while (is_op({"<<"}, op)) { next(); l = binary(op, std::move(l), parse_add()); }
    return l;
  }
  ExprP parse_add() {
    auto l = parse_mul();
    std::string op;
    while (is_op({"+", "-"}, op)) { next(); l = binary(op, std::move(l), parse_mul()); }
    return l;
  }
  ExprP parse_mul() {
    auto l = parse_unary();
    std::string op;
    while (is_op({"*", "/", "%"}, op)) { next(); l = binary(op, std::move(l), parse_unary()); }
    return l;
  }
  ExprP parse_unary() {
    std::string op;
    if (is_op({"!", "not", "-", "+"}, op)) {
      auto e = mk(EK::Unary);
      next();
      e->text = (op == "not") ? "!" : op;
      e->args.push_back(parse_unary());
      if (e->text == "+") return std::move(e->args[0]);
      return e;
    }
    return parse_postfix();
  }
  ExprP parse_postfix() {
    auto e = parse_primary();
    while (is_punct(".")) {
      next();
      auto m = mk(EK::Member);
      m->text = ident();
      m->args.push_back(std::move(e));
      e = std::move(m);
    }
    return e;
  }
  ExprP parse_primary() {
    const Token& t = cur();
    if (t.kind == Tok::Int) { auto e = mk(EK::Int); e->ival = t.ival; next(); return e; }
    if (t.kind == Tok::Float) { auto e = mk(EK::Float); e->fval = t.fval; next(); return e; }
    if (t.kind == Tok::String) { auto e = mk(EK::Str); e->text = t.text; next(); return e; }
    if (accept("(")) {
      auto e = parse_expr();
      expect(")");
      return e;
    }
    if (t.kind == Tok::Ident) {
      auto e = mk(EK::Name);
      e->text = t.text;
      next();
      if (accept("(")) {
        e->k = (e->text == "coord3d") ? EK::Vec : EK::Call;
        if (!is_punct(")")) {
          do e->args.push_back(parse_expr()); while (accept(","));
        }
        expect(")");
      }
      return e;
    }
    error("oczekiwano wyrażenia, jest '" + describe(t) + "'");
    auto e = mk(EK::Int);
    next();
    return e;
  }

  std::vector<Token> t_;
  std::size_t i_ = 0;
  SourceSet& src_;
  std::vector<Diagnostic>& diag_;
  int errors_ = 0;
};

// ------------------------------------------------------------------ generowanie kodu

struct Scope {
  std::vector<std::pair<std::string, std::pair<std::size_t, Type>>> vars;  // nazwa → (slot, typ)
};

struct LoopCtx {
  std::size_t continue_target = 0;
  std::vector<std::size_t> breaks;     // adresy do uzupełnienia
  bool is_action = false;              // continue w ciele akcji: powrót do odpytywania
};

class CodeGen {
 public:
  CodeGen(Program& prog, SourceSet& src, std::vector<Diagnostic>& diag) : prog_(prog), src_(src), diag_(diag) {}

  bool add_object(ObjectAst& ast) {
    if (prog_.find_object(ast.name)) {
      // jak w oryginale: nowa definicja zastępuje starą (pliki *_setup.afs w kolejnych misjach)
      auto it = std::find_if(prog_.objects.begin(), prog_.objects.end(),
                             [&](auto& o) { return iequals(o->name, ast.name); });
      warn(ast.file, ast.line, "obiekt " + ast.name + " zdefiniowany ponownie — zastępuję");
      prog_.objects.erase(it);
    }
    auto obj = std::make_unique<Object>();
    obj->name = ast.name;
    obj->file = src_.files[ast.file];
    obj->line = ast.line;
    for (auto& b : ast.inherits) {
      const Object* base = prog_.find_object(b);
      if (!base) { error(ast.file, ast.line, "dziedziczony obiekt '" + b + "' niezadeklarowany"); continue; }
      obj->bases.push_back(base);
      for (auto& v : base->vars) obj->vars.push_back(v);
    }
    std::set<std::string> own;
    for (std::size_t i = 0; i < ast.vars.size(); ++i) {
      auto& v = ast.vars[i];
      if (!own.insert(v.name).second)
        error(ast.file, ast.var_lines[i], "zmienna obiektu " + v.name + " zadeklarowana ponownie");
      obj->vars.push_back(v);
    }
    // zmienne „już zadziałało” dla akcji i timerów
    std::set<std::string> names;
    for (auto& e : ast.events) {
      if (!names.insert(e.name).second)
        error(e.file, e.line, "zdarzenie/akcja " + e.name + " zadeklarowane ponownie");
      if (e.kind != EventKind::Event) obj->vars.push_back({e.name, Type::Int});
    }
    // ciała: najpierw sygnatury (wywołania w przód)
    for (auto& e : ast.events) {
      Event ev;
      ev.name = e.name;
      ev.kind = e.kind;
      ev.params = e.params;
      ev.line = e.line;
      ev.file = src_.files[e.file];
      obj->events.push_back(std::move(ev));
    }
    obj_ = obj.get();
    for (std::size_t i = 0; i < ast.events.size(); ++i) gen_event(ast.events[i], obj->events[i]);
    obj_ = nullptr;
    prog_.objects.push_back(std::move(obj));
    return true;
  }

 private:
  void error(int file, int line, const std::string& m) { diag_.push_back({src_.files[file], line, true, m}); }
  void warn(int file, int line, const std::string& m) { diag_.push_back({src_.files[file], line, false, m}); }

  // ---- emisja
  std::vector<std::int32_t>* code_ = nullptr;
  std::size_t emit(std::int32_t w) { code_->push_back(w); return code_->size() - 1; }
  std::size_t emit(Op op, std::int32_t a) { emit(op); return emit(a); }
  void emit(Op op, std::int32_t a, std::int32_t b) { emit(op); emit(a); emit(b); }
  std::size_t here() const { return code_->size(); }
  void patch(std::size_t at, std::size_t target) { (*code_)[at] = static_cast<std::int32_t>(target); }
  std::int32_t str_index(const std::string& s) {
    auto it = str_ids_.find(s);
    if (it != str_ids_.end()) return it->second;
    prog_.strings.push_back(s);
    auto id = static_cast<std::int32_t>(prog_.strings.size() - 1);
    str_ids_[s] = id;
    return id;
  }
  void push_float(float f) {
    std::int32_t bits;
    std::memcpy(&bits, &f, 4);
    emit(OP_PUSH_FLOAT, bits);
  }

  // ---- zakresy zmiennych lokalnych
  std::vector<Scope> scopes_;
  std::size_t next_slot_ = 0, max_slot_ = 0;
  std::size_t alloc_slot() { std::size_t s = next_slot_++; max_slot_ = std::max(max_slot_, next_slot_); return s; }
  struct VarRef { bool local; std::size_t slot; Type type; };
  std::optional<VarRef> lookup(const std::string& name) {
    for (auto it = scopes_.rbegin(); it != scopes_.rend(); ++it)
      for (auto& [n, sv] : it->vars)
        if (n == name) return VarRef{true, sv.first, sv.second};
    if (auto idx = obj_->find_var(name)) return VarRef{false, *idx, obj_->vars[*idx].type};
    return std::nullopt;
  }

  // ---- konwersje
  bool convert(Type from, Type to, int file, int line, const char* what) {
    if (from == to) return true;
    if (from == Type::Int && to == Type::Float) { emit(OP_I2F); return true; }
    if (from == Type::Float && to == Type::Int) { emit(OP_F2I); return true; }
    if (from == Type::Int && to == Type::Trig) return true;   // NULL / 0
    if (from == Type::Trig && to == Type::Int) { emit(OP_TO_BOOL); return true; }
    if (from == Type::Str && (to == Type::Int || to == Type::Float)) {
      // oryginał konwertuje niejawnie (atoi/atof); zwykle to błąd w skrypcie → ostrzeżenie
      emit(to == Type::Int ? OP_S2I : OP_S2F);
      warn(file, line, std::string("niejawna konwersja string → ") + type_name(to) + " (" + what + ")");
      return true;
    }
    if (to == Type::Str) {
      if (from == Type::Int) { emit(OP_I2S); return true; }
      if (from == Type::Float) { emit(OP_F2S); return true; }
      if (from == Type::Vec) { emit(OP_V2S); return true; }
    }
    error(file, line, std::string("niezgodny typ (") + what + "): " + type_name(from) + " → " + type_name(to));
    return false;
  }
  void to_bool(Type t) {
    if (t != Type::Int) emit(OP_TO_BOOL);
  }

  // ---- wyrażenia; zwraca typ wartości na stosie (Void = nic)
  Type gen_expr(const Expr& e) {
    switch (e.k) {
      case EK::Int: emit(OP_PUSH_INT, e.ival); return Type::Int;
      case EK::Float: push_float(e.fval); return Type::Float;
      case EK::Str: emit(OP_PUSH_STR, str_index(e.text)); return Type::Str;
      case EK::Vec: {
        if (e.args.size() != 3) { error(e.file, e.line, "coord3d wymaga 3 argumentów"); return Type::Vec; }
        for (auto& a : e.args) convert(gen_expr(*a), Type::Float, e.file, e.line, "coord3d");
        emit(OP_MAKE_VEC);
        return Type::Vec;
      }
      case EK::Name: {
        if (auto v = lookup(e.text)) {
          emit(v->local ? OP_LOAD_LOCAL : OP_LOAD_VAR, static_cast<std::int32_t>(v->slot));
          return v->type;
        }
        if (auto c = constant(e.text)) {
          if (c->type == Type::Float) push_float(c->f); else emit(OP_PUSH_INT, c->i);
          return c->type;
        }
        error(e.file, e.line, e.text + " nie jest zadeklarowane");
        emit(OP_PUSH_INT, 0);
        return Type::Int;
      }
      case EK::Member: {
        int comp = member_index(e.text);
        const Expr& base = *e.args[0];
        if (comp < 0) { error(e.file, e.line, "nieznana składowa ." + e.text); return Type::Float; }
        if (base.k == EK::Name) {
          if (auto v = lookup(base.text); v && v->type == Type::Vec) {
            emit(v->local ? OP_LOAD_LOCAL_C : OP_LOAD_VAR_C, static_cast<std::int32_t>(v->slot), comp);
            return Type::Float;
          }
        }
        error(e.file, e.line, "składowa ." + e.text + " tylko dla zmiennej coord3d");
        emit(OP_PUSH_INT, 0);
        return Type::Float;
      }
      case EK::Unary: {
        Type t = gen_expr(*e.args[0]);
        if (e.text == "!") { to_bool(t); emit(OP_NOT); return Type::Int; }
        if (e.text == "-") {
          if (t == Type::Int) { emit(OP_NEG_I); return Type::Int; }
          if (t == Type::Float) { emit(OP_NEG_F); return Type::Float; }
          if (t == Type::Vec) { emit(OP_NEG_V); return Type::Vec; }
          error(e.file, e.line, "minus tylko dla coord3d, int i float");
          return t;
        }
        return t;
      }
      case EK::Binary: return gen_binary(e);
      case EK::Call: return gen_call(e, true);
    }
    return Type::Void;
  }

  static int member_index(const std::string& m) {
    if (m == "x" || m == "X") return 0;
    if (m == "y" || m == "Y") return 1;
    if (m == "z" || m == "Z") return 2;
    return -1;
  }

  // typ wyrażenia bez emisji (dla promocji typów)
  Type type_of(const Expr& e) {
    auto saved = code_;
    std::vector<std::int32_t> scratch;
    code_ = &scratch;
    std::size_t nd = diag_.size();
    Type t = gen_expr(e);
    diag_.resize(nd);
    code_ = saved;
    return t;
  }

  Type gen_binary(const Expr& e) {
    const std::string& op = e.text;
    const Expr& l = *e.args[0];
    const Expr& r = *e.args[1];
    if (op == "&&" || op == "||") {
      to_bool(gen_expr(l));
      to_bool(gen_expr(r));
      emit(op == "&&" ? OP_AND : OP_OR);
      return Type::Int;
    }
    Type lt = type_of(l), rt = type_of(r);
    auto num = [](Type t) { return t == Type::Int || t == Type::Float; };
    if (op == "<<") {   // string join; a number or coord3d becomes text (I2S / F2S / V2S)
      convert(gen_expr(l), Type::Str, e.file, e.line, "<<");
      convert(gen_expr(r), Type::Str, e.file, e.line, "<<");
      emit(OP_ADD_S);
      return Type::Str;
    }
    if (op == "&" || op == "|") {
      convert(gen_expr(l), Type::Int, e.file, e.line, op.c_str());
      convert(gen_expr(r), Type::Int, e.file, e.line, op.c_str());
      emit(op == "&" ? OP_BAND : OP_BOR);
      return Type::Int;
    }
    bool cmp = op == "==" || op == "!=" || op == "<" || op == ">" || op == "<=" || op == ">=";
    if (cmp) {
      if (lt == Type::Str || rt == Type::Str) {
        if (op != "==" && op != "!=") { error(e.file, e.line, "ten operator porównania nie działa z napisami"); }
        convert(gen_expr(l), Type::Str, e.file, e.line, "porównanie");
        convert(gen_expr(r), Type::Str, e.file, e.line, "porównanie");
        emit(op == "!=" ? OP_NE_S : OP_EQ_S);
        return Type::Int;
      }
      if (lt == Type::Vec || rt == Type::Vec) {
        if (op != "==" && op != "!=") error(e.file, e.line, "niedozwolone porównanie coord3d");
        convert(gen_expr(l), Type::Vec, e.file, e.line, "porównanie");
        convert(gen_expr(r), Type::Vec, e.file, e.line, "porównanie");
        emit(op == "!=" ? OP_NE_V : OP_EQ_V);
        return Type::Int;
      }
      if (lt == Type::Trig || rt == Type::Trig) {
        // porównanie uchwytów (np. m_tX == NULL)
        gen_expr(l);
        gen_expr(r);
        emit(op == "!=" ? OP_NE_I : OP_EQ_I);
        return Type::Int;
      }
      Type t = (lt == Type::Float || rt == Type::Float) ? Type::Float : Type::Int;
      convert(gen_expr(l), t, e.file, e.line, "porównanie");
      convert(gen_expr(r), t, e.file, e.line, "porównanie");
      static const std::map<std::string, std::pair<Op, Op>> ops = {
          {"==", {OP_EQ_I, OP_EQ_F}}, {"!=", {OP_NE_I, OP_NE_F}}, {"<", {OP_LT_I, OP_LT_F}},
          {"<=", {OP_LE_I, OP_LE_F}}, {">", {OP_GT_I, OP_GT_F}},  {">=", {OP_GE_I, OP_GE_F}}};
      auto& p = ops.at(op);
      emit(t == Type::Float ? p.second : p.first);
      return Type::Int;
    }
    // arytmetyka
    if (op == "+" && lt == Type::Str && rt == Type::Str) {
      gen_expr(l);
      gen_expr(r);
      emit(OP_ADD_S);
      return Type::Str;
    }
    // Napis + liczba: w oryginale napis staje się liczbą (atoi/atof, op 60/62 VM AfEngine), nie odwrotnie.
    // Pomiar (Etap 25): Log("OAFW " + i + " v=" + GetSpeed(u) + …) wypisał samą sumę liczb w formacie %.2f.
    if (op == "+" && (lt == Type::Str || rt == Type::Str) && (num(lt) || num(rt))) {
      const Type t = (lt == Type::Float || rt == Type::Float) ? Type::Float : Type::Int;
      convert(gen_expr(l), t, e.file, e.line, "+");
      convert(gen_expr(r), t, e.file, e.line, "+");
      emit(t == Type::Float ? OP_ADD_F : OP_ADD_I);
      return t;
    }
    if (lt == Type::Vec || rt == Type::Vec) {
      if ((op == "+" || op == "-") && lt == Type::Vec && rt == Type::Vec) {
        gen_expr(l); gen_expr(r); emit(op == "+" ? OP_ADD_V : OP_SUB_V); return Type::Vec;
      }
      if (op == "*" && lt == Type::Vec && num(rt)) {
        gen_expr(l); convert(gen_expr(r), Type::Float, e.file, e.line, "*"); emit(OP_MUL_VF); return Type::Vec;
      }
      if (op == "*" && num(lt) && rt == Type::Vec) {
        convert(gen_expr(l), Type::Float, e.file, e.line, "*"); gen_expr(r); emit(OP_MUL_FV); return Type::Vec;
      }
      if (op == "/" && lt == Type::Vec && num(rt)) {
        gen_expr(l); convert(gen_expr(r), Type::Float, e.file, e.line, "/"); emit(OP_DIV_VF); return Type::Vec;
      }
      error(e.file, e.line, "niedozwolona operacja " + op + " na coord3d");
      return Type::Vec;
    }
    if (!num(lt) || !num(rt)) {
      error(e.file, e.line, std::string("niedozwolona operacja ") + op + " dla " + type_name(lt) + " i " + type_name(rt));
      gen_expr(l); gen_expr(r);
      return Type::Int;
    }
    Type t = (lt == Type::Float || rt == Type::Float) ? Type::Float : Type::Int;
    if (op == "%" ) t = Type::Int;
    convert(gen_expr(l), t, e.file, e.line, op.c_str());
    convert(gen_expr(r), t, e.file, e.line, op.c_str());
    if (op == "+") emit(t == Type::Float ? OP_ADD_F : OP_ADD_I);
    else if (op == "-") emit(t == Type::Float ? OP_SUB_F : OP_SUB_I);
    else if (op == "*") emit(t == Type::Float ? OP_MUL_F : OP_MUL_I);
    else if (op == "/") emit(t == Type::Float ? OP_DIV_F : OP_DIV_I);
    else emit(OP_MOD_I);
    return t;
  }

  Type gen_call(const Expr& e, bool want_value) {
    // 1) zdarzenie obiektu (własne lub dziedziczone)
    if (const Event* ev = obj_->find_event(e.text)) {
      if (ev->autoexec()) { error(e.file, e.line, "akcji/timera " + e.text + " nie można wywołać"); return Type::Void; }
      if (e.args.size() != ev->params.size()) {
        error(e.file, e.line, std::string("za ") + (e.args.size() > ev->params.size() ? "dużo" : "mało") +
                                  " argumentów w wywołaniu " + e.text);
      }
      for (std::size_t i = 0; i < e.args.size(); ++i) {
        Type t = gen_expr(*e.args[i]);
        if (i < ev->params.size()) convert(t, ev->params[i].type, e.file, e.line, "argument");
      }
      emit(OP_CALL_EVENT, str_index(ev->name), static_cast<std::int32_t>(e.args.size()));
      if (want_value) error(e.file, e.line, "zdarzenie " + e.text + " nie zwraca wartości");
      return Type::Void;
    }
    // 2) funkcja wbudowana
    if (const Builtin* fn = find_builtin(e.text)) {
      if (e.args.size() != fn->params.size()) {
        error(e.file, e.line, std::string("za ") + (e.args.size() > fn->params.size() ? "dużo" : "mało") +
                                  " argumentów w wywołaniu funkcji " + fn->name);
      }
      for (std::size_t i = 0; i < e.args.size(); ++i) {
        Type t = gen_expr(*e.args[i]);
        if (i < fn->params.size()) convert(t, fn->params[i], e.file, e.line, "argument");
      }
      for (std::size_t i = e.args.size(); i < fn->params.size(); ++i) {
        // brakujące argumenty → wartości zerowe (błąd zgłoszony wyżej)
        emit(OP_PUSH_INT, 0);
      }
      emit(OP_CALL_BUILTIN, fn->id, static_cast<std::int32_t>(fn->params.size()));
      if (want_value && fn->ret == Type::Void)
        error(e.file, e.line, std::string(fn->name) + " nie zwraca wartości");
      return fn->ret;
    }
    error(e.file, e.line, "funkcja " + e.text + " nie jest zadeklarowana");
    return Type::Void;
  }

  // ---- instrukcje
  std::vector<LoopCtx> loops_;
  int solitare_depth_ = 0;
  std::size_t solitare_var_ = 0;

  void gen_stmt(const Stmt& s) {
    switch (s.k) {
      case SK::Empty: break;
      case SK::Block: {
        bool new_scope = s.name != "decl";
        if (new_scope) scopes_.push_back({});
        std::size_t saved = next_slot_;
        for (auto& st : s.body) gen_stmt(*st);
        if (new_scope) { scopes_.pop_back(); next_slot_ = saved; }
        break;
      }
      case SK::Decl: {
        for (auto& [n, sv] : scopes_.back().vars)
          if (n == s.name) error(s.file, s.line, "zmienna " + s.name + " zadeklarowana ponownie");
        std::size_t slot = alloc_slot();
        if (s.a) convert(gen_expr(*s.a), s.type, s.file, s.line, "inicjalizacja");
        else {
          switch (s.type) {
            case Type::Float: push_float(0); break;
            case Type::Str: emit(OP_PUSH_STR, str_index("")); break;
            case Type::Vec: push_float(0); push_float(0); push_float(0); emit(OP_MAKE_VEC); break;
            case Type::Trig: emit(OP_PUSH_TRIG0); break;
            default: emit(OP_PUSH_INT, 0); break;
          }
        }
        emit(OP_STORE_LOCAL, static_cast<std::int32_t>(slot));
        scopes_.back().vars.push_back({s.name, {slot, s.type}});
        break;
      }
      case SK::Assign: {
        auto v = lookup(s.name);
        if (!v) { error(s.file, s.line, s.name + " nie jest zadeklarowane"); break; }
        if (!s.member.empty()) {
          int comp = member_index(s.member);
          if (v->type != Type::Vec || comp < 0) { error(s.file, s.line, "zła składowa ." + s.member); break; }
          convert(gen_expr(*s.a), Type::Float, s.file, s.line, "przypisanie");
          emit(v->local ? OP_STORE_LOCAL_C : OP_STORE_VAR_C, static_cast<std::int32_t>(v->slot), comp);
          break;
        }
        convert(gen_expr(*s.a), v->type, s.file, s.line, "przypisanie");
        emit(v->local ? OP_STORE_LOCAL : OP_STORE_VAR, static_cast<std::int32_t>(v->slot));
        break;
      }
      case SK::ExprS: {
        Type t = (s.a->k == EK::Call) ? gen_call(*s.a, false) : gen_expr(*s.a);
        if (t != Type::Void) emit(OP_POP);
        break;
      }
      case SK::If: {
        to_bool(gen_expr(*s.a));
        std::size_t jz = emit(OP_JZ, 0);
        gen_stmt(*s.then_s);
        if (s.else_s) {
          std::size_t jmp = emit(OP_JMP, 0);
          patch(jz, here());
          gen_stmt(*s.else_s);
          patch(jmp, here());
        } else {
          patch(jz, here());
        }
        break;
      }
      case SK::While: {
        std::size_t top = here();
        to_bool(gen_expr(*s.a));
        std::size_t jz = emit(OP_JZ, 0);
        loops_.push_back({top, {}, false});
        gen_stmt(*s.then_s);
        emit(OP_JMP, static_cast<std::int32_t>(top));
        patch(jz, here());
        for (auto b : loops_.back().breaks) patch(b, here());
        loops_.pop_back();
        break;
      }
      case SK::Break: {
        if (loops_.empty() || loops_.back().is_action) { error(s.file, s.line, "niedozwolone użycie 'break'"); break; }
        loops_.back().breaks.push_back(emit(OP_JMP, 0));
        break;
      }
      case SK::Continue: {
        if (loops_.empty()) { error(s.file, s.line, "niedozwolone użycie 'continue'"); break; }
        if (solitare_depth_ > 0) { emit(OP_PUSH_INT, 0); emit(OP_STORE_VAR, static_cast<std::int32_t>(solitare_var_)); }
        emit(OP_JMP, static_cast<std::int32_t>(loops_.back().continue_target));
        break;
      }
      case SK::Return: {
        if (solitare_depth_ > 0) { emit(OP_PUSH_INT, 0); emit(OP_STORE_VAR, static_cast<std::int32_t>(solitare_var_)); }
        emit(OP_END);
        break;
      }
      case SK::Kill: emit(OP_KILL); break;
      case SK::Wait: {
        convert(gen_expr(*s.a), Type::Float, s.file, s.line, "wait");
        emit(OP_WAIT);
        break;
      }
      case SK::Sync: {
        if (!s.b) {
          // L: wait(0.5); warunek; JZ L
          std::size_t top = here();
          push_float(kSyncPoll);
          emit(OP_WAIT);
          to_bool(gen_expr(*s.a));
          emit(OP_JZ, static_cast<std::int32_t>(top));
        } else {
          // limit czasu [kod AfEngine 0x10064292…0x1006442c, kody 0x1e / 0x1d / 0xf CMPFLT_LE / 0x11 JT / 0x43 wait /
          // 0x2f / 0x12 JF — nazwy z deasemblera skryptów 0x10066f01]: t = limit; L: jeśli t ≤ 0 → koniec; wait(0.5);
          // t -= 0.5; jeśli !warunek → L. (Do Etapu 256: wait przed sprawdzeniem t i warunek przed odjęciem — przy
          // limicie ≤ 0 port czekał 0,5 s i sprawdzał warunek.)
          std::size_t slot = alloc_slot();
          convert(gen_expr(*s.b), Type::Float, s.file, s.line, "sync");
          emit(OP_STORE_LOCAL, static_cast<std::int32_t>(slot));
          std::size_t top = here();
          emit(OP_LOAD_LOCAL, static_cast<std::int32_t>(slot));
          push_float(0);
          emit(OP_LE_F);
          std::size_t jnz = emit(OP_JNZ, 0);
          push_float(kSyncPoll);
          emit(OP_WAIT);
          emit(OP_LOAD_LOCAL, static_cast<std::int32_t>(slot));
          push_float(kSyncPoll);
          emit(OP_SUB_F);
          emit(OP_STORE_LOCAL, static_cast<std::int32_t>(slot));
          to_bool(gen_expr(*s.a));
          emit(OP_JZ, static_cast<std::int32_t>(top));
          patch(jnz, here());
        }
        break;
      }
      case SK::Solitare: {
        if (solitare_depth_ > 0) { error(s.file, s.line, "solitare nie może być zagnieżdżone"); gen_stmt(*s.then_s); break; }
        // ukryta zmienna obiektu
        std::string hidden = "@solitare" + std::to_string(solitare_count_++);
        const_cast<Object*>(obj_)->vars.push_back({hidden, Type::Int});
        solitare_var_ = obj_->vars.size() - 1;
        emit(OP_LOAD_VAR, static_cast<std::int32_t>(solitare_var_));
        std::size_t skip = emit(OP_JNZ, 0);
        emit(OP_PUSH_INT, 1);
        emit(OP_STORE_VAR, static_cast<std::int32_t>(solitare_var_));
        ++solitare_depth_;
        gen_stmt(*s.then_s);
        --solitare_depth_;
        emit(OP_PUSH_INT, 0);
        emit(OP_STORE_VAR, static_cast<std::int32_t>(solitare_var_));
        patch(skip, here());
        break;
      }
    }
  }

  void gen_event(EventAst& ast, Event& ev) {
    code_ = &ev.code;
    scopes_.clear();
    scopes_.push_back({});
    loops_.clear();
    next_slot_ = max_slot_ = 0;
    for (auto& p : ast.params) {
      std::size_t slot = alloc_slot();
      scopes_.back().vars.push_back({p.name, {slot, p.type}});
    }
    if (ast.kind == EventKind::Event) {
      gen_stmt(*ast.body);
    } else {
      auto flag = obj_->find_var(ast.name);
      auto flag_slot = static_cast<std::int32_t>(*flag);
      emit(OP_PUSH_INT, 0);
      emit(OP_STORE_VAR, flag_slot);
      if (ast.kind == EventKind::Action) {
        // L: wait(0.25); warunek; JZ L; flaga = 1; ciało (continue → L)
        std::size_t top = here();
        push_float(kActionPoll);
        emit(OP_WAIT);
        if (ast.cond) to_bool(gen_expr(*ast.cond));
        else emit(OP_PUSH_INT, 1);
        emit(OP_JZ, static_cast<std::int32_t>(top));
        emit(OP_PUSH_INT, 1);
        emit(OP_STORE_VAR, flag_slot);
        loops_.push_back({top, {}, true});
        gen_stmt(*ast.body);
        loops_.pop_back();
      } else {
        if (ast.cond) convert(gen_expr(*ast.cond), Type::Float, ast.file, ast.line, "timer");
        else push_float(0);
        emit(OP_WAIT);
        emit(OP_PUSH_INT, 1);
        emit(OP_STORE_VAR, flag_slot);
        gen_stmt(*ast.body);
      }
    }
    emit(OP_END);
    ev.local_count = max_slot_;
    code_ = nullptr;
  }

  Program& prog_;
  SourceSet& src_;
  std::vector<Diagnostic>& diag_;
  const Object* obj_ = nullptr;
  std::map<std::string, std::int32_t> str_ids_;
  int solitare_count_ = 0;
};

// ------------------------------------------------------------------ pliki i #include

std::optional<std::string> read_disk(const std::string& path) {
  std::ifstream f(path, std::ios::binary);
  if (!f) return std::nullopt;
  std::ostringstream ss;
  ss << f.rdbuf();
  return ss.str();
}

// Nazwa z #include bez rozróżniania wielkości liter (pliki gry pochodzą z Windows).
std::optional<std::string> resolve_include(const std::string& name, const std::vector<std::string>& dirs) {
  for (auto& d : dirs) {
    fs::path direct = fs::path(d) / name;
    std::error_code ec;
    if (fs::is_regular_file(direct, ec)) return direct.string();
    if (!fs::is_directory(d, ec)) continue;
    for (auto& entry : fs::directory_iterator(d, ec)) {
      if (iequals(entry.path().filename().string(), name)) return entry.path().string();
    }
  }
  return std::nullopt;
}

class Driver {
 public:
  explicit Driver(const CompileOptions& opt) : opt_(opt) {}

  CompileResult run(const std::string& name, const std::string& text, const std::string& dir) {
    CompileResult res;
    auto prog = std::make_unique<Program>();
    CodeGen gen(*prog, src_, res.diagnostics);
    process_text(name, text, dir, gen, res, 0);
    res.files = src_.files.size();
    bool errors = std::any_of(res.diagnostics.begin(), res.diagnostics.end(), [](auto& d) { return d.error; });
    if (!errors) res.program = std::move(prog);
    return res;
  }

  std::optional<std::string> read(const std::string& path) {
    return opt_.read_file ? opt_.read_file(path) : read_disk(path);
  }

 private:
  void process_text(const std::string& name, const std::string& text, const std::string& dir, CodeGen& gen,
                    CompileResult& res, int depth) {
    if (depth > 16) { res.diagnostics.push_back({name, 0, true, "za głębokie zagnieżdżenie #include"}); return; }
    int file = static_cast<int>(src_.files.size());
    src_.files.push_back(name);
    Lexer lx(text, file, res.diagnostics, name);
    auto toks = lx.run();
    // #include na poziomie pliku: kompilujemy dołączony plik w miejscu dyrektywy
    std::vector<Token> chunk;
    auto flush = [&]() {
      if (chunk.empty()) return;
      Token e;
      e.kind = Tok::End;
      e.file = file;
      chunk.push_back(e);
      Parser p(std::move(chunk), src_, res.diagnostics);
      auto objs = p.run();
      for (auto& o : objs) gen.add_object(o);
      chunk.clear();
    };
    for (auto& t : toks) {
      if (t.kind == Tok::End) break;
      if (t.kind == Tok::Include) {
        flush();
        std::vector<std::string> dirs;
        dirs.push_back(dir);
        for (auto& d : opt_.include_dirs) dirs.push_back(d);
        std::string inc = t.text;
        if (!inc.empty() && inc[0] == '@') {
          // nazwa z GetPredef — zmienna konsoli silnika (np. "@userlevel" w Multiplayer.afs)
          auto it = opt_.predefs.find(inc.substr(1));
          if (it == opt_.predefs.end()) {
            res.diagnostics.push_back({name, t.line, true, "#include " + inc + ": brak wartości zmiennej " + inc.substr(1)});
            continue;
          }
          inc = it->second;
        }
        std::optional<std::string> path, body;
        if (opt_.read_file) {
          // własne źródło plików (np. archiwum Resource.up): kandydaci katalog/nazwa, wielkość liter po stronie źródła
          for (auto& d : dirs) {
            const std::string cand = (d.empty() || d == ".") ? inc : (fs::path(d) / inc).string();
            if ((body = read(cand))) { path = cand; break; }
          }
        } else {
          path = resolve_include(inc, dirs);
          body = path ? read(*path) : std::nullopt;
        }
        if (!body) {
          res.diagnostics.push_back({name, t.line, true, "nie można odczytać dołączonego pliku '" + inc + "'"});
          continue;
        }
        process_text(*path, *body, fs::path(*path).parent_path().string(), gen, res, depth + 1);
        continue;
      }
      chunk.push_back(t);
    }
    flush();
  }

  const CompileOptions& opt_;
  SourceSet src_;
};

}  // namespace

CompileResult compile_source(const std::string& name, const std::string& source, const CompileOptions& options) {
  Driver d(options);
  std::string dir = fs::path(name).parent_path().string();
  if (dir.empty()) dir = ".";
  return d.run(name, source, dir);
}

CompileResult compile_file(const std::string& path, const CompileOptions& options) {
  Driver d(options);
  auto text = d.read(path);
  if (!text) {
    CompileResult r;
    r.diagnostics.push_back({path, 0, true, "nie można odczytać pliku"});
    return r;
  }
  std::string dir = fs::path(path).parent_path().string();
  if (dir.empty()) dir = ".";
  return d.run(path, *text, dir);
}

}  // namespace openairfix::afs
