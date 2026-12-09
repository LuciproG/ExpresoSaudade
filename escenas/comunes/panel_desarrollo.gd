extends CanvasLayer
## Panel de desarrollo (F12): saltar a cualquier nodo del guion, ganar minijuegos y preparar
## vínculos, marcas, recuerdos, estaciones y partidas sin jugar. Incluye un contador de
## rendimiento (FPS, 1 % bajo, carga del hilo principal y memoria).
##
## Solo existe en compilaciones de depuración (el editor o una exportación «debug»): en la
## versión final se borra al arrancar y F12 no hace nada.

const TIPOS_MINIJUEGO := ["ordenar", "atrapar", "disparar", "clasificar", "memoria"]
const COLORES_TIPO := {
	"dialogo": Color(0.92, 0.92, 0.92),
	"eleccion": Color(1.0, 0.8, 0.35),
	"minijuego": Color(0.45, 0.85, 1.0),
	"efecto": Color(0.6, 0.6, 0.6),
	"condicion": Color(0.6, 0.6, 0.6),
	"fin": Color(0.5, 0.95, 0.55),
}
## Resultados que puede forzar el botón «Ganar» (ver ReproductorDialogo.nivel_resultado).
const RESULTADOS := {
	"excelente": {"primer_intento": true},
	"bien": {"primer_intento": false},
	"con_ayuda": {"ayuda_usada": true},
}
## Cuadros que se recuerdan para el promedio y el 1 % bajo (unos 10 s a 60 FPS).
const CUADROS_MEDIDOS := 600
const REFRESCO_RENDIMIENTO := 0.25

var _pausa_previa := false
var _raiz: Control
var _estado: Label
var _aviso: Label
var _capitulos: OptionButton
var _buscador: LineEdit
var _lista_nodos: ItemList
var _info_minijuego: Label
var _botones_ganar: Array[Button] = []
var _filas_personajes: VBoxContainer
var _lista_marcas: VBoxContainer
var _lista_recuerdos: VBoxContainer
var _lista_estaciones: VBoxContainer
var _rendimiento: Label
var _tiempos_cuadro: Array[float] = []
var _hasta_refresco := 0.0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_rendimiento()
	_crear_panel()


func esta_abierto() -> bool:
	return _raiz.visible


func abrir() -> void:
	if esta_abierto():
		return
	_pausa_previa = get_tree().paused
	get_tree().paused = true
	_raiz.show()
	_refrescar()


func cerrar() -> void:
	if not esta_abierto():
		return
	_raiz.hide()
	get_tree().paused = _pausa_previa


func _input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_F12:
		get_viewport().set_input_as_handled()
		if esta_abierto():
			cerrar()
		else:
			abrir()
	elif esta_abierto() and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()


# --- Acciones (públicas para la prueba de humo) ----------------------------------------

## Deja la partida lista para retomarse en «id_nodo», como si se cargara allí, con el fondo
## y el paisaje que habría en ese punto. No cambia de pantalla.
func preparar_salto(id_capitulo: String, id_nodo: String) -> void:
	if not EstadoPartida.en_partida:
		EstadoPartida.nueva_partida()
	if EstadoPartida.capitulo_actual != id_capitulo:
		EstadoPartida.iniciar_capitulo(id_capitulo)
	EstadoPartida.nodo_actual = id_nodo
	EstadoPartida.estado_minijuego.clear()
	# shortcut: toma el último fondo y paisaje en el orden del archivo, no por la rama real; basta mientras el guion se escriba en orden.
	var fondo := ""
	var paisaje := ""
	var nodos: Dictionary = Contenido.obtener_capitulo(id_capitulo).get("nodos", {})
	for id in nodos:
		if id == id_nodo:
			break
		fondo = str(nodos[id].get("fondo", fondo))
		paisaje = str(nodos[id].get("paisaje", paisaje))
	EstadoPartida.fondo_actual = fondo
	EstadoPartida.paisaje_actual = paisaje


func saltar(id_capitulo: String, id_nodo: String) -> void:
	preparar_salto(id_capitulo, id_nodo)
	cerrar()
	GestorEscenas.ir_al_viaje("Panel de desarrollo: saltaste a «%s»." % id_nodo)


