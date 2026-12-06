extends Control
## Reproductor de capítulos de novela visual.
##
## Recorre los nodos de un capítulo en JSON: diálogos, elecciones, minijuegos de ordenar,
## efectos, condiciones y fin. La lógica es genérica: para cambiar la historia solo hay
## que editar los archivos de res://contenido/capitulos/.

signal capitulo_terminado(id_capitulo: String)

## Caracteres por segundo del efecto de escritura.
const VELOCIDAD_TEXTO := 55.0
## Límite de nodos automáticos seguidos (efecto/condición) para detectar bucles en el guion.
const MAXIMO_SALTOS := 100

var _capitulo: Dictionary = {}
var _id_capitulo := ""
var _nodo: Dictionary = {}
var _tween_texto: Tween

@onready var _mensaje_vacio: Label = %MensajeVacio
@onready var _retrato: Control = %Retrato
@onready var _color_retrato: ColorRect = %ColorRetrato
@onready var _inicial: Label = %Inicial
@onready var _nombre_retrato: Label = %NombreRetrato
@onready var _expresion: Label = %Expresion
@onready var _panel_opciones: Control = %PanelOpciones
@onready var _opciones: VBoxContainer = %Opciones
@onready var _caja: PanelContainer = %CajaDialogo
@onready var _nombre: Label = %Nombre
@onready var _texto: RichTextLabel = %Texto
@onready var _traduccion: Label = %Traduccion
@onready var _siguiente: Button = %Siguiente
@onready var _minijuego = %Minijuego


func _ready() -> void:
	_siguiente.pressed.connect(_avanzar)
	_caja.gui_input.connect(_al_pulsar_caja)
	_minijuego.terminado.connect(_al_terminar_minijuego)
	Preferencias.preferencias_cambiadas.connect(_actualizar_traducciones)
	mostrar_vacio()


## Estado sin capítulo: el tren espera en el mapa.
func mostrar_vacio() -> void:
	_capitulo = {}
	_id_capitulo = ""
	_mensaje_vacio.show()
	_retrato.hide()
	_caja.hide()
	_panel_opciones.hide()
	_minijuego.hide()


func hay_capitulo() -> bool:
	return _id_capitulo != ""


## Empieza un capítulo, o lo retoma desde un nodo concreto (al cargar una partida).
func iniciar(id_capitulo: String, id_nodo := "") -> void:
	_capitulo = Contenido.obtener_capitulo(id_capitulo)
	if _capitulo.is_empty():
		push_error("No se pudo abrir el capítulo «%s»." % id_capitulo)
		mostrar_vacio()
		return
	_id_capitulo = id_capitulo
	var nodos: Dictionary = _capitulo.get("nodos", {})
	if id_nodo == "" or not nodos.has(id_nodo):
		id_nodo = str(_capitulo.get("inicio", ""))
	_mensaje_vacio.hide()
	_ir_a(id_nodo)


func _ir_a(id_nodo: String) -> void:
	var nodos: Dictionary = _capitulo.get("nodos", {})
	# Los nodos de efecto y condición se resuelven al instante, sin mostrarse.
	for _salto in MAXIMO_SALTOS:
		if not nodos.has(id_nodo):
			_mostrar_error("El guion no tiene el nodo «%s»." % id_nodo)
			return
		var nodo: Dictionary = nodos[id_nodo]
		var tipo := str(nodo.get("tipo", "dialogo"))
		if tipo == "efecto":
			EstadoPartida.aplicar_efectos(nodo.get("efectos", {}))
			id_nodo = str(nodo.get("siguiente", ""))
		elif tipo == "condicion":
			var cumple := EstadoPartida.cumple_condicion(nodo.get("si", {}))
			id_nodo = str(nodo.get("entonces", "")) if cumple else str(nodo.get("sino", ""))
		else:
			_mostrar_nodo(id_nodo, nodo)
			return
	_mostrar_error("Demasiados saltos seguidos en el guion: revisa si hay un bucle.")


func _mostrar_nodo(id_nodo: String, nodo: Dictionary) -> void:
	_nodo = nodo
	# Solo se guarda la posición en nodos visibles: al cargar, los efectos no se repiten.
	EstadoPartida.nodo_actual = id_nodo
	for id_vocablo in nodo.get("vocabulario", []):
		EstadoPartida.registrar_vocablo(id_vocablo)
	_panel_opciones.hide()
	_caja.show()
	_mostrar_personaje(str(nodo.get("personaje", "")), str(nodo.get("expresion", "")))
	match str(nodo.get("tipo", "dialogo")):
		"dialogo":
			_escribir(str(nodo.get("texto", "")), str(nodo.get("traduccion", "")))
			_siguiente.text = "Continuar"
			_siguiente.show()
			Foco.enfocar_luego(_siguiente)
		"eleccion":
			_escribir(str(nodo.get("texto", "")), str(nodo.get("traduccion", "")))
			_siguiente.hide()
			_crear_opciones(nodo.get("opciones", []))
		"ordenar":
			_escribir(str(nodo.get("texto", "")), str(nodo.get("traduccion", "")))
			_siguiente.hide()
			_minijuego.iniciar(nodo)
		"fin":
			_mostrar_personaje("", "")
			_nombre.text = str(nodo.get("titulo", "Fin del capítulo"))
			_escribir(str(nodo.get("texto", "")) + "\n\n" + _resumen_capitulo(), "")
			_siguiente.text = "Ir al mapa"
			_siguiente.show()
			Foco.enfocar_luego(_siguiente)
		var desconocido:
			_mostrar_error("Tipo de nodo desconocido: «%s»." % desconocido)


