class_name FichaPalabra
extends Button
## Ficha con una palabra del minijuego de ordenar. Se puede arrastrar a otra zona
## o pulsar (clic, Intro o Espacio) para moverla entre la frase y el banco.

signal pulsada(ficha: FichaPalabra)

var palabra := ""
## Verdadero mientras dura un arrastre que empezó en esta ficha.
var _arrastrando := false
var _fotograma_fin_arrastre := -10


func _init(texto_palabra := "") -> void:
	palabra = texto_palabra
	text = texto_palabra
	theme_type_variation = &"FichaPalabra"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Mover la ficha ya suena con «ficha_soltar».
	set_meta(Sonidos.SIN_CLIC, true)


func _ready() -> void:
	pressed.connect(_al_pulsar)


func _al_pulsar() -> void:
	# Un arrastre recién terminado no debe contar también como clic
	# (si no, la ficha soltada en la frase volvería al banco).
	if _arrastrando or Engine.get_process_frames() - _fotograma_fin_arrastre < 2:
		return
	pulsada.emit(self)


func _notification(que: int) -> void:
	if que == NOTIFICATION_DRAG_END and _arrastrando:
		_fotograma_fin_arrastre = Engine.get_process_frames()
		# Se limpia al final del fotograma, después de que el botón procese la suelta.
		set_deferred("_arrastrando", false)


func _get_drag_data(_posicion: Vector2) -> Variant:
	var vista := Button.new()
	vista.text = text
	vista.theme_type_variation = &"FichaPalabra"
	vista.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(vista)
	Sonidos.reproducir("ficha_coger")
	_arrastrando = true
	return {"tipo": "ficha_palabra", "ficha": self}


## Soltar una ficha sobre otra la coloca justo antes de esta.
func _can_drop_data(_posicion: Vector2, datos: Variant) -> bool:
	var zona = get_parent()
	return zona != null and zona.has_method("recibir_ficha") and zona._can_drop_data(Vector2.ZERO, datos)


func _drop_data(_posicion: Vector2, datos: Variant) -> void:
	var zona = get_parent()
	Sonidos.reproducir("ficha_soltar")
	zona.recibir_ficha(datos["ficha"], get_index())
