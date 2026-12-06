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
	elif _todo_completado():
		_explicacion.text = "Ya recorriste todo el contenido disponible. Puedes repetir una parada en modo práctica: no cambia tu partida."
	else:
		_explicacion.text = "Elige la próxima parada del Expreso Saudade."
	for hijo in _linea.get_children():
		_linea.remove_child(hijo)
		hijo.queue_free()
	for estacion in Contenido.estaciones:
		_linea.add_child(_crear_tarjeta(estacion, en_curso))


func _todo_completado() -> bool:
	for estacion in Contenido.estaciones:
		var capitulo = estacion.get("capitulo")
		if capitulo is String and Contenido.existe_capitulo(capitulo) and not EstadoPartida.estacion_completada(str(estacion.get("id", ""))):
			return false
	return true


func _control_con_foco_inicial() -> Control:
	for tarjeta in _linea.get_children():
		var boton := tarjeta.find_child("Accion", true, false) as Button
		if boton and not boton.disabled:
			return boton
	return get_node_or_null("%Volver") as Control


## Tarjeta compacta: nombre, estado y acción primero; el tema y el pasajero, en «Detalles».
func _crear_tarjeta(estacion: Dictionary, en_curso: String) -> Control:
	var id_estacion := str(estacion.get("id", ""))
	var capitulo = estacion.get("capitulo")
	var tiene_contenido := capitulo is String and Contenido.existe_capitulo(capitulo)
	var completada := EstadoPartida.estacion_completada(id_estacion)

	var tarjeta := PanelContainer.new()
	tarjeta.theme_type_variation = &"Marco"
	tarjeta.custom_minimum_size = Vector2(205, 0)
	tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tarjeta.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not tiene_contenido:
		tarjeta.modulate = Color(1, 1, 1, 0.6)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	tarjeta.add_child(columna)

	_agregar_etiqueta(columna, str(estacion.get("nombre", "")), &"Subtitulo")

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
		estado += " · guion provisional"
	_agregar_etiqueta(columna, estado, &"Pista")

	var accion := Button.new()
	accion.name = "Accion"
	if not tiene_contenido:
		accion.text = "Próximamente"
		accion.disabled = true
	elif en_curso != "":
		accion.text = "En viaje" if id_estacion == en_curso else "No disponible"
		accion.disabled = true
	else:
		accion.text = "Practicar" if completada else "Viajar"
		accion.tooltip_text = "Repite la parada sin cambiar tu partida." if completada else ""
		accion.pressed.connect(func(): estacion_elegida.emit(id_estacion))
	columna.add_child(accion)

	var nivel = estacion.get("nivel")
	var texto_nivel: String = nivel if nivel is String and nivel != "" else "pendiente de definir"
	var detalles := Label.new()
	detalles.text = "Tema: %s\nPasajero: %s\nNivel: %s" % [estacion.get("tema", ""), estacion.get("pasajero_posible", ""), texto_nivel]
	detalles.theme_type_variation = &"Traduccion"
	detalles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalles.visible = false
	var boton_detalles := Button.new()
	boton_detalles.text = "Detalles"
	boton_detalles.toggle_mode = true
	boton_detalles.flat = true
	boton_detalles.toggled.connect(func(activo: bool):
		detalles.visible = activo
		boton_detalles.text = "Ocultar detalles" if activo else "Detalles")
	columna.add_child(boton_detalles)
	columna.add_child(detalles)
	return tarjeta


func _agregar_etiqueta(padre: Control, texto: String, variacion: StringName) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variacion != &"":
		etiqueta.theme_type_variation = variacion
	padre.add_child(etiqueta)
