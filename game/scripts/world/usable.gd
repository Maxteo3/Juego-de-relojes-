extends StaticBody3D
## Objeto genérico que se usa con E (ordenador, cartel de abrir...).
## `prompt_fn` devuelve el texto; `on_use` se llama al pulsar E.

var prompt_fn: Callable = func(): return ""
var on_use: Callable = func(): pass


func get_prompt(_player) -> String:
	return prompt_fn.call()


func interact(_player) -> void:
	on_use.call()