## Primer nodo después de «desde» (en el orden del archivo) cuyo tipo está en «tipos», o "".
static func buscar_siguiente(id_capitulo: String, desde: String, tipos: Array) -> String:
	var nodos: Dictionary = Contenido.obtener_capitulo(id_capitulo).get("nodos", {})
	var pasado := desde == "" or not nodos.has(desde)
	for id in nodos:
		if pasado and str(nodos[id].get("tipo", "dialogo")) in tipos:
			return id
		if id == desde:
			pasado = true
	return ""


## Todas las marcas que pone o consulta el guion de un capítulo.
static func marcas_del_capitulo(id_capitulo: String) -> PackedStringArray:
	var encontradas := PackedStringArray()
	_buscar_marcas(Contenido.obtener_capitulo(id_capitulo), encontradas)
	encontradas.sort()
	return encontradas


static func _buscar_marcas(valor: Variant, encontradas: PackedStringArray) -> void:
	if valor is Dictionary:
		for clave in valor:
			if clave in ["marcas", "sin_marcas"] and valor[clave] is Array:
				for marca in valor[clave]:
					if not str(marca) in encontradas:
						encontradas.append(str(marca))
			else:
				_buscar_marcas(valor[clave], encontradas)
	elif valor is Array:
		for elemento in valor:
			_buscar_marcas(elemento, encontradas)


## Termina el minijuego abierto con «excelente», «bien» o «con_ayuda». Devuelve si había uno.
func ganar_minijuego(nivel: String) -> bool:
	var reproductor = _reproductor()
	if reproductor == null or not reproductor.minijuego_abierto():
		return false
	reproductor.forzar_fin_minijuego(RESULTADOS[nivel])
	return true


## FPS promedio y del 1 % de cuadros más lentos a partir de duraciones de cuadro (segundos).
static func estadisticas_fps(tiempos: Array) -> Dictionary:
	if tiempos.is_empty():
		return {"promedio": 0.0, "bajo_1": 0.0}
	var total := 0.0
	for tiempo in tiempos:
		total += tiempo
	var ordenados := tiempos.duplicate()
	ordenados.sort()
	var peores := ordenados.slice(-maxi(1, ceili(tiempos.size() * 0.01)))
	var total_peores := 0.0
	for tiempo in peores:
		total_peores += tiempo
	return {
		"promedio": tiempos.size() / total if total > 0.0 else 0.0,
		"bajo_1": peores.size() / total_peores if total_peores > 0.0 else 0.0,
	}


func _reproductor():
	var escena := get_tree().current_scene
	return escena.get_node_or_null("%Reproductor") if escena else null


func _id_capitulo_elegido() -> String:
	if _capitulos.selected < 0:
		return ""
	return str(_capitulos.get_item_metadata(_capitulos.selected))


# --- Construcción de la interfaz ---------------------------------------------------------

func _crear_panel() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.hide()
	add_child(_raiz)
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.55)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(fondo)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.set_anchor_and_offset(SIDE_LEFT, 0.04, 0)
	panel.set_anchor_and_offset(SIDE_TOP, 0.04, 0)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.96, 0)
	panel.set_anchor_and_offset(SIDE_BOTTOM, 0.96, 0)
	_raiz.add_child(panel)
	var margen := MarginContainer.new()
	for lado in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	panel.add_child(margen)
	var columna := VBoxContainer.new()
	margen.add_child(columna)

	var cabecera := HBoxContainer.new()
	columna.add_child(cabecera)
	var titulo := Label.new()
	titulo.text = "Panel de desarrollo"
	titulo.add_theme_font_size_override("font_size", 26)
	cabecera.add_child(titulo)
	var espacio := Control.new()
	espacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(espacio)
	var interruptor := CheckButton.new()
	interruptor.text = "Rendimiento"
	interruptor.toggled.connect(_mostrar_rendimiento)
	cabecera.add_child(interruptor)
	var cerrar_boton := Button.new()
	cerrar_boton.text = "✕  Cerrar (F12)"
	cerrar_boton.pressed.connect(cerrar)
	cabecera.add_child(cerrar_boton)

	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.add_theme_font_size_override("font_size", 16)
	_estado.modulate = Color(1, 1, 1, 0.8)
	columna.add_child(_estado)

	var pestanas := TabContainer.new()
	pestanas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(pestanas)
	for crear in [_crear_saltar, _crear_minijuego, _crear_personajes, _crear_decisiones, _crear_partida]:
		var pagina: Control = crear.call()
		pestanas.add_child(pagina)
		pestanas.set_tab_title(pestanas.get_tab_count() - 1, pagina.get_meta("titulo"))

	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 16)
	_aviso.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
	columna.add_child(_aviso)


