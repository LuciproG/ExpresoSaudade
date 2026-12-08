extends PanelSuperpuesto
## Historial de diálogos: deja releer todo lo que ya se mostró en la partida.
##
## Muestra quién habló (o si era narración), el texto, la traducción (si están activadas)
## y las respuestas que eligió el jugador. Se abre con el botón «Historial», con la tecla H
## o con la rueda del ratón hacia arriba, como en las novelas visuales. Se cierra con
## «Volver», Esc, H o girando la rueda hacia abajo cuando ya se está al final.

const COLOR_NARRACION := Color(0.86, 0.85, 0.8, 1)
const COLOR_OPCION := Color(0.8, 0.96, 0.78, 1)
const COLOR_PARADA := Color(0.949, 0.761, 0.188, 1)

@onready var _lista: VBoxContainer = %Contenido
@onready var _desplazamiento: ScrollContainer = %Desplazamiento


func _al_abrir() -> void:
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	if EstadoPartida.historial.is_empty():
		var vacio := Label.new()
		vacio.text = "Todavía no hay diálogos en este viaje."
		vacio.theme_type_variation = &"Traduccion"
		_lista.add_child(vacio)
	for entrada in EstadoPartida.historial:
		_lista.add_child(_crear_entrada(entrada))
	_ir_al_final()


func _crear_entrada(entrada: Dictionary) -> Control:
	var tipo := str(entrada.get("tipo", "linea"))
	var nombre := str(entrada.get("nombre", ""))
	var traduccion := str(entrada.get("traduccion", ""))
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 2)
	columna.mouse_filter = Control.MOUSE_FILTER_PASS

	if tipo == "parada":
		var parada := Label.new()
		parada.text = "— Parada: %s —" % entrada.get("texto", "")
		parada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		parada.add_theme_color_override("font_color", COLOR_PARADA)
		columna.add_child(parada)
		return columna

	if tipo == "opcion":
		var etiqueta := Label.new()
		etiqueta.text = "Tu respuesta"
		etiqueta.theme_type_variation = &"Traduccion"
		columna.add_child(etiqueta)
		var respuesta := _crear_texto("» " + str(entrada.get("texto", "")))
		respuesta.add_theme_color_override("default_color", COLOR_OPCION)
		columna.add_child(respuesta)
	else:
		if nombre != "":
			var etiqueta_nombre := Label.new()
			etiqueta_nombre.text = nombre
			etiqueta_nombre.theme_type_variation = &"Subtitulo"
			etiqueta_nombre.add_theme_color_override("font_color", _color_de(str(entrada.get("personaje", "")), tipo))
			columna.add_child(etiqueta_nombre)
		var texto := _crear_texto(str(entrada.get("texto", "")))
		if nombre == "":
			# Narración: sin nombre y con un tono algo más apagado, como en la caja de diálogo.
			texto.add_theme_color_override("default_color", COLOR_NARRACION)
		columna.add_child(texto)

	if traduccion != "" and Preferencias.mostrar_traducciones:
		var etiqueta_traduccion := Label.new()
		etiqueta_traduccion.text = traduccion
		etiqueta_traduccion.theme_type_variation = &"Traduccion"
		etiqueta_traduccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		columna.add_child(etiqueta_traduccion)
	return columna


func _crear_texto(texto: String) -> RichTextLabel:
	var etiqueta := RichTextLabel.new()
	etiqueta.bbcode_enabled = true
	etiqueta.fit_content = true
	etiqueta.scroll_active = false
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Que la rueda del ratón llegue al desplazamiento aunque el puntero esté sobre el texto.
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.text = texto
	return etiqueta


## Color del nombre: el del personaje, aclarado para leerse sobre el fondo oscuro.
func _color_de(id_personaje: String, tipo: String) -> Color:
	if tipo == "fin":
		return COLOR_PARADA
	var personaje := Contenido.obtener_personaje(id_personaje)
	if not personaje.has("color"):
		return Color(0.98, 0.84, 0.45, 1)
	return Color.from_string(str(personaje["color"]), Color.WHITE).lerp(Color.WHITE, 0.45)


## Lleva la vista al mensaje más reciente cuando las líneas ya tienen su altura final.
func _ir_al_final() -> void:
	for _cuadro in 2:
		await get_tree().process_frame
	if is_inside_tree():
		_desplazamiento.scroll_vertical = int(_desplazamiento.get_v_scroll_bar().max_value)


func _esta_al_final() -> bool:
	var barra := _desplazamiento.get_v_scroll_bar()
	return _desplazamiento.scroll_vertical >= barra.max_value - barra.page - 2.0


func _input(evento: InputEvent) -> void:
	if not visible:
		return
	# Como en las novelas visuales: girar la rueda hacia abajo al final del historial lo cierra.
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_WHEEL_DOWN and _esta_al_final():
		get_viewport().set_input_as_handled()
		cerrar()


func _unhandled_input(evento: InputEvent) -> void:
	if visible and evento.is_action_pressed("historial"):
		get_viewport().set_input_as_handled()
		cerrar()
		return
	super(evento)
