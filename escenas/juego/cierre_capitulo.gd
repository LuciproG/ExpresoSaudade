extends PanelSuperpuesto
## Pantalla de cierre de un capítulo: muestra las consecuencias (vínculo, recuerdos y
## aprendizaje) y ofrece repetir, repasar, ver el mapa o volver al menú.

signal repetir_pedido(id_capitulo: String)
signal repasar_pedido
signal mapa_pedido
signal menu_pedido

var _id_capitulo := ""

@onready var _titulo: Label = %Titulo
@onready var _subtitulo: Label = %Subtitulo
@onready var _contenido: HBoxContainer = %Contenido
@onready var _aviso: Label = %Aviso


func _ready() -> void:
	super()
	%Repetir.pressed.connect(func(): repetir_pedido.emit(_id_capitulo))
	%Repasar.pressed.connect(repasar_pedido.emit)
	%VerMapa.pressed.connect(mapa_pedido.emit)
	%VolverMenu.pressed.connect(menu_pedido.emit)


func _control_con_foco_inicial() -> Control:
	return %VerMapa as Control


## Rellena la pantalla con el estado actual. Se llama ANTES de cerrar el capítulo,
## para que en modo práctica se vea el resultado de esa partida de práctica.
func preparar(id_capitulo: String) -> void:
	_id_capitulo = id_capitulo
	var capitulo := Contenido.obtener_capitulo(id_capitulo)
	_titulo.text = "Fin de %s" % capitulo.get("titulo", id_capitulo)
	_subtitulo.text = "Así terminó tu viaje de hoy."
	for hijo in _contenido.get_children():
		_contenido.remove_child(hijo)
		hijo.queue_free()

	# Dos columnas: a la izquierda los pasajeros, a la derecha el aprendizaje.
	var columna_pasajeros := VBoxContainer.new()
	columna_pasajeros.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columna_pasajeros.add_theme_constant_override("separation", 12)
	for id_personaje in capitulo.get("pasajeros", []):
		columna_pasajeros.add_child(_crear_bloque_pasajero(id_personaje))
	_contenido.add_child(columna_pasajeros)
	var aprendizaje := _crear_bloque_aprendizaje(capitulo)
	aprendizaje.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aprendizaje.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_contenido.add_child(aprendizaje)

	var avisos: PackedStringArray = []
	if EstadoPartida.en_practica():
		avisos.append("Modo práctica: tus vínculos, recuerdos y decisiones reales no cambian.")
	if capitulo.get("provisional", false):
		avisos.append("Fin de la demostración: el guion es provisional y las demás paradas aún no tienen contenido.")
	_aviso.text = "\n".join(avisos)


func _crear_bloque_pasajero(id_personaje: String) -> Control:
	var marco := PanelContainer.new()
	marco.theme_type_variation = &"Marco"
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	marco.add_child(columna)

	var nombre := Label.new()
	nombre.text = Contenido.nombre_personaje(id_personaje)
	nombre.theme_type_variation = &"Subtitulo"
	columna.add_child(nombre)

	var valor := EstadoPartida.obtener_vinculo(id_personaje)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	var barra := ProgressBar.new()
	barra.max_value = EstadoPartida.VINCULO_MAXIMO
	barra.value = valor
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(200, 18)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nivel := Label.new()
	nivel.text = "Vínculo: %s (%d/%d)" % [EstadoPartida.nombre_nivel_vinculo(valor), valor, EstadoPartida.VINCULO_MAXIMO]
	fila.add_child(barra)
	fila.add_child(nivel)
	columna.add_child(fila)

	for id_recuerdo in Contenido.recuerdos:
		var recuerdo: Dictionary = Contenido.recuerdos[id_recuerdo]
		if recuerdo.get("personaje", "") != id_personaje:
			continue
		var linea := Label.new()
		linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if EstadoPartida.tiene_recuerdo(id_recuerdo):
			linea.text = "Recuerdo obtenido: %s" % recuerdo.get("titulo", "")
			linea.theme_type_variation = &"Pista"
		else:
			linea.text = "Recuerdo por descubrir: %s" % recuerdo.get("pista_bloqueado", "???")
			linea.theme_type_variation = &"Traduccion"
		columna.add_child(linea)
	return marco


func _crear_bloque_aprendizaje(capitulo: Dictionary) -> Control:
	var marco := PanelContainer.new()
	marco.theme_type_variation = &"Marco"
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	marco.add_child(columna)

	var del_capitulo := _vocabulario_del_capitulo(capitulo)
	var descubiertas: Array = []
	for id_vocablo in del_capitulo:
		if EstadoPartida.vocabulario.has(id_vocablo):
			descubiertas.append(id_vocablo)

	var titulo := Label.new()
	titulo.text = "Aprendizaje"
	titulo.theme_type_variation = &"Subtitulo"
	columna.add_child(titulo)
	titulo = Label.new()
	titulo.text = "%d de %d palabras de esta parada" % [descubiertas.size(), del_capitulo.size()]
	titulo.theme_type_variation = &"Pista"
	columna.add_child(titulo)

	var palabras: PackedStringArray = []
	for id_vocablo in descubiertas:
		palabras.append(str(Contenido.vocabulario.get(id_vocablo, {}).get("pt", id_vocablo)))
	var lista := Label.new()
	lista.text = ", ".join(palabras) if not palabras.is_empty() else "Todavía ninguna."
	lista.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(lista)
	if descubiertas.size() < del_capitulo.size():
		var nota := Label.new()
		nota.text = "Otras decisiones te habrían mostrado más palabras."
		nota.theme_type_variation = &"Traduccion"
		columna.add_child(nota)
	return marco


## Todos los términos que aparecen en el capítulo, en cualquier camino.
func _vocabulario_del_capitulo(capitulo: Dictionary) -> Array:
	var ids: Array = []
	var nodos: Dictionary = capitulo.get("nodos", {})
	for id_nodo in nodos:
		var nodo: Dictionary = nodos[id_nodo]
		var fuentes: Array = [nodo.get("vocabulario", []), nodo.get("efectos", {}).get("vocabulario", [])]
		for opcion in nodo.get("opciones", []):
			fuentes.append(opcion.get("vocabulario", []))
			fuentes.append(opcion.get("efectos", {}).get("vocabulario", []))
		for fuente in fuentes:
			for id_vocablo in fuente:
				if not id_vocablo in ids:
					ids.append(id_vocablo)
	return ids
