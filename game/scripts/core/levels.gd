extends RefCounted
## Los niveles de la tienda. Entre un reloj nuevo y el siguiente hay cada vez más camino: 3 niveles,
## después 4 y después siempre 5. En los del medio se desbloquea todo lo demás.

## Nivel en el que empieza cada etapa: del 4.º en adelante, el de cada licencia
## principal; las demás licencias caen en los niveles del medio.
const GATES: Array = [1, 2, 3, 6, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85]
## Experiencia acumulada para cada nivel (índice 0 = nivel 1). Cada uno cuesta un 5 % más que el anterior.
const XP: Array = [0, 100, 320, 560, 810, 1075, 1355, 1645, 1950, 2270, 2610, 2965,
	3335, 3725, 4135, 4565, 5020, 5495, 5995, 6520, 7070, 7650, 8255, 8890,
	9560, 10260, 10995, 11770, 12585, 13440, 14335, 15275, 16265, 17300, 18390, 19535,
	20735, 21995, 23320, 24710, 26170, 27705, 29315, 31005, 32780, 34645, 36600, 38655,
	40810, 43075, 45450, 47945, 50565, 53315, 56205, 59240, 62425, 65770, 69285, 72975,
	76850, 80915, 85185, 89670, 94375, 99320, 104510, 109960, 115680, 121690, 128000, 134625,
	141580, 148880, 156545, 164595, 173050, 181925, 191245, 201030, 211305, 222095, 233425, 245320,
	257810]
## Tablas de partidas anteriores, un valor por etapa: con 20 niveles (versión 3) y con 12 (versión 2).
const XP_V3: Array = [0, 100, 320, 720, 1350, 2300, 3650, 5500, 8000, 11300,
	15600, 21100, 28100, 36900, 48000, 62000, 79500, 101000, 127000, 158000]
const XP_V2: Array = [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000, 5000]


## Etapa del juego, de 1 a 20, con decimales entre una y otra. De ella salen las cuentas que suben
## de a poco (cuánto llega de gente, cuánto pagan los encargos).
static func stage(level: int) -> float:
	for i in range(GATES.size() - 1, -1, -1):
		if level >= int(GATES[i]):
			if i == GATES.size() - 1:
				return i + 1.0
			return i + 1.0 + float(level - int(GATES[i])) / float(int(GATES[i + 1]) - int(GATES[i]))
	return 1.0


## Experiencia de una tabla anterior a la de ahora: misma etapa y misma parte del camino, para que
## nadie pierda lo que ya tenía desbloqueado.
static func convert_xp(old: int, table: Array) -> int:
	var i := table.size() - 1
	while i > 0 and old < int(table[i]):
		i -= 1
	var from := int(XP[int(GATES[i]) - 1])
	if i == table.size() - 1:
		return from
	var k := float(old - int(table[i])) / float(int(table[i + 1]) - int(table[i]))
	return from + int(k * (int(XP[int(GATES[i + 1]) - 1]) - from))
