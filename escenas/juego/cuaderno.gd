extends PanelSuperpuesto
## Cuaderno del maquinista: glosario que se llena solo con el vocabulario escuchado o usado.

@onready var _contador: Label = %Contador
@onready var _buscar: LineEdit = %Buscar
@onready var _lista: VBoxContainer = %Contenido


func _ready() -> void:
	super()
	_buscar.text_changed.connect(func(_texto): _reconstruir())


func _al_abrir() -> void:
	_buscar.text = ""
	_reconstruir()


func _reconstruir() -> void:
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	_contador.text = "Palabras descubiertas: %d de %d" % [EstadoPartida.vocabulario.size(), Contenido.vocabulario.size()]

	var filtro := _buscar.text.strip_edges().to_lower()
	var entradas: Array = []
	for id_vocablo in EstadoPartida.vocabulario:
		var vocablo: Dictionary = Contenido.vocabulario.get(id_vocablo, {})
		if vocablo.is_empty():
			continue  # Término de una versión anterior del contenido.
		var buscable := (str(vocablo.get("pt", "")) + " " + str(vocablo.get("es", ""))).to_lower()
		if filtro == "" or buscable.contains(filtro):
			entradas.append(vocablo)
	entradas.sort_custom(func(a, b): return str(a.get("pt", "")).naturalnocasecmp_to(str(b.get("pt", ""))) < 0)

	if entradas.is_empty():
		var vacio := Label.new()
		vacio.text = "Todavía no has descubierto palabras." if filtro == "" else "No hay resultados para «%s»." % filtro
		vacio.theme_type_variation = &"Traduccion"
		_lista.add_child(vacio)
		return
	for vocablo in entradas:
		_lista.add_child(_crear_entrada(vocablo))


func _crear_entrada(vocablo: Dictionary) -> Control:
	var marco := PanelContainer.new()
	marco.theme_type_variation = &"Marco"
	var columna := VBoxContainer.new()
	marco.add_child(columna)
	var principal := Label.new()
	principal.text = "%s — %s" % [vocablo.get("pt", ""), vocablo.get("es", "")]
	principal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columna.add_child(principal)
	var nota := str(vocablo.get("nota", ""))
	if nota != "":
		var etiqueta_nota := Label.new()
		etiqueta_nota.text = nota
		etiqueta_nota.theme_type_variation = &"Traduccion"
		etiqueta_nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		columna.add_child(etiqueta_nota)
	return marco
