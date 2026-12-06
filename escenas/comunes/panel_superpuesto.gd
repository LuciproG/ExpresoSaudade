class_name PanelSuperpuesto
extends Control
## Base de los paneles que se abren encima de otra pantalla (ajustes, cuaderno, mapa...).
##
## El fondo oscuro bloquea los clics de la escena de atrás. El panel se cierra con Esc
## o con el botón que tenga el nombre único «Volver» (%Volver), si existe.

signal cerrado

## Si es falso, Esc no cierra el panel.
@export var cerrable := true


func _ready() -> void:
	var volver := get_node_or_null("%Volver") as BaseButton
	if volver:
		volver.pressed.connect(cerrar)


func abrir() -> void:
	show()
	_al_abrir()
	var control := _control_con_foco_inicial()
	if control:
		control.grab_focus.call_deferred()


func cerrar() -> void:
	if not visible:
		return
	hide()
	cerrado.emit()


## Las escenas hijas pueden sobrescribir esto para actualizar su contenido al abrirse.
func _al_abrir() -> void:
	pass


## Control que recibe el foco del teclado al abrir. Por defecto, el botón «Volver».
func _control_con_foco_inicial() -> Control:
	return get_node_or_null("%Volver") as Control


func _unhandled_input(evento: InputEvent) -> void:
	if visible and cerrable and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()
