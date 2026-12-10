extends CanvasLayer
## Menú de pausa: Reanudar, Guardar, Cargar, Ajustes y Volver al menú.
## Funciona con el árbol en pausa porque su process_mode es «Siempre».

const PanelRanuras := preload("res://escenas/menus/panel_ranuras.gd")

@onready var _raiz: Control = %Raiz
@onready var _panel: Control = $Raiz/Centro/Panel
@onready var _mensaje: Label = %Mensaje
@onready var _reanudar: Button = %Reanudar
@onready var _panel_ranuras: PanelRanuras = %PanelRanuras
@onready var _panel_ajustes: PanelSuperpuesto = %PanelAjustes
@onready var _confirmar_salida: ConfirmationDialog = %ConfirmarSalida


func _ready() -> void:
	_raiz.hide()
	_reanudar.pressed.connect(cerrar)
	_reanudar.set_meta(Sonidos.SIN_CLIC, true)
	%Guardar.pressed.connect(_panel_ranuras.abrir_en_modo.bind(PanelRanuras.Modo.GUARDAR))
	%Cargar.pressed.connect(_panel_ranuras.abrir_en_modo.bind(PanelRanuras.Modo.CARGAR))
	%Ajustes.pressed.connect(_panel_ajustes.abrir)
	%VolverMenu.pressed.connect(_confirmar_salida.popup_centered)
	_confirmar_salida.confirmed.connect(GestorEscenas.ir_al_menu.bind(""))
	# Mientras hay un subpanel abierto, el panel de pausa se oculta para que no asome por detrás.
	for subpanel in [_panel_ranuras, _panel_ajustes]:
		subpanel.visibility_changed.connect(_al_cambiar_subpanel)


func _al_cambiar_subpanel() -> void:
	var hay_subpanel: bool = _panel_ranuras.visible or _panel_ajustes.visible
	_panel.visible = not hay_subpanel
	if not hay_subpanel and _raiz.visible:
		Foco.enfocar_luego(_reanudar)


func abrir() -> void:
	get_tree().paused = true
	Sonidos.reproducir("panel_abrir")
	_mensaje.text = ""
	_raiz.show()
	Foco.enfocar_luego(_reanudar)


func cerrar() -> void:
	_raiz.hide()
	Sonidos.reproducir("panel_cerrar")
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
