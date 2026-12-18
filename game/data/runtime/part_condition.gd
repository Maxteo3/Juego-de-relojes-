class_name PartCondition
extends Resource
## Estado de una pieza concreta (0–100).

@export_range(0, 100) var integrity: float = 100.0  ## golpes, grietas, óxido
@export_range(0, 100) var dirt: float = 0.0  ## se arregla limpiando
@export_range(0, 100) var polish: float = 100.0  ## arañazos superficiales
@export_range(0, 100) var lubrication: float = 100.0  ## solo movimientos
@export var is_original: bool = true
@export var hidden_defect: bool = false
@export var defect_note: String = ""
## Integridad que aparenta antes de inspeccionarla (oculta el defecto).
@export var apparent_integrity: float = 100.0
@export var revealed: bool = false


## Calidad 0..1. Si `apparent` y no se ha inspeccionado, el defecto no cuenta.
func quality(apparent: bool = false) -> float:
	var integ := integrity
	if apparent and hidden_defect and not revealed:
		integ = apparent_integrity
	var q := integ * 0.55 + (100.0 - dirt) * 0.2 + polish * 0.25
	return clampf(q / 100.0, 0.0, 1.0)


func is_broken() -> bool:
	return integrity < 15.0


func grade(apparent: bool = false) -> String:
	var q := quality(apparent)
	if q > 0.9:
		return "Excelente"
	if q > 0.7:
		return "Bueno"
	if q > 0.45:
		return "Usado"
	if q > 0.15:
		return "Dañado"
	return "Roto"
