// afsc — kompilator i próbny uruchamiacz skryptów misji AFS (OpenAirfix).
//
//   afsc [opcje] plik.afs [plik2.afs ...]      kompilacja (sprawdzenie) jednego lub wielu plików
//   afsc --dump plik.afs                        + zrzut kodu bajtowego
//   afsc --run 120 plik.afs                     + uruchomienie z atrapą silnika przez 120 s czasu gry
//
// Opcje:
//   -I <katalog>          katalog #include (można wiele razy)
//   -D nazwa=wartość      zmienna konsoli dla #include "@nazwa" (np. -D userlevel=Furnace_Party.afs)
//   --object <nazwa>      obiekt misji (domyślnie: ostatni obiekt z pliku głównego)
//   --run <sekundy>       uruchom: SetupLevelData, SetupServer, SetupClient, po 1 s Spawned
//   --dt <sekundy>        krok harmonogramu (domyślnie 1/30)
//   --fire-all-at <s>     od tej chwili wszystkie wyzwalacze uznaj za spełnione
//   --fire <nazwa>@<s>    wyzwalacz z pierwszym argumentem <nazwa> (albo rodzaju <nazwa>, np. TriggerStaticSphere)
//                         zadziała w chwili <s>
//   --quiet               bez dziennika wywołań
#include <openairfix/afs/afs.hpp>

#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <vector>

using namespace openairfix::afs;

namespace {

std::string cp1252_to_utf8(const std::string& s) {
  static const char* hi[32] = {"€", "?", "‚", "ƒ", "„", "…", "†", "‡", "ˆ", "‰", "Š", "‹", "Œ", "?", "Ž", "?",
                               "?", "‘", "’", "“", "”", "•", "–", "—", "˜", "™", "š", "›", "œ", "?", "ž", "Ÿ"};
  std::string out;
  for (unsigned char c : s) {
    if (c < 0x80) out += static_cast<char>(c);
    else if (c < 0xa0) out += hi[c - 0x80];
    else { out += static_cast<char>(0xc0 | (c >> 6)); out += static_cast<char>(0x80 | (c & 0x3f)); }
  }
  return out;
}

struct StubHost : Host {
  double now = 0;
  bool quiet = false;
  double fire_all_at = -1;
  std::map<std::string, double> fire_by_name;  // argument wyzwalacza → czas
  std::map<std::string, int> actors;           // nazwa → uid
  int next_uid = 100;
  struct Trig { std::string kind, arg; double created; };
  std::map<int, Trig> triggers;
  int next_trigger = 1;
  std::map<std::string, int> calls;
  bool mission_done = false;
  std::string mission_result;

  int uid_for(const std::string& name) {
    auto it = actors.find(name);
    if (it != actors.end()) return it->second;
    int uid = next_uid++;
    actors[name] = uid;
    return uid;
  }

  Value call(const Builtin& fn, std::span<const Value> args, Process& caller) override {
    ++calls[fn.name];
    if (!quiet) {
      std::string line;
      char ts[32];
      std::snprintf(ts, sizeof ts, "[%7.2f] ", now);
      line = ts + caller.name + ": " + fn.name + "(";
      for (std::size_t i = 0; i < args.size(); ++i) line += (i ? ", " : "") + cp1252_to_utf8(args[i].to_string());
      line += ")";
      std::puts(line.c_str());
    }
    std::string name = fn.name;
    if (name == "CreateActor") return Value::Int(uid_for(args[1].str().empty() ? "@" + std::to_string(next_uid) : args[1].str()));
    if (name == "GetActorByName") return Value::Int(uid_for(args[0].str().empty() ? "@player" : args[0].str()));
    if (name.rfind("Trigger", 0) == 0) {
      int h = next_trigger++;
      std::string a = args.empty() ? "" : args[0].type == Type::Str ? args[0].str() : args[0].to_string();
      triggers[h] = {name, a, now};
      return Value::Trig(h);
    }
    if (name == "GetHealth") return Value::Float(100);
    if (name == "IsOnGround") return Value::Int(1);
    if (name == "GetSpeed") return Value::Float(0);
    if (name == "Variable") return Value::Str("");
    if (name == "CreateFX" || name == "CreatePickup" || name == "SpawnPickup" || name == "HidePickup")
      return Value::Int(next_uid++);
    if (name == "MissionSuccess" || name == "MissionFail") {
      if (!mission_done) { mission_done = true; mission_result = name; }
    }
    if (name == "ResetTrigger" && !args.empty()) {
      auto it = triggers.find(args[0].i);
      if (it != triggers.end()) it->second.created = now;
    }
    return Value::zero(fn.ret);
  }

  bool trigger_fired(std::int32_t h) override {
    auto it = triggers.find(h);
    if (it == triggers.end()) return false;
    if (fire_all_at >= 0 && now >= fire_all_at) return true;
    auto f = fire_by_name.find(it->second.arg);
    if (f == fire_by_name.end()) f = fire_by_name.find(it->second.kind);  // po rodzaju, np. TriggerStaticSphere
    return f != fire_by_name.end() && now >= f->second;
  }