func _pagina(titulo: String) -> VBoxContainer:
	var pagina := VBoxContainer.new()
	pagina.set_meta("titulo", titulo)
	pagina.add_theme_constant_override("separation", 10)
	return pagina


func _boton(texto: String, accion: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.pressed.connect(accion)
	return boton


func _desplazable(contenido: Control) -> ScrollContainer:
	var desplazable := ScrollContainer.new()
	desplazable.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desplazable.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desplazable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desplazable.add_child(contenido)
	return desplazable


func _crear_saltar() -> Control:
	var pagina := _pagina("Saltar")
	var filtros := HBoxContainer.new()
	pagina.add_child(filtros)
	_capitulos = OptionButton.new()
	for estacion in Contenido.estaciones:
		var id_capitulo = estacion.get("capitulo")
		if id_capitulo is String and Contenido.existe_capitulo(id_capitulo):
			_capitulos.add_item(str(estacion.get("nombre", id_capitulo)))
			_capitulos.set_item_metadata(_capitulos.item_count - 1, id_capitulo)
	_capitulos.item_selected.connect(func(_i): _llenar_nodos())
	filtros.add_child(_capitulos)
	_buscador = LineEdit.new()
	_buscador.placeholder_text = "Buscar por nombre, personaje o texto…"
	_buscador.clear_button_enabled = true
	_buscador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buscador.text_changed.connect(func(_t): _llenar_nodos())
	filtros.add_child(_buscador)

	var rapidos := HBoxContainer.new()
	pagina.add_child(rapidos)
	rapidos.add_child(_boton("⏮ Inicio del capítulo", func(): _saltar_rapido([], true)))
	rapidos.add_child(_boton("Siguiente elección", func(): _saltar_rapido(["eleccion"])))
	rapidos.add_child(_boton("Siguiente minijuego", func(): _saltar_rapido(TIPOS_MINIJUEGO)))
	rapidos.add_child(_boton("Final del capítulo ⏭", func(): _saltar_rapido(["fin"])))

	var leyenda := Label.new()
	leyenda.text = "Doble clic en un nodo para saltar.   Blanco: diálogo · Dorado: elección · Celeste: minijuego · Gris: efecto/condición · Verde: fin"
	leyenda.add_theme_font_size_override("font_size", 15)
	leyenda.modulate = Color(1, 1, 1, 0.7)
	pagina.add_child(leyenda)

	_lista_nodos = ItemList.new()
	_lista_nodos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista_nodos.add_theme_font_size_override("font_size", 16)
	_lista_nodos.item_activated.connect(func(i): saltar(_id_capitulo_elegido(), str(_lista_nodos.get_item_metadata(i))))
	pagina.add_child(_lista_nodos)
	return pagina


func _saltar_rapido(tipos: Array, al_inicio := false) -> void:
	var id_capitulo := _id_capitulo_elegido()
	var destino := str(Contenido.obtener_capitulo(id_capitulo).get("inicio", ""))
	if not al_inicio:
		var desde := EstadoPartida.nodo_actual if EstadoPartida.capitulo_actual == id_capitulo else ""
		destino = buscar_siguiente(id_capitulo, desde, tipos)
	if destino == "":
		_avisar("No hay más nodos de ese tipo después del actual.")
		return
	saltar(id_capitulo, destino)


func _crear_minijuego() -> Control:
	var pagina := _pagina("Minijuego")
	_info_minijuego = Label.new()
	_info_minijuego.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pagina.add_child(_info_minijuego)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 16)
	pagina.add_child(botones)
	for nivel in [["excelente", "★ Ganar excelente"], ["bien", "Ganar bien"], ["con_ayuda", "Ganar con ayuda"]]:
		var boton := _boton(nivel[1], func(): _ganar(nivel[0]))
		boton.custom_minimum_size = Vector2(240, 70)
		botones.add_child(boton)
		_botones_ganar.append(boton)
	var nota := Label.new()
	nota.text = "Excelente = sin errores ni ayuda (da las bonificaciones de primer intento). Con ayuda = como si Carlos lo terminara."
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.add_theme_font_size_override("font_size", 15)
	nota.modulate = Color(1, 1, 1, 0.7)
	pagina.add_child(nota)
	return pagina


