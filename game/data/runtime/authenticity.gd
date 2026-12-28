class_name Authenticity
extends RefCounted
## Comprobación de autenticidad. Nivel de herramienta: 1 lupa, 2 kit de autenticidad,
## 3 analizador de calibre. Una réplica se descubre si su calidad <= nivel de la herramienta
## (burda = 1, buena = 2, casi perfecta = 3).

const TOOL_NAMES := ["", "Lupa", "Kit de autenticidad", "Analizador de calibre"]
const WITH_TOOL := ["", "Con la lupa", "Con el kit de autenticidad", "Con el analizador de calibre"]
## Probabilidad de que un cliente descubra la réplica y vuelva a reclamar.
const COMPLAINT_CHANCE := [0.0, 0.6, 0.3, 0.1]


## Devuelve {"detected": bool, "new": bool, "certain": bool, "text": String}.
static func check(w: WatchInstance, tool_level: int) -> Dictionary:
	tool_level = clampi(tool_level, 1, 3)
	w.auth_checked = max(w.auth_checked, tool_level)
	if w.is_replica() and w.authenticity <= tool_level:
		var newly := not w.auth_detected
		w.auth_detected = true
		return {"detected": true, "new": newly, "certain": true,
			"text": "%s lo ves claro: es una %s." % [WITH_TOOL[tool_level], WatchInstance.AUTH_NAMES[w.authenticity].to_lower()]}
	if tool_level >= 3:
		return {"detected": false, "new": false, "certain": true, "text": "Original confirmado por el analizador."}
	return {"detected": false, "new": false, "certain": false,
		"text": "%s no ves nada raro, pero no puedes asegurar que sea original." % WITH_TOOL[tool_level]}


static func status_text(w: WatchInstance) -> String:
	if w.auth_detected:
		return WatchInstance.AUTH_NAMES[w.authenticity]
	if w.auth_passed:
		return "Original según tus pruebas"
	if w.auth_checked >= 3:
		return "Original (confirmado)"
	if w.auth_checked > 0:
		return "Sin confirmar"
	return "Sin comprobar"


## ¿Reclamará el cliente? Solo si es réplica y se vendió a precio de original.
static func complaint_roll(w: WatchInstance, price: int, roll: float) -> bool:
	if not w.is_replica():
		return false
	if w.auth_detected and price <= int(Valuation.estimate(w, 50.0, false) * 1.5):
		return false  # se vendió como réplica, a precio de réplica
	return roll < COMPLAINT_CHANCE[w.authenticity]