  void log(std::string_view line) override { std::fprintf(stderr, "%.*s\n", static_cast<int>(line.size()), line.data()); }
};

void usage() {
  std::fputs("afsc 0.1.0 — kompilator i uruchamiacz skryptów AFS (OpenAirfix)\n"
             "użycie: afsc [-I kat] [-D n=w] [--dump] [--run s] [--object n] [--dt s] [--fire-all-at s]\n"
             "             [--fire nazwa@s] [--quiet] plik.afs [...]\n",
             stderr);
}

}  // namespace

int main(int argc, char** argv) {
  CompileOptions opt;
  std::vector<std::string> files;
  bool dump = false, quiet = false;
  double run_for = -1, dt = 1.0 / 30, fire_all = -1;
  std::string object;
  std::map<std::string, double> fire;
  for (int i = 1; i < argc; ++i) {
    std::string a = argv[i];
    auto need = [&]() -> std::string {
      if (i + 1 >= argc) { usage(); std::exit(2); }
      return argv[++i];
    };
    if (a == "-I") opt.include_dirs.push_back(need());
    else if (a == "-D") {
      std::string v = need();
      auto eq = v.find('=');
      if (eq == std::string::npos) { usage(); return 2; }
      opt.predefs[v.substr(0, eq)] = v.substr(eq + 1);
    }
    else if (a == "--dump") dump = true;
    else if (a == "--run") run_for = std::stod(need());
    else if (a == "--dt") dt = std::stod(need());
    else if (a == "--object") object = need();
    else if (a == "--fire-all-at") fire_all = std::stod(need());
    else if (a == "--fire") {
      std::string v = need();
      auto at = v.rfind('@');
      if (at == std::string::npos) { usage(); return 2; }
      fire[v.substr(0, at)] = std::stod(v.substr(at + 1));
    } else if (a == "--quiet") quiet = true;
    else if (a == "-h" || a == "--help") { usage(); return 0; }
    else files.push_back(a);
  }
  if (files.empty()) { usage(); return 2; }

  int failed = 0;
  std::size_t total_events = 0, total_objects = 0, total_words = 0;
  for (auto& f : files) {
    CompileResult r = compile_file(f, opt);
    int errors = 0, warnings = 0;
    for (auto& d : r.diagnostics) {
      (d.error ? errors : warnings)++;
      if (d.error || !quiet) std::fprintf(stderr, "%s\n", d.to_string().c_str());
    }
    if (!r.ok()) {
      std::printf("BŁĄD  %s: %d błędów\n", f.c_str(), errors);
      ++failed;
      continue;
    }
    std::size_t evs = 0, words = 0;
    for (auto& o : r.program->objects) {
      evs += o->events.size();
      for (auto& e : o->events) words += e.code.size();
    }
    total_events += evs;
    total_objects += r.program->objects.size();
    total_words += words;
    std::printf("OK    %s: %zu plików, %zu obiektów, %zu zdarzeń, %zu słów kodu, %d ostrzeżeń\n", f.c_str(), r.files,
                r.program->objects.size(), evs, words, warnings);
    if (dump) {
      for (auto& o : r.program->objects) {
        std::printf("== OBJECT %s (%zu zmiennych)\n", o->name.c_str(), o->vars.size());
        for (auto& e : o->events) {
          std::printf("== %s %s (lokalne: %zu)\n", e.kind == EventKind::Event ? "EVENT" : e.kind == EventKind::Action ? "ACTION" : "TIMER",
                      e.name.c_str(), e.local_count);
          std::fputs(cp1252_to_utf8(r.program->disassemble(e)).c_str(), stdout);
        }
      }
    }
    if (run_for > 0) {
      std::string obj = object;
      if (obj.empty()) {
        for (auto& o : r.program->objects)
          if (o->file == f) obj = o->name;
        if (obj.empty()) obj = r.program->objects.back()->name;
      }
      StubHost host;
      host.quiet = quiet;
      host.fire_all_at = fire_all;
      host.fire_by_name = fire;
      Vm vm(*r.program, host);
      Process* p = vm.spawn(obj, "mission");
      if (!p) { std::printf("brak obiektu %s\n", obj.c_str()); ++failed; continue; }
      vm.fire_event(*p, "SetupLevelData");
      vm.fire_event(*p, "SetupServer");
      vm.fire_event(*p, "SetupClient");
      bool spawned = false;
      for (host.now = 0; host.now < run_for; host.now += dt) {
        if (!spawned && host.now >= 1.0) { vm.fire_event(*p, "Spawned"); spawned = true; }
        vm.refresh(static_cast<float>(dt));
      }
      std::printf("RUN   %s: obiekt %s, %.0f s, wątki %zu, instrukcje %llu, wywołania %llu, wyzwalacze %zu, wynik: %s\n",
                  f.c_str(), obj.c_str(), run_for, vm.thread_count(),
                  static_cast<unsigned long long>(vm.stats().instructions),
                  static_cast<unsigned long long>(vm.stats().builtin_calls), host.triggers.size(),
                  host.mission_done ? host.mission_result.c_str() : "—");
    }
  }
  if (files.size() > 1)
    std::printf("RAZEM %zu plików: %d z błędami; %zu obiektów, %zu zdarzeń, %zu słów kodu\n", files.size(), failed,
                total_objects, total_events, total_words);
  return failed ? 1 : 0;
}
