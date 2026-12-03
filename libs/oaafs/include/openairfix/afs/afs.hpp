// OpenAirfix — język skryptów misji AFS: kompilator i maszyna wirtualna.
//
// Własna implementacja zgodna z zachowaniem oryginału opisanym w docs/AFS.md
// (model wykonania: obiekt → proces → wątki, wait/sync/action, funkcje wbudowane).
// Kod bajtowy jest własny (nie odtwarza kodów operacji oryginału 1:1).
#pragma once

#include <cstdint>
#include <functional>
#include <list>
#include <memory>
#include <optional>
#include <span>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace openairfix::afs {

// bool jest przechowywany jako Int (jak w oryginale).
enum class Type : std::uint8_t { Void, Int, Float, Str, Vec, Trig };
const char* type_name(Type t);

struct Vec3 {
  float x = 0, y = 0, z = 0;
};

struct Value {
  Type type = Type::Int;
  std::int32_t i = 0;  // Int, Trig (uchwyt wyzwalacza; 0 = NULL)
  float f = 0;         // Float
  Vec3 v{};            // Vec
  std::shared_ptr<const std::string> s;  // Str (surowe bajty, CP1252)

  static Value Int(std::int32_t x) { Value r; r.type = Type::Int; r.i = x; return r; }
  static Value Float(float x) { Value r; r.type = Type::Float; r.f = x; return r; }
  static Value Trig(std::int32_t h) { Value r; r.type = Type::Trig; r.i = h; return r; }
  static Value Vector(Vec3 x) { Value r; r.type = Type::Vec; r.v = x; return r; }
  static Value Str(std::string x) {
    Value r; r.type = Type::Str; r.s = std::make_shared<const std::string>(std::move(x)); return r;
  }
  static Value zero(Type t);
  const std::string& str() const;  // pusty napis, gdy brak
  std::string to_string() const;   // do dziennika
};

// Funkcja wbudowana (tabela z AfEngine.dll, 74 pozycje).
struct Builtin {
  int id;
  const char* name;
  Type ret;
  std::vector<Type> params;
  std::vector<const char*> param_names;
  bool server;
};
const std::vector<Builtin>& builtins();
const Builtin* find_builtin(std::string_view name);  // bez rozróżniania wielkości liter
const Builtin* builtin_by_id(int id);

// Stałe predefiniowane (PI, TEAM_*, SQUAD_*, true/false/NULL).
std::optional<Value> constant(std::string_view name);

struct Diagnostic {
  std::string file;
  int line = 0;
  bool error = true;
  std::string message;
  std::string to_string() const;
};

// ---------------------------------------------------------------- program

enum class EventKind : std::uint8_t { Event, Action, Timer };

struct Variable {
  std::string name;
  Type type;
};

struct Event {
  std::string name;
  EventKind kind = EventKind::Event;
  std::vector<Variable> params;     // pierwsze sloty zmiennych lokalnych
  std::size_t local_count = 0;      // parametry + zmienne lokalne + tymczasowe
  std::vector<std::int32_t> code;   // kod bajtowy (patrz bytecode.hpp)
  int line = 0;
  std::string file;
  bool autoexec() const { return kind != EventKind::Event; }
};

struct Object {
  std::string name;
  std::vector<const Object*> bases;  // inherit, w kolejności deklaracji
  std::vector<Variable> vars;        // pełny układ zmiennych procesu (bazy + własne)
  std::vector<Event> events;         // tylko własne
  std::string file;
  int line = 0;
  // Zdarzenie po nazwie: własne, potem bazy (w głąb).
  const Event* find_event(std::string_view name) const;
  // Indeks zmiennej w układzie procesu (własne przesłaniają bazy).
  std::optional<std::size_t> find_var(std::string_view name) const;
};

struct Program {
  std::vector<std::unique_ptr<Object>> objects;
  std::vector<std::string> strings;  // literały napisów
  const Object* find_object(std::string_view name) const;
  std::string disassemble(const Event& ev) const;
};

// Wczytywanie plików: domyślnie z dysku. Nazwy z #include są szukane bez rozróżniania
// wielkości liter w katalogu pliku nadrzędnego i w include_dirs.
struct CompileOptions {
  std::vector<std::string> include_dirs;
  // wartości zmiennych konsoli dla #include "@nazwa" (np. userlevel → "Furnace_Party.afs")
  std::unordered_map<std::string, std::string> predefs;
  std::function<std::optional<std::string>(const std::string& path)> read_file;  // puste = dysk
};

struct CompileResult {
  std::unique_ptr<Program> program;  // null przy błędach
  std::vector<Diagnostic> diagnostics;
  std::size_t files = 0;
  bool ok() const { return program != nullptr; }
};

CompileResult compile_file(const std::string& path, const CompileOptions& options = {});
CompileResult compile_source(const std::string& name, const std::string& source,
                             const CompileOptions& options = {});

// ---------------------------------------------------------------- wykonanie

class Vm;
struct Process;

// Silnik gry widziany przez skrypt.
class Host {
 public:
  virtual ~Host() = default;
  // Wywołanie funkcji wbudowanej (poza `Call`, obsługiwaną przez VM). Wynik o typie fn.ret
  // (dla Void ignorowany).
  virtual Value call(const Builtin& fn, std::span<const Value> args, Process& caller) = 0;
  // Czy wyzwalacz o danym uchwycie zadziałał (wyzwalacz w warunku).
  virtual bool trigger_fired(std::int32_t handle) = 0;
  virtual void log(std::string_view /*line*/) {}
};

struct Thread {
  const Event* event = nullptr;
  std::size_t pc = 0;
  float wait = 0;
  std::vector<Value> stack;
  std::vector<Value> locals;
  bool finished = false;
};

struct Process {
  int id = 0;
  std::string name;
  const Object* object = nullptr;
  std::vector<Value> vars;
  bool alive = true;
  std::list<Thread> threads;
};

struct VmStats {
  std::uint64_t instructions = 0;
  std::uint64_t builtin_calls = 0;
  std::uint64_t threads_started = 0;
};

class Vm {
 public:
  Vm(const Program& program, Host& host);
  // Nowy proces obiektu; startuje wątki akcji i timerów (AfDatabase::NewProcess).
  Process* spawn(std::string_view object_name, std::string_view process_name);
  // Wywołanie zdarzenia po nazwie (jak silnik: SetupLevelData, SetupServer, Spawned...).
  // immediate = wykonanie od razu do pierwszego wait. false, gdy zdarzenia brak.
  bool fire_event(Process& p, std::string_view event_name, std::span<const Value> args = {},
                  bool immediate = true);
  // Jeden krok harmonogramu (AfDatabase::RefreshAll).
  void refresh(float dt);

  const std::list<Process>& processes() const { return processes_; }
  const VmStats& stats() const { return stats_; }
  std::size_t thread_count() const;
  void set_trace(bool on) { trace_ = on; }

 private:
  Thread& start_thread(Process& p, const Event& ev, std::span<const Value> args);
  void run(Process& p, Thread& t);
  void fail(Process& p, Thread& t, const std::string& msg);
  bool truth(const Value& v);

  const Program& program_;
  Host& host_;
  std::list<Process> processes_;
  int next_pid_ = 1;
  int depth_ = 0;
  bool trace_ = false;
  VmStats stats_;
};

}  // namespace openairfix::afs
