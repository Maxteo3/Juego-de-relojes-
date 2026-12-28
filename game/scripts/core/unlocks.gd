extends RefCounted
## Qué trae cada nivel. Se arma solo a partir de los catálogos, más las novedades que no se compran.

const Catalog = preload("res://scripts/core/catalog.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")

const NEWS := {
	2: ["Encargos: clientes que te dejan su reloj para arreglar"],
	3: ["Vendedores que traen relojes usados"],
	5: ["Encargos con 2 pedidos a la vez"],
	7: ["Subastas de relojes, día por medio"],
	8: ["Hasta 3 encargos a la vez"],
	10: ["Encargos con 3 pedidos a la vez"],
	12: ["Subastas con 4 lotes"],
	15: ["Hasta 4 encargos a la vez"],
	16: ["Encargos con 4 pedidos a la vez"],
	17: ["Subastas con 5 lotes"],
}


static func for_level(n: int) -> Array:
	var out: Array = NEWS.get(n, []).duplicate()
	for w in Catalog.WATCHES:
		if int(w["license_level"]) == n:
			out.append("Licencia %s" % w["name"])
	for d in Furn.FURNITURE + Furn.EQUIPMENT + Furn.EXPANSIONS:
		if int(d["level"]) == n:
			out.append(String(d["name"]))
	return out
