extends Node
## Fotos de perfil de los empleados: se hacen una vez, de una en una, con su modelo 3D.

const Staff = preload("res://scripts/core/staff.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")

signal taken(id: String)

static var _photos := {}  ## id -> ImageTexture
var _busy := false


static func photo(id: String) -> Texture2D:
	return _photos.get(id)


## Hace las que falten. Sin pantalla (pruebas) no hay fotos.
func take_all() -> void:
	if _busy or _photos.size() == Staff.PEOPLE.size() or DisplayServer.get_name() == "headless":
		return
	_busy = true
	var cam := Preview.new()
	cam.setup(Vector2(256, 256))
	cam.position = Vector2(-4000, 0)
	cam.size = Vector2(256, 256)
	add_child(cam)
	cam._view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for p in Staff.PEOPLE:
		var id: String = p["id"]
		if _photos.has(id):
			continue
		cam.show_person(Staff.look(id, Staff.best_role(id)), true)
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		_photos[id] = ImageTexture.create_from_image(cam._view.get_texture().get_image())
		taken.emit(id)
	cam.queue_free()
	_busy = false
