extends RefCounted
## Qué trae cada nivel. Se arma solo a partir de los catálogos, más las novedades que no se compran.

const Catalog = preload("res://scripts/core/catalog.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Staff = preload("res://scripts/core/staff.gd")
const Decor = preload("res://scripts/core/decor.gd")

const NEWS := {
	2: ["Encargos: clientes que te dejan su reloj para arreglar"],
	3: ["Vendedores que traen relojes usados", "Cuidado: puede haber robos de noche", "1 empleado"],
	8: ["Encargos con 2 pedidos a la vez", "2 empleados"],
	12: ["3 empleados"],
	13: ["Encargos de limpieza completa: pagan más"],
	18: ["Subastas de relojes, día por medio"],
	23: ["Hasta 3 encargos a la vez"],
	31: ["Encargos con 3 pedidos a la vez"],
	44: ["Subastas con 4 lotes"],
	56: ["Hasta 4 encargos a la vez"],
	63: ["Encargos con 4 pedidos a la vez"],
	66: ["Subastas con 5 lotes"],
	81: ["Hasta 5 encargos a la vez"],
}


static func for_level(n: int) -> Array:
	var out: Array = NEWS.get(n, []).duplicate()
	for w in Catalog.WATCHES:
		if int(w["license_level"]) == n:
			out.append("Licencia %s" % w["name"])
	for d in Furn.FURNITURE + Furn.EQUIPMENT + Furn.EXPANSIONS + Furn.ROOMS + Furn.SAFES.slice(1):
		if int(d["level"]) == n:
			out.append(String(d["name"]))
	for p in Staff.PEOPLE:
		if int(p["level"]) == n and n > 1:
			var best := Staff.best_role(p["id"])
			out.append("Candidato: %s (%s, %d de 5 estrellas)" % [p["name"], String(Staff.ROLES[best]["name"]).to_lower(), Staff.stars(p["id"], best)])
	var looks: Array = []
	for kind in Decor.STYLES:
		for s in Decor.STYLES[kind]:
			if int(s["level"]) == n and int(s["cost"]) > 0:
				looks.append(s["name"])
	if not looks.is_empty():
		out.append("Remodelar: " + ", ".join(looks))
	return out
