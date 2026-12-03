# RTX Remix na Linuksie — rozpoznanie (2026-12-03)

## Co działa na Linuksie
- Runtime Remixa (bridge + dxvk-remix) to warstwa D3D9 → Vulkan oparta o DXVK; działa pod Wine/Proton (są raporty gier RTX/Remix na Protonie).
- Gry 32-bitowe idą przez Remix Bridge (proces 32-bit → serwer 64-bit).

## Co nie działa
- RTX Remix Toolkit (tworzenie modów: przechwyt, wymiana zasobów, materiały PBR) — oficjalnie tylko Windows 10/11. Na Linuksie: VM z przekazaniem GPU albo dual boot.
- Oficjalnie wspierane są gry DirectX 8/9 z fixed-function pipeline (d3d8 przez wbudowany d3d8to9).

## Airfix Dogfighter (oryginał)
- Renderer: Direct3D 7 (gtDirect3D.dll, IDirect3DDevice7) — Remix go nie obsługuje bezpośrednio.
- Potrzebny łańcuch: D3D7 → D3D9 (np. dxwrapper) → Remix bridge → dxvk-remix → Vulkan, pod Wine. Niesprawdzony, ryzykowny.
- Heurystyka FVF w AfEngine.dll (push stałych): XYZRHW (już przetransformowane): 10 miejsc (0x1c4 ×3, 0x144 ×7); XYZ|DIFFUSE|TEX1 (transformowane przez D3D, bez normalnych): 7 miejsc; brak XYZ|NORMAL.
  Wniosek: część geometrii (2D/HUD/efekty, być może więcej) idzie jako pre-T&L — Remix jej nie „widzi” w 3D; geometria XYZ bez normalnych ma oświetlenie wypalone w kolorach wierzchołków. To heurystyka, nie dowód — do weryfikacji przechwytem.
- D7VK (D3D7 → Vulkan) nie pomaga — Remix potrzebuje wywołań D3D9.

## Port OpenAirfix (Godot)
- Remix nie ma zastosowania (Godot renderuje przez Vulkan/OpenGL, nie D3D9).
- Odpowiednik w porcie: własny renderer Godota (SDFGI/VoxelGI, PBR, materiały plastikowych modeli w ramach wymiany zasobów E10 pkt 22).

## Ewentualny eksperyment (nie wykonany)
- Na KOPII gry (kopia_przygotuj), nigdy na oryginale; dxwrapper + Remix runtime w osobnym prefiksie Wine; narzędzia tylko z oficjalnych źródeł (GitHub NVIDIA / autor dxwrapper), sprawdzone sumy.
- Kryterium: czy Remix rozpoznaje kamerę i geometrię świata (menu debug Alt+X).
