// Kod bajtowy OpenAirfix AFS (wewnętrzny). Słowa int32; argumenty po kodzie operacji.
#pragma once

#include <cstdint>

namespace openairfix::afs {

enum Op : std::int32_t {
  OP_NOP = 0,
  OP_PUSH_INT,     // imm
  OP_PUSH_FLOAT,   // bity float
  OP_PUSH_STR,     // indeks literału
  OP_PUSH_TRIG0,   // NULL jako trigger
  OP_MAKE_VEC,     // zdejmuje 3×float
  OP_POP,
  OP_LOAD_LOCAL,   // n
  OP_STORE_LOCAL,  // n
  OP_LOAD_VAR,     // n (zmienna procesu)
  OP_STORE_VAR,    // n
  OP_LOAD_LOCAL_C, // n, składowa 0..2
  OP_STORE_LOCAL_C,
  OP_LOAD_VAR_C,
  OP_STORE_VAR_C,
  OP_JMP,          // adres
  OP_JZ,           // adres; zdejmuje int
  OP_JNZ,
  OP_TO_BOOL,      // dowolny typ → int 0/1 (trigger: Host::trigger_fired)
  OP_I2F, OP_F2I, OP_I2S, OP_F2S, OP_V2S,
  OP_ADD_I, OP_SUB_I, OP_MUL_I, OP_DIV_I, OP_MOD_I, OP_NEG_I,
  OP_ADD_F, OP_SUB_F, OP_MUL_F, OP_DIV_F, OP_NEG_F,
  OP_ADD_V, OP_SUB_V, OP_MUL_VF, OP_MUL_FV, OP_DIV_VF, OP_NEG_V,
  OP_ADD_S,        // sklejanie
  OP_NOT, OP_AND, OP_OR, OP_BAND, OP_BOR,
  OP_EQ_I, OP_NE_I, OP_LT_I, OP_LE_I, OP_GT_I, OP_GE_I,
  OP_EQ_F, OP_NE_F, OP_LT_F, OP_LE_F, OP_GT_F, OP_GE_F,
  OP_EQ_S, OP_NE_S,
  OP_EQ_V, OP_NE_V,
  OP_CALL_BUILTIN, // id, liczba argumentów
  OP_CALL_EVENT,   // indeks nazwy (literał), liczba argumentów
  OP_WAIT,         // zdejmuje float
  OP_END,          // koniec wątku
  OP_KILL,         // koniec procesu
  OP_S2I, OP_S2F,  // napis → liczba (atoi/atof, jak w oryginale)
  OP_COUNT
};

struct OpInfo {
  const char* name;
  int args;
};

inline const OpInfo& op_info(std::int32_t op) {
  static const OpInfo table[OP_COUNT] = {
      {"nop", 0},       {"push_int", 1},  {"push_float", 1}, {"push_str", 1},   {"push_trig0", 0},
      {"make_vec", 0},  {"pop", 0},       {"load_local", 1}, {"store_local", 1}, {"load_var", 1},
      {"store_var", 1}, {"load_local_c", 2}, {"store_local_c", 2}, {"load_var_c", 2}, {"store_var_c", 2},
      {"jmp", 1},       {"jz", 1},        {"jnz", 1},        {"to_bool", 0},     {"i2f", 0},
      {"f2i", 0},       {"i2s", 0},       {"f2s", 0},        {"v2s", 0},         {"add_i", 0},
      {"sub_i", 0},     {"mul_i", 0},     {"div_i", 0},      {"mod_i", 0},       {"neg_i", 0},
      {"add_f", 0},     {"sub_f", 0},     {"mul_f", 0},      {"div_f", 0},       {"neg_f", 0},
      {"add_v", 0},     {"sub_v", 0},     {"mul_vf", 0},     {"mul_fv", 0},      {"div_vf", 0},
      {"neg_v", 0},     {"add_s", 0},     {"not", 0},        {"and", 0},         {"or", 0},
      {"band", 0},      {"bor", 0},       {"eq_i", 0},       {"ne_i", 0},        {"lt_i", 0},
      {"le_i", 0},      {"gt_i", 0},      {"ge_i", 0},       {"eq_f", 0},        {"ne_f", 0},
      {"lt_f", 0},      {"le_f", 0},      {"gt_f", 0},       {"ge_f", 0},        {"eq_s", 0},
      {"ne_s", 0},      {"eq_v", 0},      {"ne_v", 0},       {"call_builtin", 2}, {"call_event", 2},
      {"wait", 0},      {"end", 0},       {"kill", 0},       {"s2i", 0},         {"s2f", 0},
  };
  static const OpInfo bad{"?", 0};
  return (op >= 0 && op < OP_COUNT && table[op].name) ? table[op] : bad;
}

// Okresy odpytywania z oryginału (docs/AFS.md, „Model wykonania”).
inline constexpr float kActionPoll = 0.25f;
inline constexpr float kSyncPoll = 0.5f;

}  // namespace openairfix::afs
