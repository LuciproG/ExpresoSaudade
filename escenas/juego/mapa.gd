extends PanelSuperpuesto
## Mapa de la línea con las cinco paradas del documento de diseño.
## Las paradas sin archivo de capítulo se marcan como «Sin contenido todavía».

signal estacion_elegida(id_estacion: String)

@onready var _linea: HBoxContainer = %Linea
@onready var _explicacion: Label = %Explicacion


func _al_abrir() -> void:
	var en_curso := EstadoPartida.capitulo_actual
	if en_curso != "":
		_explicacion.text = "Estás en %s. Termina esta parada para viajar a otra." % Contenido.obtener_estacion(en_curso).get("nombre", "")
	else:
		_explicacion.text = "Elige la próxima parada del Expreso Saudade."
	for hijo in _linea.get_children():
		_linea.remove_child(hijo)
		hijo.queue_free()
	for estacion in Contenido.estaciones:
		_linea.add_child(_crear_tarjeta(estacion, en_curso))


func _control_con_foco_inicial() -> Control:
	for tarjeta in _linea.get_children():
		var boton := tarjeta.find_child("Accion", true, false) as Button
		if boton and not boton.disabled:
			return boton
	return get_node_or_null("%Volver") as Control


func _crear_tarjeta(estacion: Dictionary, en_curso: String) -> Control:
	var id_estacion := str(estacion.get("id", ""))
	var capitulo = estacion.get("capitulo")
	var tiene_contenido := capitulo is String and Contenido.existe_capitulo(capitulo)
	var completada := EstadoPartida.estacion_completada(id_estacion)

	var tarjeta := PanelContainer.new()
	tarjeta.theme_type_variation = &"Marco"
	tarjeta.custom_minimum_size = Vector2(205, 0)
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not tiene_contenido:
		tarjeta.modulate = Color(1, 1, 1, 0.6)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	tarjeta.add_child(columna)

	_agregar_etiqueta(columna, str(estacion.get("nombre", "")), &"Subtitulo")
	_agregar_etiqueta(columna, "Tema: %s" % estacion.get("tema", ""), &"")
	_agregar_etiqueta(columna, "Pasajero: %s" % estacion.get("pasajero_posible", ""), &"Traduccion")
	var nivel = estacion.get("nivel")
	var texto_nivel: String = nivel if nivel is String and nivel != "" else "pendiente de definir"
	_agregar_etiqueta(columna, "Nivel: %s" % texto_nivel, &"Traduccion")

	var estado := ""
	if not tiene_contenido:
		estado = "Sin contenido todavía"
	elif id_estacion == en_curso:
		estado = "Estás aquí"
	elif completada:
		estado = "Completada"
	else:
		estado = "Disponible"
	if estacion.get("provisional", false) and tiene_contenido:
		estado += " (guion provisional)"
	_agregar_etiqueta(columna, estado, &"Pista")

	var espacio := Control.new()
	espacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(espacio)

	var accion := Button.new()
	accion.name = "Accion"
	if not tiene_contenido:
		accion.text = "Próximamente"
		accion.disabled = true
	elif en_curso != "":
		accion.text = "En viaje" if id_estacion == en_curso else "No disponible"
		accion.disabled = true
	else:
		accion.text = "Repetir" if completada else "Viajar"
		accion.pressed.connect(func(): estacion_elegida.emit(id_estacion))
	columna.add_child(accion)
	return tarjeta


func _agregar_etiqueta(padre: Control, texto: String, variacion: StringName) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variacion != &"":
		etiqueta.theme_type_variation = variacion
	padre.add_child(etiqueta)
