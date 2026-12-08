extends PanelSuperpuesto
## Mapa de la línea con las cinco paradas del documento de diseño.
## Las paradas sin archivo de capítulo se marcan como «Sin contenido todavía».

signal estacion_elegida(id_estacion: String)

const ANCHO_RIEL := 32

@onready var _linea: VBoxContainer = %Linea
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
	var estaciones: Array = Contenido.estaciones
	for i in estaciones.size():
		if i > 0:
			_linea.add_child(_crear_tramo())
		_linea.add_child(_crear_tarjeta(estaciones[i], en_curso))


func _todo_completado() -> bool:
	for estacion in Contenido.estaciones:
		var capitulo = estacion.get("capitulo")
		if capitulo is String and Contenido.existe_capitulo(capitulo) and not EstadoPartida.estacion_completada(str(estacion.get("id", ""))):
			return false
	return true


func _control_con_foco_inicial() -> Control:
	for bloque in _linea.get_children():
		var boton := bloque.find_child("Accion", true, false) as Button
		if boton and not boton.disabled:
			return boton
	return get_node_or_null("%Volver") as Control


## Fila de una parada: punto en la línea, nombre y estado, «Detalles» y la acción.
func _crear_tarjeta(estacion: Dictionary, en_curso: String) -> Control:
	var id_estacion := str(estacion.get("id", ""))
	var capitulo = estacion.get("capitulo")
	var tiene_contenido := capitulo is String and Contenido.existe_capitulo(capitulo)
	var completada := EstadoPartida.estacion_completada(id_estacion)

	var bloque := VBoxContainer.new()
	bloque.add_theme_constant_override("separation", 4)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	bloque.add_child(fila)

	var riel := CenterContainer.new()
	riel.custom_minimum_size = Vector2(ANCHO_RIEL, 0)
	# Punto de la parada: imágenes de art/interfaz/mapa/.
	var punto := TextureRect.new()
	punto.name = "Parada"
	punto.custom_minimum_size = Vector2(24, 24)
	punto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	punto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if id_estacion == en_curso:
		punto.texture = Arte.textura(Arte.PARADA_ACTUAL)
	elif tiene_contenido:
		punto.texture = Arte.textura(Arte.PARADA_DISPONIBLE)
	else:
		punto.texture = Arte.textura(Arte.PARADA_SIN_CONTENIDO)
	riel.add_child(punto)
	fila.add_child(riel)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_theme_constant_override("separation", 0)
	_agregar_etiqueta(textos, str(estacion.get("nombre", "")), &"Subtitulo")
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
	_agregar_etiqueta(textos, estado, &"Pista" if tiene_contenido else &"Traduccion")
	fila.add_child(textos)

	var nivel = estacion.get("nivel")
	var texto_nivel: String = nivel if nivel is String and nivel != "" else "pendiente de definir"
	var detalles := Label.new()
	detalles.text = "Tema: %s\nPasajero: %s\nNivel: %s" % [estacion.get("tema", ""), estacion.get("pasajero_posible", ""), texto_nivel]
	detalles.theme_type_variation = &"Traduccion"
	detalles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", ANCHO_RIEL + 14)
	margen.add_theme_constant_override("margin_bottom", 6)
	margen.add_child(detalles)
	margen.visible = false

	var boton_detalles := Button.new()
	boton_detalles.text = "Detalles"
	boton_detalles.toggle_mode = true
	boton_detalles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boton_detalles.toggled.connect(func(activo: bool):
		margen.visible = activo
		boton_detalles.text = "Ocultar" if activo else "Detalles")
	fila.add_child(boton_detalles)

	var accion := Button.new()
	accion.name = "Accion"
	accion.custom_minimum_size = Vector2(190, 0)
	accion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	fila.add_child(accion)
	bloque.add_child(margen)
	return bloque


## Tramo de vía que une dos paradas.
func _crear_tramo() -> Control:
	var fila := HBoxContainer.new()
	var riel := CenterContainer.new()
	riel.custom_minimum_size = Vector2(ANCHO_RIEL, 0)
	var via := TextureRect.new()
	via.name = "Via"
	via.custom_minimum_size = Vector2(4, 18)
	via.texture = Arte.textura(Arte.VIA)
	via.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	via.stretch_mode = TextureRect.STRETCH_TILE
	riel.add_child(via)
	fila.add_child(riel)
	return fila


func _agregar_etiqueta(padre: Control, texto: String, variacion: StringName) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variacion != &"":
		etiqueta.theme_type_variation = variacion
	padre.add_child(etiqueta)