func _ganar(nivel: String) -> void:
	if ganar_minijuego(nivel):
		cerrar()
	else:
		_avisar("No hay ningún minijuego abierto.")


func _crear_personajes() -> Control:
	var pagina := _pagina("Personajes")
	_filas_personajes = VBoxContainer.new()
	_filas_personajes.add_theme_constant_override("separation", 8)
	pagina.add_child(_desplazable(_filas_personajes))
	return pagina


func _crear_decisiones() -> Control:
	var pagina := _pagina("Decisiones")
	var columnas := HBoxContainer.new()
	columnas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columnas.add_theme_constant_override("separation", 24)
	pagina.add_child(columnas)
	_lista_marcas = VBoxContainer.new()
	_lista_recuerdos = VBoxContainer.new()
	for par in [["Marcas de decisiones", _lista_marcas], ["Recuerdos", _lista_recuerdos]]:
		var bloque := VBoxContainer.new()
		bloque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var titulo := Label.new()
		titulo.text = par[0]
		bloque.add_child(titulo)
		bloque.add_child(_desplazable(par[1]))
		columnas.add_child(bloque)
	return pagina


func _crear_partida() -> Control:
	var pagina := _pagina("Partida")
	var titulo := Label.new()
	titulo.text = "Estaciones completadas"
	pagina.add_child(titulo)
	_lista_estaciones = VBoxContainer.new()
	pagina.add_child(_lista_estaciones)
	pagina.add_child(_boton("Descubrir todo el vocabulario", _descubrir_vocabulario))

	for accion in ["Guardar", "Cargar"]:
		var fila := HBoxContainer.new()
		var etiqueta := Label.new()
		etiqueta.text = accion + " en ranura:"
		etiqueta.custom_minimum_size.x = 220
		fila.add_child(etiqueta)
		for ranura in range(1, Guardado.NUMERO_RANURAS + 1):
			fila.add_child(_boton(str(ranura), func(): _usar_ranura(accion, ranura)))
		pagina.add_child(fila)

	var finales := HBoxContainer.new()
	finales.add_child(_boton("Nueva partida", _nueva_partida))
	finales.add_child(_boton("Volver al menú", _volver_al_menu))
	pagina.add_child(finales)
	return pagina


func _usar_ranura(accion: String, ranura: int) -> void:
	if accion == "Guardar":
		_avisar(Guardado.guardar(ranura)["mensaje"])
		return
	# Se cierra antes: cargar quita la pausa y cerrar no debe volver a ponerla.
	cerrar()
	var resultado := GestorEscenas.cargar_partida(ranura)
	if not resultado["ok"]:
		abrir()
		_avisar(resultado["mensaje"])


func _nueva_partida() -> void:
	cerrar()
	GestorEscenas.nuevo_viaje()


func _volver_al_menu() -> void:
	cerrar()
	GestorEscenas.ir_al_menu()


func _descubrir_vocabulario() -> void:
	# Directo, sin señales, para no llenar la pantalla de avisos.
	for id_vocablo in Contenido.vocabulario:
		if not EstadoPartida.vocabulario.has(id_vocablo):
			EstadoPartida.vocabulario[id_vocablo] = 1
	_avisar("Vocabulario completo: %d palabras." % EstadoPartida.vocabulario.size())


func _avisar(texto: String) -> void:
	_aviso.text = texto


# --- Contenido de las pestañas (se rehace al abrir) --------------------------------------

func _refrescar() -> void:
	_aviso.text = ""
	if _capitulos.item_count > 0:
		for i in _capitulos.item_count:
			if _capitulos.get_item_metadata(i) == EstadoPartida.capitulo_actual:
				_capitulos.select(i)
		if _capitulos.selected < 0:
			_capitulos.select(0)
	_llenar_nodos()
	_actualizar_estado()
	_llenar_personajes()
	_llenar_decisiones()
	_llenar_estaciones()
	var reproductor = _reproductor()
	var abierto: bool = reproductor != null and reproductor.minijuego_abierto()
	for boton in _botones_ganar:
		boton.disabled = not abierto
	_info_minijuego.text = "Minijuego abierto: «%s». Elige cómo terminarlo:" % EstadoPartida.nodo_actual if abierto \
		else "No hay ningún minijuego abierto. Usa «Siguiente minijuego» en la pestaña Saltar para llegar a uno."


