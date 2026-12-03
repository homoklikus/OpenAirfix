// Tabele (funkcje wbudowane, stałe), program i maszyna wirtualna AFS.
#include <openairfix/afs/afs.hpp>

#include "bytecode.hpp"

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <sstream>

namespace openairfix::afs {

namespace {
bool iequals(std::string_view a, std::string_view b) {
  if (a.size() != b.size()) return false;
  for (std::size_t i = 0; i < a.size(); ++i)
    if (std::tolower(static_cast<unsigned char>(a[i])) != std::tolower(static_cast<unsigned char>(b[i])))
      return false;
  return true;
}
}  // namespace

const char* type_name(Type t) {
  switch (t) {
    case Type::Void: return "void";
    case Type::Int: return "int";
    case Type::Float: return "float";
    case Type::Str: return "string";
    case Type::Vec: return "coord3d";
    case Type::Trig: return "trigger";
  }
  return "?";
}

Value Value::zero(Type t) {
  switch (t) {
    case Type::Float: return Float(0);
    case Type::Str: return Str("");
    case Type::Vec: return Vector({});
    case Type::Trig: return Trig(0);
    default: return Int(0);
  }
}

const std::string& Value::str() const {
  static const std::string empty;
  return s ? *s : empty;
}

std::string Value::to_string() const {
  char buf[96];
  switch (type) {
    case Type::Int: return std::to_string(i);
    case Type::Float: std::snprintf(buf, sizeof buf, "%g", static_cast<double>(f)); return buf;
    case Type::Str: return "\"" + str() + "\"";
    case Type::Vec:
      std::snprintf(buf, sizeof buf, "coord3d(%g, %g, %g)", static_cast<double>(v.x), static_cast<double>(v.y),
                    static_cast<double>(v.z));
      return buf;
    case Type::Trig: return "trigger#" + std::to_string(i);
    case Type::Void: return "void";
  }
  return "?";
}

std::string Diagnostic::to_string() const {
  return file + "(" + std::to_string(line) + ") : " + (error ? "błąd: " : "ostrzeżenie: ") + message;
}

const std::vector<Builtin>& builtins() {
  static const std::vector<Builtin> table = {
#include "builtins_table.inc"
  };
  return table;
}

const Builtin* find_builtin(std::string_view name) {
  for (auto& b : builtins())
    if (iequals(b.name, name)) return &b;
  return nullptr;
}

const Builtin* builtin_by_id(int id) {
  for (auto& b : builtins())
    if (b.id == id) return &b;
  return nullptr;
}

std::optional<Value> constant(std::string_view n) {
  if (n == "true" || n == "TRUE") return Value::Int(1);
  if (n == "false" || n == "FALSE") return Value::Int(0);
  if (n == "NULL") return Value::Int(0);
  if (n == "PI") return Value::Float(3.1415927f);
  if (n == "TEAM_NEUTRAL") return Value::Int(0);
  if (n == "TEAM_USAF" || n == "TEAM_ALLIES") return Value::Int(1);
  if (n == "TEAM_RAF") return Value::Int(2);
  if (n == "TEAM_LW" || n == "TEAM_AXIS") return Value::Int(3);
  if (n == "SQUAD_ALLYBASE") return Value::Int(1990);
  if (n == "SQUAD_AXISBASE") return Value::Int(1991);
  return std::nullopt;
}

// ------------------------------------------------------------------ program

const Event* Object::find_event(std::string_view n) const {
  for (auto& e : events)
    if (e.name == n) return &e;
  for (auto* b : bases)
    if (auto* e = b->find_event(n)) return e;
  return nullptr;
}

std::optional<std::size_t> Object::find_var(std::string_view n) const {
  for (std::size_t i = vars.size(); i-- > 0;)
    if (vars[i].name == n) return i;
  return std::nullopt;
}

const Object* Program::find_object(std::string_view n) const {
  for (auto& o : objects)
    if (iequals(o->name, n)) return o.get();
  return nullptr;
}

std::string Program::disassemble(const Event& ev) const {
  std::ostringstream out;
  const auto& c = ev.code;
  for (std::size_t pc = 0; pc < c.size();) {
    std::int32_t op = c[pc];
    const OpInfo& info = op_info(op);
    out << "  " << pc << ": " << info.name;
    if (op == OP_PUSH_FLOAT) {
      float f;
      std::memcpy(&f, &c[pc + 1], 4);
      out << " " << f;
    } else if (op == OP_PUSH_STR || op == OP_CALL_EVENT) {
      out << " \"" << strings[static_cast<std::size_t>(c[pc + 1])] << "\"";
      if (op == OP_CALL_EVENT) out << " " << c[pc + 2];
    } else if (op == OP_CALL_BUILTIN) {
      const Builtin* b = builtin_by_id(c[pc + 1]);
      out << " " << (b ? b->name : "?") << " " << c[pc + 2];
    } else {
      for (int a = 0; a < info.args; ++a) out << " " << c[pc + 1 + static_cast<std::size_t>(a)];
    }
    out << "\n";
    pc += 1 + static_cast<std::size_t>(info.args);
  }
  return out.str();
}

// ------------------------------------------------------------------ maszyna wirtualna

Vm::Vm(const Program& program, Host& host) : program_(program), host_(host) {}

std::size_t Vm::thread_count() const {
  std::size_t n = 0;
  for (auto& p : processes_) n += p.threads.size();
  return n;
}

Process* Vm::spawn(std::string_view object_name, std::string_view process_name) {
  const Object* obj = program_.find_object(object_name);
  if (!obj) return nullptr;
  Process& p = processes_.emplace_back();
  p.id = next_pid_++;
  p.name = std::string(process_name);
  p.object = obj;
  for (auto& v : obj->vars) p.vars.push_back(Value::zero(v.type));
  // wątki autoexec (akcje, timery) — własne i z obiektów bazowych
  std::vector<const Object*> order;
  std::function<void(const Object*)> walk = [&](const Object* o) {
    for (auto* b : o->bases) walk(b);
    order.push_back(o);
  };
  walk(obj);
  for (auto* o : order)
    for (auto& ev : o->events)
      if (ev.autoexec()) start_thread(p, ev, {});
  return &p;
}

Thread& Vm::start_thread(Process& p, const Event& ev, std::span<const Value> args) {
  Thread& t = p.threads.emplace_back();
  t.event = &ev;
  t.locals.resize(std::max(ev.local_count, ev.params.size()));
  for (std::size_t i = 0; i < ev.params.size(); ++i)
    t.locals[i] = i < args.size() ? args[i] : Value::zero(ev.params[i].type);
  ++stats_.threads_started;
  return t;
}

bool Vm::fire_event(Process& p, std::string_view name, std::span<const Value> args, bool immediate) {
  const Event* ev = p.object->find_event(name);
  if (!ev || ev->autoexec()) return false;
  Thread& t = start_thread(p, *ev, args);
  if (immediate) run(p, t);
  return true;
}

void Vm::refresh(float dt) {
  for (auto pit = processes_.begin(); pit != processes_.end();) {
    Process& p = *pit;
    for (auto it = p.threads.begin(); it != p.threads.end() && p.alive;) {
      auto next = std::next(it);  // jak w oryginale: następny ustalony przed wykonaniem
      Thread& t = *it;
      if (!t.finished) {
        if (t.wait > dt) {
          t.wait -= dt;
        } else {
          t.wait = 0;
          run(p, t);
        }
      }
      it = next;
    }
    p.threads.remove_if([](const Thread& t) { return t.finished; });
    if (!p.alive) pit = processes_.erase(pit);
    else ++pit;
  }
}

bool Vm::truth(const Value& v) {
  switch (v.type) {
    case Type::Int: return v.i != 0;
    case Type::Float: return v.f != 0;
    case Type::Trig: return v.i != 0 && host_.trigger_fired(v.i);
    case Type::Str: return !v.str().empty();
    case Type::Vec: return v.v.x != 0 || v.v.y != 0 || v.v.z != 0;
    default: return false;
  }
}

void Vm::fail(Process& p, Thread& t, const std::string& msg) {
  host_.log("[AFS] błąd wykonania w " + p.object->name + "::" + t.event->name + ": " + msg);
  t.finished = true;
}

namespace {
std::string fmt_float(float f) {
  char buf[32];
  std::snprintf(buf, sizeof buf, "%.2f", static_cast<double>(f));  // jak oryginał (%.2f)
  return buf;
}
}  // namespace

void Vm::run(Process& p, Thread& t) {
  if (depth_ > 64) { fail(p, t, "za głęboka rekurencja wywołań zdarzeń"); return; }
  ++depth_;
  const auto& c = t.event->code;
  auto& st = t.stack;
  auto pop = [&]() { Value v = std::move(st.back()); st.pop_back(); return v; };
  auto arg = [&](std::size_t k) { return c[t.pc + k]; };
  std::uint64_t budget = 1'000'000;  // ochrona przed pętlą bez wait
  while (!t.finished) {
    if (t.pc >= c.size()) { t.finished = true; break; }
    if (--budget == 0) { fail(p, t, "pętla bez wait (przekroczony limit instrukcji)"); break; }
    ++stats_.instructions;
    std::int32_t op = c[t.pc];
    std::size_t len = 1 + static_cast<std::size_t>(op_info(op).args);
    if (trace_) host_.log("  " + t.event->name + "@" + std::to_string(t.pc) + " " + op_info(op).name);
    switch (op) {
      case OP_NOP: break;
      case OP_PUSH_INT: st.push_back(Value::Int(arg(1))); break;
      case OP_PUSH_FLOAT: {
        float f;
        std::int32_t bits = arg(1);
        std::memcpy(&f, &bits, 4);
        st.push_back(Value::Float(f));
        break;
      }
      case OP_PUSH_STR: {
        Value v;
        v.type = Type::Str;
        // współdzielone literały
        static thread_local std::vector<std::shared_ptr<const std::string>> cache;
        auto idx = static_cast<std::size_t>(arg(1));
        if (cache.size() < program_.strings.size()) cache.resize(program_.strings.size());
        if (!cache[idx] || *cache[idx] != program_.strings[idx])
          cache[idx] = std::make_shared<const std::string>(program_.strings[idx]);
        v.s = cache[idx];
        st.push_back(std::move(v));
        break;
      }
      case OP_PUSH_TRIG0: st.push_back(Value::Trig(0)); break;
      case OP_MAKE_VEC: {
        float z = pop().f, y = pop().f, x = pop().f;
        st.push_back(Value::Vector({x, y, z}));
        break;
      }
      case OP_POP: pop(); break;
      case OP_LOAD_LOCAL: st.push_back(t.locals[static_cast<std::size_t>(arg(1))]); break;
      case OP_STORE_LOCAL: t.locals[static_cast<std::size_t>(arg(1))] = pop(); break;
      case OP_LOAD_VAR: st.push_back(p.vars[static_cast<std::size_t>(arg(1))]); break;
      case OP_STORE_VAR: p.vars[static_cast<std::size_t>(arg(1))] = pop(); break;
      case OP_LOAD_LOCAL_C:
      case OP_LOAD_VAR_C: {
        Value& src = op == OP_LOAD_LOCAL_C ? t.locals[static_cast<std::size_t>(arg(1))]
                                           : p.vars[static_cast<std::size_t>(arg(1))];
        float comp = arg(2) == 0 ? src.v.x : arg(2) == 1 ? src.v.y : src.v.z;
        st.push_back(Value::Float(comp));
        break;
      }
      case OP_STORE_LOCAL_C:
      case OP_STORE_VAR_C: {
        Value& dst = op == OP_STORE_LOCAL_C ? t.locals[static_cast<std::size_t>(arg(1))]
                                            : p.vars[static_cast<std::size_t>(arg(1))];
        float f = pop().f;
        dst.type = Type::Vec;
        (arg(2) == 0 ? dst.v.x : arg(2) == 1 ? dst.v.y : dst.v.z) = f;
        break;
      }
      case OP_JMP: t.pc = static_cast<std::size_t>(arg(1)); continue;
      case OP_JZ:
      case OP_JNZ: {
        bool v = pop().i != 0;
        if ((op == OP_JZ) != v) { t.pc = static_cast<std::size_t>(arg(1)); continue; }
        break;
      }
      case OP_TO_BOOL: { Value v = pop(); st.push_back(Value::Int(truth(v) ? 1 : 0)); break; }
      case OP_I2F: st.back() = Value::Float(static_cast<float>(st.back().i)); break;
      case OP_F2I: st.back() = Value::Int(static_cast<std::int32_t>(st.back().f)); break;
      case OP_I2S: st.back() = Value::Str(std::to_string(st.back().i)); break;
      case OP_F2S: st.back() = Value::Str(fmt_float(st.back().f)); break;
      case OP_V2S: {
        Vec3 v = st.back().v;
        st.back() = Value::Str(fmt_float(v.x) + " " + fmt_float(v.y) + " " + fmt_float(v.z));
        break;
      }
#define BIN_I(OPC, EXPR) case OPC: { std::int32_t b = pop().i, a = pop().i; st.push_back(Value::Int(EXPR)); break; }
#define BIN_F(OPC, EXPR) case OPC: { float b = pop().f, a = pop().f; st.push_back(Value::Float(EXPR)); break; }
#define CMP_F(OPC, EXPR) case OPC: { float b = pop().f, a = pop().f; st.push_back(Value::Int((EXPR) ? 1 : 0)); break; }
      BIN_I(OP_ADD_I, a + b)
      BIN_I(OP_SUB_I, a - b)
      BIN_I(OP_MUL_I, a * b)
      BIN_I(OP_DIV_I, b == 0 ? 0 : a / b)
      BIN_I(OP_MOD_I, b == 0 ? 0 : a % b)
      BIN_I(OP_AND, (a && b) ? 1 : 0)
      BIN_I(OP_OR, (a || b) ? 1 : 0)
      BIN_I(OP_BAND, a & b)
      BIN_I(OP_BOR, a | b)
      BIN_I(OP_EQ_I, a == b)
      BIN_I(OP_NE_I, a != b)
      BIN_I(OP_LT_I, a < b)
      BIN_I(OP_LE_I, a <= b)
      BIN_I(OP_GT_I, a > b)
      BIN_I(OP_GE_I, a >= b)
      BIN_F(OP_ADD_F, a + b)
      BIN_F(OP_SUB_F, a - b)
      BIN_F(OP_MUL_F, a * b)
      BIN_F(OP_DIV_F, b == 0 ? 0 : a / b)
      CMP_F(OP_EQ_F, a == b)
      CMP_F(OP_NE_F, a != b)
      CMP_F(OP_LT_F, a < b)
      CMP_F(OP_LE_F, a <= b)
      CMP_F(OP_GT_F, a > b)
      CMP_F(OP_GE_F, a >= b)
#undef BIN_I
#undef BIN_F
#undef CMP_F
      case OP_NEG_I: st.back().i = -st.back().i; break;
      case OP_NEG_F: st.back().f = -st.back().f; break;
      case OP_NEG_V: st.back().v = {-st.back().v.x, -st.back().v.y, -st.back().v.z}; break;
      case OP_NOT: st.back() = Value::Int(st.back().i ? 0 : 1); break;
      case OP_ADD_V:
      case OP_SUB_V: {
        Vec3 b = pop().v, a = pop().v;
        float s = op == OP_ADD_V ? 1.f : -1.f;
        st.push_back(Value::Vector({a.x + s * b.x, a.y + s * b.y, a.z + s * b.z}));
        break;
      }
      case OP_MUL_VF:
      case OP_DIV_VF: {
        float k = pop().f;
        Vec3 a = pop().v;
        if (op == OP_DIV_VF) k = k == 0 ? 0 : 1.f / k;
        st.push_back(Value::Vector({a.x * k, a.y * k, a.z * k}));
        break;
      }
      case OP_MUL_FV: {
        Vec3 a = pop().v;
        float k = pop().f;
        st.push_back(Value::Vector({a.x * k, a.y * k, a.z * k}));
        break;
      }
      case OP_ADD_S: { Value b = pop(), a = pop(); st.push_back(Value::Str(a.str() + b.str())); break; }
      case OP_EQ_S:
      case OP_NE_S: {
        Value b = pop(), a = pop();
        bool eq = a.str() == b.str();
        st.push_back(Value::Int((op == OP_EQ_S) == eq ? 1 : 0));
        break;
      }
      case OP_EQ_V:
      case OP_NE_V: {
        Vec3 b = pop().v, a = pop().v;
        bool eq = a.x == b.x && a.y == b.y && a.z == b.z;
        st.push_back(Value::Int((op == OP_EQ_V) == eq ? 1 : 0));
        break;
      }
      case OP_CALL_BUILTIN: {
        const Builtin* fn = builtin_by_id(arg(1));
        auto n = static_cast<std::size_t>(arg(2));
        std::vector<Value> args(st.end() - static_cast<long>(n), st.end());
        st.resize(st.size() - n);
        t.pc += len;
        ++stats_.builtin_calls;
        Value r;
        if (fn->id == 4) {  // Call(object, event): nowy proces obiektu, zdarzenie bez natychmiastowego startu
          Process* np = spawn(args[0].str(), "@CreatedBy:FID_CALL");
          if (np) fire_event(*np, args[1].str(), {}, false);
          else host_.log("[AFS] Call: brak obiektu " + args[0].str());
        } else if (fn->id == 2 || fn->id == 3 || fn->id == 16 || fn->id == 17 || fn->id == 18 ||
                   fn->id == 43 || fn->id == 44) {
          // funkcje puste w oryginale (NfMission::Call zwraca 0) — przekazujemy do hosta tylko jako informację
          r = host_.call(*fn, args, p);
        } else {
          r = host_.call(*fn, args, p);
        }
        if (fn->ret != Type::Void) {
          if (r.type != fn->ret) {
            if (fn->ret == Type::Float && r.type == Type::Int) r = Value::Float(static_cast<float>(r.i));
            else if (fn->ret == Type::Int && r.type == Type::Float) r = Value::Int(static_cast<std::int32_t>(r.f));
            else if (r.type != fn->ret) r = Value::zero(fn->ret);
          }
          st.push_back(std::move(r));
        }
        if (!p.alive) { t.finished = true; break; }
        continue;
      }
      case OP_CALL_EVENT: {
        const std::string& name = program_.strings[static_cast<std::size_t>(arg(1))];
        auto n = static_cast<std::size_t>(arg(2));
        std::vector<Value> args(st.end() - static_cast<long>(n), st.end());
        st.resize(st.size() - n);
        t.pc += len;
        const Event* ev = p.object->find_event(name);
        if (!ev) { fail(p, t, "brak zdarzenia " + name); break; }
        Thread& nt = start_thread(p, *ev, args);
        run(p, nt);  // synchronicznie do pierwszego wait
        continue;
      }
      case OP_WAIT: {
        Value v = pop();
        t.wait = v.type == Type::Int ? static_cast<float>(v.i) : v.f;
        t.pc += len;
        --depth_;
        return;  // oddanie sterowania
      }
      case OP_END: t.finished = true; break;
      case OP_KILL:
        p.alive = false;
        for (auto& other : p.threads) other.finished = true;
        break;
      case OP_S2I: st.back() = Value::Int(static_cast<std::int32_t>(std::atoi(st.back().str().c_str()))); break;
      case OP_S2F: st.back() = Value::Float(static_cast<float>(std::atof(st.back().str().c_str()))); break;
      default: fail(p, t, "nieznany kod operacji " + std::to_string(op)); break;
    }
    if (t.finished) break;
    t.pc += len;
  }
  --depth_;
}

}  // namespace openairfix::afs
