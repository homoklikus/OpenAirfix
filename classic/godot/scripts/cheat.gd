# AfCheat (AfEngine.dll, Etap 265–266) [kod]: kody wpisywane z klawiatury.
# - AfCheat::Input (0x100383e0) dostaje znaki WM_CHAR (Dogfighter.exe 0x410c4a, bez „§” 0xa7): tylko litery a–z / A–Z,
#   inne znaki pomijane bez zerowania; bufor 32 ostatnich liter (podwójna tablica +0x4 / +0x24, wskaźnik +0x48);
# - dla każdego kodu (lista AddCheat 0x10038480, kolejność dopisywania) strstr z rozróżnieniem wielkości liter
#   (0x1003842e); trafienie → pierwsza litera dopasowania := 0xff (bez ponownego wyzwolenia), Execute
#   (0x10038670) → AfCheatCallback::CheatCode(id).
class_name OaCheat
extends RefCounted

var codes: Array = []       # [nazwa, id]
var buf: Array = []         # ostatnie litery (do 32); "" = unieważniona

func add(name: String, id: int) -> void:
	codes.append([name, id])

# zwraca listę id kodów wyzwolonych tym znakiem
func input(c: String) -> Array:
	var out: Array = []
	if c.length() != 1:
		return out
	var u := c.unicode_at(0)
	if not ((u >= 0x61 and u <= 0x7a) or (u >= 0x41 and u <= 0x5a)):
		return out
	buf.append(c)
	if buf.size() > 32:
		buf.pop_front()
	for cd in codes:
		var hay := ""
		for x in buf:
			hay += x if x != "" else "ÿ"
		var at := hay.find(String(cd[0]))
		if at >= 0:
			buf[at] = ""
			out.append(int(cd[1]))
	return out

func clear() -> void:
	buf.clear()
