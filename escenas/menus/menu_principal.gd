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


func _ready() -> void:
	# Logotipo de art/interfaz/titulo/titulo.png; sin él, queda el título escrito.
	var logotipo := Arte.textura(Arte.TITULO)
	%ImagenTitulo.texture = logotipo
	%ImagenTitulo.visible = logotipo != null
	%Titulo.visible = logotipo == null
	_boton_nuevo.pressed.connect(GestorEscenas.nuevo_viaje)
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
	var ranura := Guardado.ranura_mas_reciente()
	_boton_continuar.disabled = ranura == -1
	# «Cargar partida» se abre si hay algún archivo, aunque esté dañado: el panel explica qué pasó.
	var hay_archivos := false
	for numero in range(1, Guardado.NUMERO_RANURAS + 1):
		if Guardado.info_ranura(numero)["existe"]:
			hay_archivos = true
	_boton_cargar.disabled = not hay_archivos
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
	_actualizar_continuar()
	Foco.enfocar_luego(_boton_nuevo)
