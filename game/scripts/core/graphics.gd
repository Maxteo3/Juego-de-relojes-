extends RefCounted
## Ajustes de video, guardados aparte de la partida. Cada efecto pregunta aquí si le toca.

enum { LOW, MEDIUM, HIGH }
const NAMES := ["Baja", "Media", "Alta"]
const PATH := "user://ajustes.cfg"
## Desde qué calidad se enciende cada efecto.
const FROM := {
	"color": HIGH,          ## corrección de color
	"contact": MEDIUM,      ## sombras de contacto bajo muebles y personas
	"shafts": MEDIUM,       ## haces de luz
	"grass": MEDIUM,        ## pasto y hojas instanciados
	"pbr": MEDIUM,          ## mapas de rugosidad
	"ripples": MEDIUM,      ## ondas en los charcos
	"glow": HIGH,           ## bloom
	"ssao": HIGH,           ## oclusión ambiental en pantalla
	"planar": HIGH,         ## reflejo planar del piso y la calle mojada
}

static var quality := MEDIUM
static var motion_blur := false
static var rain := true
static var forced := {}  ## para medir: efecto -> bool, manda sobre la calidad


static func on(effect: String) -> bool:
	return forced.get(effect, quality >= int(FROM[effect]))


static func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	quality = clampi(int(c.get_value("video", "calidad", MEDIUM)), LOW, HIGH)
	motion_blur = bool(c.get_value("video", "desenfoque", false))
	rain = bool(c.get_value("video", "lluvia", true))


static func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("video", "calidad", quality)
	c.set_value("video", "desenfoque", motion_blur)
	c.set_value("video", "lluvia", rain)
	c.save(PATH)


static func msaa() -> Viewport.MSAA:
	return [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
