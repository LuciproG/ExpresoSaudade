extends CanvasLayer
## Menú de pausa: Reanudar, Guardar, Cargar, Ajustes y Volver al menú.
## Funciona con el árbol en pausa porque su process_mode es «Siempre».

const PanelRanuras := preload("res://escenas/menus/panel_ranuras.gd")

@onready var _raiz: Control = %Raiz
@onready var _mensaje: Label = %Mensaje
@onready var _reanudar: Button = %Reanudar
@onready var _panel_ranuras: PanelRanuras = %PanelRanuras
@onready var _panel_ajustes: PanelSuperpuesto = %PanelAjustes
@onready var _confirmar_salida: ConfirmationDialog = %ConfirmarSalida


func _ready() -> void:
	_raiz.hide()
	_reanudar.pressed.connect(cerrar)
	%Guardar.pressed.connect(_panel_ranuras.abrir_en_modo.bind(PanelRanuras.Modo.GUARDAR))
	%Cargar.pressed.connect(_panel_ranuras.abrir_en_modo.bind(PanelRanuras.Modo.CARGAR))
	%Ajustes.pressed.connect(_panel_ajustes.abrir)
	%VolverMenu.pressed.connect(_confirmar_salida.popup_centered)
	_confirmar_salida.confirmed.connect(GestorEscenas.ir_al_menu.bind(""))
	_panel_ranuras.cerrado.connect(func(): Foco.enfocar_luego(_reanudar))
	_panel_ajustes.cerrado.connect(func(): Foco.enfocar_luego(_reanudar))


func abrir() -> void:
	get_tree().paused = true
	_mensaje.text = ""
	_raiz.show()
	Foco.enfocar_luego(_reanudar)


func cerrar() -> void:
	_raiz.hide()
	get_tree().paused = false


## Pide confirmación para volver al menú principal (también se usa desde la pantalla de cierre).
func pedir_volver_al_menu() -> void:
	_confirmar_salida.popup_centered()


func esta_abierto() -> bool:
	return _raiz.visible


func _unhandled_input(evento: InputEvent) -> void:
	# Los paneles hijos (ranuras, ajustes) reciben Esc antes y lo consumen al cerrarse.
	if _raiz.visible and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()
