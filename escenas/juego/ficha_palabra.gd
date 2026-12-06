class_name FichaPalabra
extends Button
## Ficha con una palabra del minijuego de ordenar. Se puede arrastrar a otra zona
## o pulsar (clic, Intro o Espacio) para moverla entre la frase y el banco.

signal pulsada(ficha: FichaPalabra)

var palabra := ""
var _fotograma_fin_arrastre := -10


func _init(texto_palabra := "") -> void:
	palabra = texto_palabra
	text = texto_palabra
	theme_type_variation = &"FichaPalabra"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	pressed.connect(_al_pulsar)


func _al_pulsar() -> void:
	# Un arrastre recién terminado no debe contar también como clic.
	if Engine.get_process_frames() - _fotograma_fin_arrastre < 2:
		return
	pulsada.emit(self)


func _notification(que: int) -> void:
	if que == NOTIFICATION_DRAG_END:
		_fotograma_fin_arrastre = Engine.get_process_frames()


func _get_drag_data(_posicion: Vector2) -> Variant:
	var vista := Button.new()
	vista.text = text
	vista.theme_type_variation = &"FichaPalabra"
	vista.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(vista)
	return {"tipo": "ficha_palabra", "ficha": self}


## Soltar una ficha sobre otra la coloca justo antes de esta.
func _can_drop_data(_posicion: Vector2, datos: Variant) -> bool:
	var zona = get_parent()
	return zona != null and zona.has_method("recibir_ficha") and zona._can_drop_data(Vector2.ZERO, datos)


func _drop_data(_posicion: Vector2, datos: Variant) -> void:
	var zona = get_parent()
	zona.recibir_ficha(datos["ficha"], get_index())
