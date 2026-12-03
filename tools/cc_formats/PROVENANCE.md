# Pochodzenie parserów (`tools/cc_formats/`)

## Źródło

- Repozytorium: https://github.com/RonnyReverse/cc-tools
- Commit: `e34efcd858ec4475fa03d3f8668fa4e26f9e780e` (2025-05-17)
- Autor specyfikacji `.ksy`: RonnyReverse (commity 2021-07-13 … 2021-08-04)
- Licencja: **CC0 1.0 Universal** — plik `LICENSE` obecny od pierwszego commitu (`bebb0e2`, 2021-07-13).
  Kopia: `LICENSE-cc-tools`.

Pobrano wyłącznie trzy specyfikacje Kaitai Struct. Skryptów Python, `requirements.txt` ani
wygenerowanych plików `.py` **nie** kopiowano.

| Plik | SHA-256 oryginału | Zmiany OpenAirfix |
|---|---|---|
| `ksy/up_package.ksy` | `61b137d7…b482f` | brak |
| `ksy/gt_image.ksy` | `f3101898…384aa` | brak |
| `ksy/cc_loaded_scene.ksy` | `a5dbff25…e4a96a5` | tak — patrz niżej (`cc_loaded_scene.ksy.patch`) |

## Zmiany w `cc_loaded_scene.ksy`

Wyłącznie po to, żeby backend C++ kompilatora Kaitai mógł wygenerować poprawny kod.
Struktura danych pozostaje bez zmian:

1. `chunk_type::cc_name__string: str` → nowy typ `cc_string` (`u4 len` + `strz` o rozmiarze `len`).
   Wbudowany typ `str` w `switch` razem z typami użytkownika kończy się w backendzie C++ błędem
   `AnyType`. Układ bajtów (u32 długość z `\0` + napis) potwierdzony na danych (Etap 0/1).
2. Identyfikatory pól `int`, `float`, `char`, `bool` → `int_v`, `float_v`, `char_v`, `bool_v`
   (słowa kluczowe C++).

## Generowanie (`generated/`)

Pliki w `generated/` są wynikiem kompilatora i są **wersjonowane**, żeby budowanie projektu
nie wymagało Javy ani kompilatora Kaitai.

- Kompilator: kaitai-struct-compiler **0.11** (https://github.com/kaitai-io/kaitai_struct_compiler)
- Runtime: kaitai_struct_cpp_stl_runtime **0.11** (`c700987`), licencja MIT → `third_party/kaitai_runtime/`
- Polecenie (tylko przy zmianie `.ksy`; wymaga Javy):

```bash
kaitai-struct-compiler -t cpp_stl --cpp-standard 11 --outdir tools/cc_formats/generated tools/cc_formats/ksy/*.ksy
```

Kod kompiluje się z `-DKS_STR_ENCODING_NONE` (wszystkie napisy są ASCII; bez iconv).

## Weryfikacja

- Etap 0: wersje Python tych specyfikacji przetworzyły bez błędu 285/285 `.ccf` i 2148/2148 `.gti`.
- Etap 1: wersje C++ — wyniki w `docs/FILE_FORMATS.md` i raporcie `ccf2gltf`.
