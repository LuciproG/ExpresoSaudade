extends Control
## Menú principal: Nuevo viaje, Continuar, Cargar partida, Ajustes, Cómo jugar, Créditos y Salir.

const PanelRanuras := preload("res://escenas/menus/panel_ranuras.gd")

@onready var _boton_nuevo: Button = %Nuevo
@onready var _boton_continuar: Button = %Continuar
@onready var _boton_cargar: Button = %Cargar
@onready var _ayuda_continuar: Label = %AyudaContinuar
@onready var _aviso: Label = %Aviso
@onready var _panel_ajustes: PanelSuperpuesto = %PanelAjustes
@onready var _panel_como_jugar: PanelSuperpuesto = %PanelComoJugar
@onready var _panel_creditos: PanelSuperpuesto = %PanelCreditos
@onready var _panel_ranuras: PanelRanuras = %PanelRanuras
var _confirmar_nuevo: ConfirmationDialog


func _ready() -> void:
	Musica.menu()
	Sonidos.ambiente("")
	# Logotipo de art/interfaz/titulo/titulo.png; sin él, queda el título escrito.
	var logotipo := Arte.textura(Arte.TITULO)
	%ImagenTitulo.texture = logotipo
	%ImagenTitulo.visible = logotipo != null
	%Titulo.visible = logotipo == null
	_boton_nuevo.pressed.connect(_nuevo_viaje)
	_confirmar_nuevo = ConfirmationDialog.new()
	_confirmar_nuevo.title = "Nuevo viaje"
	_confirmar_nuevo.dialog_text = "Empezar de cero reemplazará el autoguardado del viaje actual. Tus ranuras guardadas a mano no se tocan."
	_confirmar_nuevo.dialog_autowrap = true
	_confirmar_nuevo.size = Vector2i(620, 200)
	_confirmar_nuevo.ok_button_text = "Empezar de cero"
	_confirmar_nuevo.cancel_button_text = "Cancelar"
	_confirmar_nuevo.confirmed.connect(GestorEscenas.nuevo_viaje)
	add_child(_confirmar_nuevo)
	_boton_continuar.pressed.connect(_continuar)
	_boton_cargar.pressed.connect(_panel_ranuras.abrir_en_modo.bind(PanelRanuras.Modo.CARGAR))
	%Ajustes.pressed.connect(_abrir_panel.bind(_panel_ajustes))
	%ComoJugar.pressed.connect(_abrir_panel.bind(_panel_como_jugar))
	%Creditos.pressed.connect(_abrir_panel.bind(_panel_creditos))
	%Salir.pressed.connect(get_tree().quit)
	for panel in [_panel_ajustes, _panel_como_jugar, _panel_creditos, _panel_ranuras]:
		panel.cerrado.connect(_al_cerrar_panel)

	var mensajes: PackedStringArray = []
	if Preferencias.aviso_carga != "":
		mensajes.append(Preferencias.aviso_carga)
		Preferencias.aviso_carga = ""
	var pendiente := GestorEscenas.tomar_mensaje()
	if pendiente != "":
		mensajes.append(pendiente)
	_aviso.text = "\n".join(mensajes)

	_actualizar_continuar()
	Foco.enfocar_luego(_boton_nuevo)


func _actualizar_continuar() -> void:
	# Cada ranura se lee una sola vez (leerla valida el archivo entero).
	var infos := Guardado.infos_ranuras()
	var ranura := Guardado.ranura_mas_reciente(infos)
	_boton_continuar.disabled = ranura == -1
	# «Cargar partida» se abre si hay algún archivo, aunque esté dañado: el panel explica qué pasó.
	_boton_cargar.disabled = not infos.any(func(info: Dictionary) -> bool: return info["existe"])
	if ranura == -1:
		_ayuda_continuar.text = "No hay partidas guardadas."
	else:
		_ayuda_continuar.text = "%s · %s" % [Guardado.nombre_ranura(ranura), infos[ranura]["resumen"]]


## Carga la partida válida más reciente. Si falla, explica el motivo sin salir del menú.
func _continuar() -> void:
	var ranura := Guardado.ranura_mas_reciente()
	if ranura == -1:
		_aviso.text = "No hay ninguna partida que se pueda cargar."
		_actualizar_continuar()
		return
	var resultado := GestorEscenas.cargar_partida(ranura)
	if not resultado["ok"]:
		_aviso.text = resultado["mensaje"]
		_actualizar_continuar()


## Si hay un autoguardado válido, se pide confirmación antes de reemplazarlo.
func _nuevo_viaje() -> void:
	if Guardado.info_ranura(Guardado.RANURA_AUTOMATICA)["valida"]:
		_confirmar_nuevo.popup_centered()
	else:
		GestorEscenas.nuevo_viaje()


func _abrir_panel(panel: PanelSuperpuesto) -> void:
	panel.abrir()


func _al_cerrar_panel() -> void:
	_actualizar_continuar()
	Foco.enfocar_luego(_boton_nuevo)
