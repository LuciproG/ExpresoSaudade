extends PanelSuperpuesto
## Vínculos con los pasajeros y recuerdos desbloqueables.

@onready var _lista: VBoxContainer = %Contenido


func _al_abrir() -> void:
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	var hay_pasajeros := false
	for id_personaje in Contenido.personajes:
		var personaje: Dictionary = Contenido.personajes[id_personaje]
		if personaje.get("es_pasajero", false):
			hay_pasajeros = true
			_lista.add_child(_crear_ficha(id_personaje, personaje))
	if not hay_pasajeros:
		var vacio := Label.new()
		vacio.text = "Todavía no hay pasajeros definidos."
		_lista.add_child(vacio)


func _crear_ficha(id_personaje: String, personaje: Dictionary) -> Control:
	var marco := PanelContainer.new()
	marco.theme_type_variation = &"Marco"
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	marco.add_child(columna)

	var nombre := Label.new()
	nombre.theme_type_variation = &"Subtitulo"
	columna.add_child(nombre)
	if not EstadoPartida.conoce_a(id_personaje):
		nombre.text = "???"
		var desconocido := Label.new()
		desconocido.text = "Todavía no ha subido a tu tren."
		desconocido.theme_type_variation = &"Traduccion"
		columna.add_child(desconocido)
		return marco

	nombre.text = str(personaje.get("nombre", id_personaje))
	var descripcion := Label.new()
	descripcion.text = str(personaje.get("descripcion", ""))
	descripcion.theme_type_variation = &"Traduccion"
	descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(descripcion)

	var valor := EstadoPartida.obtener_vinculo(id_personaje)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	var barra := ProgressBar.new()
	barra.min_value = EstadoPartida.VINCULO_MINIMO
	barra.max_value = EstadoPartida.VINCULO_MAXIMO
	barra.value = valor
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(260, 18)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nivel := Label.new()
	nivel.text = "Vínculo: %s (%d/%d)" % [EstadoPartida.nombre_nivel_vinculo(valor), valor, EstadoPartida.VINCULO_MAXIMO]
	fila.add_child(barra)
	fila.add_child(nivel)
	columna.add_child(fila)

	var titulo_recuerdos := Label.new()
	titulo_recuerdos.text = "Recuerdos"
	columna.add_child(titulo_recuerdos)
	var tiene_recuerdos_definidos := false
	for id_recuerdo in Contenido.recuerdos:
		var recuerdo: Dictionary = Contenido.recuerdos[id_recuerdo]
		if recuerdo.get("personaje", "") != id_personaje:
			continue
		tiene_recuerdos_definidos = true
		var linea := Label.new()
		linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if EstadoPartida.tiene_recuerdo(id_recuerdo):
			linea.text = "• %s: %s" % [recuerdo.get("titulo", ""), recuerdo.get("descripcion", "")]
		else:
			linea.text = "• ??? — %s" % recuerdo.get("pista_bloqueado", "Recuerdo por descubrir.")
			linea.theme_type_variation = &"Traduccion"
		columna.add_child(linea)
	if not tiene_recuerdos_definidos:
		titulo_recuerdos.text = "Recuerdos: ninguno por ahora."
	return marco
