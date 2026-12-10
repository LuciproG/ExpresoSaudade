extends PanelSuperpuesto
## Lista de ranuras para guardar o cargar partidas. Muestra las partidas dañadas
## en lugar de ocultarlas, para que el jugador sepa qué ocurrió.

enum Modo { GUARDAR, CARGAR }

var modo: Modo = Modo.GUARDAR
## Pregunta antes de sobrescribir una ranura que ya tiene una partida válida.
var _confirmar_sobrescribir: ConfirmationDialog
var _ranura_pendiente := 0

@onready var _titulo: Label = %Titulo
@onready var _lista: VBoxContainer = %Contenido
@onready var _mensaje: Label = %Mensaje


func _ready() -> void:
	super()
	_confirmar_sobrescribir = ConfirmationDialog.new()
	_confirmar_sobrescribir.title = "Sobrescribir partida"
	_confirmar_sobrescribir.dialog_autowrap = true
	_confirmar_sobrescribir.size = Vector2i(620, 200)
	_confirmar_sobrescribir.ok_button_text = "Sí, sobrescribir"
	_confirmar_sobrescribir.cancel_button_text = "Cancelar"
	_confirmar_sobrescribir.confirmed.connect(func() -> void: _guardar(_ranura_pendiente))
	add_child(_confirmar_sobrescribir)


func abrir_en_modo(nuevo_modo: Modo) -> void:
	modo = nuevo_modo
	_mensaje.text = ""
	abrir()


func _al_abrir() -> void:
	_titulo.text = "Guardar partida" if modo == Modo.GUARDAR else "Cargar partida"
	_reconstruir()


func _control_con_foco_inicial() -> Control:
	for fila in _lista.get_children():
		var boton := fila.get_node_or_null("Accion") as Button
		if boton and not boton.disabled:
			return boton
	return get_node_or_null("%Volver") as Control


func _reconstruir() -> void:
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	# El autoguardado se puede cargar, pero no elegir para guardar.
	var primera := Guardado.RANURA_AUTOMATICA if modo == Modo.CARGAR else 1
	for ranura in range(primera, Guardado.NUMERO_RANURAS + 1):
		_lista.add_child(_crear_fila(ranura))


func _crear_fila(ranura: int) -> Control:
	var info := Guardado.info_ranura(ranura)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var titulo := Label.new()
	titulo.text = Guardado.nombre_ranura(ranura)
	titulo.theme_type_variation = &"Subtitulo"
	var detalle := Label.new()
	detalle.theme_type_variation = &"Traduccion"
	detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not info["existe"]:
		detalle.text = "Vacía"
	elif not info["valida"]:
		detalle.text = "Archivo dañado: no se puede cargar. Puedes sobrescribirlo guardando aquí."
	else:
		detalle.text = "%s · %s" % [info["fecha"], info["resumen"]]
		if info["solo_respaldo"]:
			detalle.text += "\n(El archivo principal está dañado; se usará la copia de respaldo.)"
	textos.add_child(titulo)
	textos.add_child(detalle)

	var accion := Button.new()
	accion.name = "Accion"
	accion.custom_minimum_size = Vector2(200, 0)
	accion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if modo == Modo.GUARDAR:
		accion.text = "Guardar aquí"
		accion.pressed.connect(_pedir_guardar.bind(ranura, info))
	else:
		accion.text = "Cargar"
		accion.disabled = not info["valida"]
		accion.pressed.connect(_cargar.bind(ranura))

	fila.add_child(textos)
	fila.add_child(accion)
	return fila


func _pedir_guardar(ranura: int, info: Dictionary) -> void:
	if not info["valida"]:
		_guardar(ranura)
		return
	_ranura_pendiente = ranura
	_confirmar_sobrescribir.dialog_text = "La ranura %d ya tiene una partida (%s · %s). ¿Quieres reemplazarla por la actual?" % [ranura, info["fecha"], info["resumen"]]
	_confirmar_sobrescribir.popup_centered()


func _guardar(ranura: int) -> void:
	var resultado := Guardado.guardar(ranura)
	if resultado["ok"]:
		Sonidos.reproducir("guardar")
	_mensaje.text = resultado["mensaje"]
	_reconstruir()


func _cargar(ranura: int) -> void:
	var resultado := GestorEscenas.cargar_partida(ranura)
	if not resultado["ok"]:
		_mensaje.text = resultado["mensaje"]
		_reconstruir()