func _actualizar_estado() -> void:
	if not EstadoPartida.en_partida:
		_estado.text = "Sin partida (menú principal). Saltar a un nodo empieza una partida nueva."
		return
	var nodo: Dictionary = Contenido.obtener_capitulo(EstadoPartida.capitulo_actual).get("nodos", {}).get(EstadoPartida.nodo_actual, {})
	var vinculos := PackedStringArray()
	for id_personaje in EstadoPartida.vinculos:
		var valor := EstadoPartida.obtener_vinculo(id_personaje)
		vinculos.append("%s %d (%s)" % [Contenido.nombre_personaje(id_personaje), valor, EstadoPartida.nombre_nivel_vinculo(valor)])
	_estado.text = "Capítulo: %s · Nodo: %s (%s)%s · Vínculos: %s" % [
		EstadoPartida.capitulo_actual if EstadoPartida.capitulo_actual != "" else "en el mapa",
		EstadoPartida.nodo_actual if EstadoPartida.nodo_actual != "" else "—",
		nodo.get("tipo", "—"),
		" · PRÁCTICA" if EstadoPartida.en_practica() else "",
		", ".join(vinculos) if not vinculos.is_empty() else "ninguno",
	]


func _llenar_nodos() -> void:
	_lista_nodos.clear()
	var filtro := _buscador.text.strip_edges().to_lower()
	var nodos: Dictionary = Contenido.obtener_capitulo(_id_capitulo_elegido()).get("nodos", {})
	for id_nodo in nodos:
		var nodo: Dictionary = nodos[id_nodo]
		var tipo := str(nodo.get("tipo", "dialogo"))
		var quien := Contenido.nombre_personaje(str(nodo.get("personaje", "")))
		var texto := str(nodo.get("texto", nodo.get("titulo", ""))).replace("\n", " ")
		if tipo == "condicion":
			texto = "si se cumple → %s, si no → %s" % [nodo.get("entonces", ""), nodo.get("sino", "")]
		elif tipo == "efecto":
			texto = "→ %s" % nodo.get("siguiente", "")
		var linea := "%s   [%s]   %s%s" % [id_nodo, tipo, quien + ": " if quien != "" else "", texto.left(90)]
		if filtro != "" and not filtro in linea.to_lower():
			continue
		var indice := _lista_nodos.add_item(linea)
		_lista_nodos.set_item_metadata(indice, id_nodo)
		_lista_nodos.set_item_custom_fg_color(indice, COLORES_TIPO.get("minijuego" if tipo in TIPOS_MINIJUEGO else tipo, Color.WHITE))
		if id_nodo == EstadoPartida.nodo_actual and _id_capitulo_elegido() == EstadoPartida.capitulo_actual:
			_lista_nodos.select(indice)
			_lista_nodos.ensure_current_is_visible.call_deferred()


func _llenar_personajes() -> void:
	for hijo in _filas_personajes.get_children():
		hijo.queue_free()
	for id_personaje in Contenido.personajes:
		if not Contenido.obtener_personaje(id_personaje).get("es_pasajero", false):
			continue
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		var retrato := TextureRect.new()
		retrato.texture = Arte.retrato(id_personaje)
		retrato.custom_minimum_size = Vector2(54, 72)
		retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fila.add_child(retrato)
		var nombre := Label.new()
		nombre.text = Contenido.nombre_personaje(id_personaje)
		nombre.custom_minimum_size.x = 180
		fila.add_child(nombre)
		var deslizador := HSlider.new()
		deslizador.min_value = EstadoPartida.VINCULO_MINIMO
		deslizador.max_value = EstadoPartida.VINCULO_MAXIMO
		deslizador.step = 1
		deslizador.tick_count = EstadoPartida.VINCULO_MAXIMO + 1
		deslizador.ticks_on_borders = true
		deslizador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deslizador.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		deslizador.set_value_no_signal(EstadoPartida.obtener_vinculo(id_personaje))
		fila.add_child(deslizador)
		var valor := Label.new()
		valor.custom_minimum_size.x = 210
		fila.add_child(valor)
		var mostrar := func() -> void:
			var v := EstadoPartida.obtener_vinculo(id_personaje)
			valor.text = "%d · %s" % [v, EstadoPartida.nombre_nivel_vinculo(v)] if EstadoPartida.conoce_a(id_personaje) else "Sin conocer"
		mostrar.call()
		deslizador.value_changed.connect(func(v: float) -> void:
			# Directo, sin la señal, para no mostrar un aviso por cada paso del deslizador.
			EstadoPartida.vinculos[id_personaje] = int(v)
			mostrar.call()
			_actualizar_estado())
		_filas_personajes.add_child(fila)