func _mostrar_personaje(id_personaje: String, id_expresion: String) -> void:
	var personaje := Contenido.obtener_personaje(id_personaje)
	var nombre := str(personaje.get("nombre", ""))
	_nombre.text = nombre
	if personaje.is_empty() or personaje.get("sin_retrato", false):
		_retrato.hide()
		return
	_retrato.show()
	_color_retrato.color = Color.from_string(str(personaje.get("color", "#2e86ab")), Color(0.18, 0.52, 0.67))
	_inicial.text = nombre.substr(0, 1) if nombre != "" else "?"
	_nombre_retrato.text = nombre
	_expresion.text = Contenido.describir_expresion(id_expresion)


func _escribir(texto: String, traduccion: String) -> void:
	_texto.text = texto
	_traduccion.text = traduccion
	_actualizar_traducciones()
	if _tween_texto:
		_tween_texto.kill()
	_texto.visible_ratio = 0.0
	var duracion := maxf(0.1, texto.length() / VELOCIDAD_TEXTO)
	_tween_texto = create_tween()
	_tween_texto.tween_property(_texto, "visible_ratio", 1.0, duracion)


func _texto_completo() -> bool:
	return _texto.visible_ratio >= 1.0


func _completar_texto() -> void:
	if _tween_texto:
		_tween_texto.kill()
	_texto.visible_ratio = 1.0


func _crear_opciones(opciones: Array) -> void:
	for hijo in _opciones.get_children():
		_opciones.remove_child(hijo)
		hijo.queue_free()
	for opcion in opciones:
		var bloque := VBoxContainer.new()
		bloque.add_theme_constant_override("separation", 2)
		var boton := Button.new()
		boton.text = str(opcion.get("texto", ""))
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.pressed.connect(_elegir.bind(opcion))
		bloque.add_child(boton)
		if opcion.get("traduccion", "") != "":
			var traduccion := Label.new()
			traduccion.text = "    " + str(opcion["traduccion"])
			traduccion.theme_type_variation = &"Traduccion"
			traduccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			traduccion.add_to_group("traducciones_opciones")
			traduccion.visible = Preferencias.mostrar_traducciones
			bloque.add_child(traduccion)
		_opciones.add_child(bloque)
	_panel_opciones.show()
	if _opciones.get_child_count() > 0:
		Foco.enfocar_luego(_opciones.get_child(0).get_child(0))


func _elegir(opcion: Dictionary) -> void:
	_panel_opciones.hide()
	for id_vocablo in opcion.get("vocabulario", []):
		EstadoPartida.registrar_vocablo(id_vocablo)
	EstadoPartida.aplicar_efectos(opcion.get("efectos", {}))
	_ir_a(str(opcion.get("siguiente", "")))


func _al_terminar_minijuego(resultado: Dictionary) -> void:
	EstadoPartida.aplicar_efectos(_nodo.get("efectos", {}))
	if resultado.get("primer_intento", false):
		EstadoPartida.aplicar_efectos(_nodo.get("efectos_primer_intento", {}))
	_ir_a(str(_nodo.get("siguiente", "")))


func _avanzar() -> void:
	if not _texto_completo():
		_completar_texto()
		return
	var tipo := str(_nodo.get("tipo", "dialogo"))
	if tipo == "dialogo":
		_ir_a(str(_nodo.get("siguiente", "")))
	elif tipo == "fin":
		var terminado := _id_capitulo
		mostrar_vacio()
		capitulo_terminado.emit(terminado)


func _al_pulsar_caja(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		if _siguiente.visible:
			_avanzar()
		else:
			_completar_texto()


func _unhandled_input(evento: InputEvent) -> void:
	# Intro o Espacio también avanzan si el foco no está en otro botón.
	if _caja.visible and _siguiente.visible and evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_avanzar()


func _actualizar_traducciones() -> void:
	var mostrar := Preferencias.mostrar_traducciones
	_traduccion.visible = mostrar and _traduccion.text != ""
	for etiqueta in get_tree().get_nodes_in_group("traducciones_opciones"):
		etiqueta.visible = mostrar


## Resumen de consecuencias que se muestra en el cierre provisional.
func _resumen_capitulo() -> String:
	var lineas: PackedStringArray = ["[b]Consecuencias de este viaje[/b]"]
	for id_personaje in _capitulo.get("pasajeros", []):
		var valor := EstadoPartida.obtener_vinculo(id_personaje)
		lineas.append("• Vínculo con %s: %d/%d (%s)" % [Contenido.nombre_personaje(id_personaje), valor, EstadoPartida.VINCULO_MAXIMO, EstadoPartida.nombre_nivel_vinculo(valor)])
		for id_recuerdo in Contenido.recuerdos:
			var recuerdo: Dictionary = Contenido.recuerdos[id_recuerdo]
			if recuerdo.get("personaje", "") == id_personaje:
				var estado := "desbloqueado" if EstadoPartida.tiene_recuerdo(id_recuerdo) else "bloqueado"
				var titulo := str(recuerdo.get("titulo", "")) if EstadoPartida.tiene_recuerdo(id_recuerdo) else "???"
				lineas.append("• Recuerdo «%s»: %s" % [titulo, estado])
	lineas.append("• Palabras en el cuaderno: %d" % EstadoPartida.vocabulario.size())
	return "\n".join(lineas)


func _mostrar_error(mensaje: String) -> void:
	push_error("Reproductor: " + mensaje)
	_caja.show()
	_panel_opciones.hide()
	_nombre.text = "Error en el guion"
	_texto.text = mensaje
	_texto.visible_ratio = 1.0
	_traduccion.text = ""
	_siguiente.hide()
