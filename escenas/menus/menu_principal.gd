extends Control
## Menú principal: Nuevo viaje, Continuar, Ajustes, Cómo jugar, Créditos y Salir.

@onready var _boton_nuevo: Button = %Nuevo
@onready var _boton_continuar: Button = %Continuar
@onready var _ayuda_continuar: Label = %AyudaContinuar
@onready var _aviso: Label = %Aviso
@onready var _panel_ajustes: PanelSuperpuesto = %PanelAjustes
@onready var _panel_como_jugar: PanelSuperpuesto = %PanelComoJugar
@onready var _panel_creditos: PanelSuperpuesto = %PanelCreditos


func _ready() -> void:
	_boton_nuevo.pressed.connect(GestorEscenas.nuevo_viaje)
	_boton_continuar.pressed.connect(_continuar)
	%Ajustes.pressed.connect(_abrir_panel.bind(_panel_ajustes))
	%ComoJugar.pressed.connect(_abrir_panel.bind(_panel_como_jugar))
	%Creditos.pressed.connect(_abrir_panel.bind(_panel_creditos))
	%Salir.pressed.connect(get_tree().quit)
	for panel in [_panel_ajustes, _panel_como_jugar, _panel_creditos]:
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
	var ranura := Guardado.ranura_mas_reciente()
	_boton_continuar.disabled = ranura == -1
	if ranura == -1:
		_ayuda_continuar.text = "No hay partidas guardadas."
	else:
		var info := Guardado.info_ranura(ranura)
		_ayuda_continuar.text = "Ranura %d · %s" % [ranura, info["resumen"]]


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


func _abrir_panel(panel: PanelSuperpuesto) -> void:
	panel.abrir()


func _al_cerrar_panel() -> void:
	Foco.enfocar_luego(_boton_nuevo)