func _llenar_decisiones() -> void:
	for lista in [_lista_marcas, _lista_recuerdos]:
		for hijo in lista.get_children():
			hijo.queue_free()
	var marcas := marcas_del_capitulo(_id_capitulo_elegido())
	for id_marca in EstadoPartida.marcas:
		if not id_marca in marcas:
			marcas.append(id_marca)
	for id_marca in marcas:
		_lista_marcas.add_child(_casilla(id_marca, EstadoPartida.tiene_marca(id_marca), func(activa: bool) -> void:
			if activa:
				EstadoPartida.poner_marca(id_marca)
			else:
				EstadoPartida.marcas.erase(id_marca)))
	for id_recuerdo in Contenido.recuerdos:
		var recuerdo: Dictionary = Contenido.recuerdos[id_recuerdo]
		var texto := "%s  (%s)" % [recuerdo.get("titulo", id_recuerdo), Contenido.nombre_personaje(str(recuerdo.get("personaje", "")))]
		_lista_recuerdos.add_child(_casilla(texto, EstadoPartida.tiene_recuerdo(id_recuerdo), func(activa: bool) -> void:
			if activa and not EstadoPartida.tiene_recuerdo(id_recuerdo):
				EstadoPartida.recuerdos.append(id_recuerdo)
			elif not activa:
				EstadoPartida.recuerdos.erase(id_recuerdo)))


func _llenar_estaciones() -> void:
	for hijo in _lista_estaciones.get_children():
		hijo.queue_free()
	for estacion in Contenido.estaciones:
		var id_estacion := str(estacion.get("id", ""))
		_lista_estaciones.add_child(_casilla(str(estacion.get("nombre", id_estacion)), EstadoPartida.estacion_completada(id_estacion), func(activa: bool) -> void:
			if activa and not EstadoPartida.estacion_completada(id_estacion):
				EstadoPartida.estaciones_completadas.append(id_estacion)
			elif not activa:
				EstadoPartida.estaciones_completadas.erase(id_estacion)))


func _casilla(texto: String, marcada: bool, al_cambiar: Callable) -> CheckBox:
	var casilla := CheckBox.new()
	casilla.text = texto
	casilla.set_pressed_no_signal(marcada)
	casilla.toggled.connect(al_cambiar)
	return casilla


# --- Rendimiento ---------------------------------------------------------------------------

func _crear_rendimiento() -> void:
	_rendimiento = Label.new()
	_rendimiento.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_rendimiento.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_rendimiento.position += Vector2(-12, 50)
	_rendimiento.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rendimiento.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rendimiento.add_theme_font_size_override("font_size", 15)
	_rendimiento.add_theme_color_override("font_outline_color", Color.BLACK)
	_rendimiento.add_theme_constant_override("outline_size", 5)
	_rendimiento.hide()
	add_child(_rendimiento)


func _mostrar_rendimiento(mostrar: bool) -> void:
	_tiempos_cuadro.clear()
	_hasta_refresco = 0.0
	_rendimiento.visible = mostrar


func _process(delta: float) -> void:
	if not _rendimiento.visible:
		return
	_tiempos_cuadro.append(delta)
	if _tiempos_cuadro.size() > CUADROS_MEDIDOS:
		_tiempos_cuadro.pop_front()
	_hasta_refresco -= delta
	if _hasta_refresco > 0.0:
		return
	_hasta_refresco = REFRESCO_RENDIMIENTO
	var fps := estadisticas_fps(_tiempos_cuadro)
	var proceso := Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var duracion_media: float = 1.0 / fps["promedio"] if fps["promedio"] > 0.0 else 0.0
	var carga := 100.0 * proceso / duracion_media if duracion_media > 0.0 else 0.0
	var memoria := OS.get_memory_info()
	_rendimiento.text = "FPS %d · prom %.0f · 1%% bajo %.0f\nCPU (hilo principal) %.1f ms · %.0f %%\nRAM juego %.0f MB · VRAM %.0f MB\nRAM sistema libre %.1f / %.1f GB" % [
		Engine.get_frames_per_second(), fps["promedio"], fps["bajo_1"],
		proceso * 1000.0, carga,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		memoria.get("available", 0) / 1073741824.0, memoria.get("physical", 0) / 1073741824.0,
	]
