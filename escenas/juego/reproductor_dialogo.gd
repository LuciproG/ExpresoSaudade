extends Control
## Reproductor de capítulos de novela visual.
##
## Recorre los nodos de un capítulo en JSON: diálogos, elecciones, minijuegos (ordenar y los
## de estilo arcade: atrapar, disparar, clasificar, memoria), efectos, condiciones y fin. Cualquier nodo puede cambiar el «fondo» o el «paisaje» (la vista
## tras los vitrales); el cambio se queda hasta que otro nodo lo cambie. Un «sonido» suena una vez al llegar al nodo. La lógica es genérica:
## para cambiar la historia solo hay que editar los archivos de res://contenido/capitulos/.

signal capitulo_terminado(id_capitulo: String)
## Pide mostrar otro fondo o paisaje (ver Escenario). «instantaneo» = sin fundido;
## «por_negro» = fundido a negro y vuelta (el nodo lleva "transicion": "negro").
## «rotulo» = líneas que se muestran centradas durante el negro ("rotulo" en el nodo).
## Cada línea es un texto o {"texto": ..., "luego": ...} (la línea cambia tras un rato).
signal escena_cambiada(id_fondo: String, id_paisaje: String, instantaneo: bool, por_negro: bool, rotulo: Array)

## Límite de nodos automáticos seguidos (efecto/condición) para detectar bucles en el guion.
const MAXIMO_SALTOS := 100

var _capitulo: Dictionary = {}
var _id_capitulo := ""
var _nodo: Dictionary = {}
var _id_nodo := ""
var _tween_texto: Tween

## Dónde se dibuja el personaje (anclas izquierda, arriba, derecha, abajo). Lo elige "retrato" en el nodo.
## Estilo novela visual: de pie, sin marco, sobre el fondo; la caja de diálogo le tapa la parte baja.
## Los recuadros tienen proporción 3:4 (la de los PNG) en la pantalla de 1280 x 720.
const POSICION_RETRATO_NORMAL := "izquierda"
const POSICIONES_RETRATO := {
	"izquierda": [0.03, 0.09, 0.41, 1.0],
	"derecha": [0.52, -0.03, 1.0, 1.12],
}
## Valores válidos de "retrato" en un nodo (Contenido los usa para validar los capítulos).
const POSICIONES_RETRATO_VALIDAS := ["izquierda", "derecha", "oculto"]

## Verdadero mientras se retoma un nodo al empezar o cargar (no se repiten fundidos sin cambio de escena).
var _cargando := false

@onready var _mensaje_vacio: Label = %MensajeVacio
@onready var _retrato: Control = %Retrato
@onready var _color_retrato: ColorRect = %ColorRetrato
@onready var _imagen_retrato: TextureRect = %ImagenRetrato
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
@onready var _arcade = %Arcade


func _ready() -> void:
	_siguiente.pressed.connect(_avanzar)
	# Avanzar ya suena con «avance»; sin el clic genérico de los botones.
	_siguiente.set_meta(Sonidos.SIN_CLIC, true)
	_caja.gui_input.connect(_al_pulsar_caja)
	_minijuego.terminado.connect(_al_terminar_minijuego)
	_minijuego.estado_cambiado.connect(_al_cambiar_minijuego)
	_arcade.terminado.connect(_al_terminar_minijuego)
	_arcade.estado_cambiado.connect(_al_cambiar_minijuego)
	Preferencias.preferencias_cambiadas.connect(_actualizar_traducciones)
	mostrar_vacio()


## Estado sin capítulo: el tren espera en el mapa.
func mostrar_vacio() -> void:
	_capitulo = {}
	_id_capitulo = ""
	_mensaje_vacio.show()
	escena_cambiada.emit(Contenido.fondo_por_defecto, Contenido.paisaje_por_defecto, false, false, [])
	_retrato.hide()
	_caja.hide()
	_panel_opciones.hide()
	_minijuego.hide()
	_arcade.hide()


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
	# Al empezar se usa la escena inicial del capítulo; al cargar, la que había al guardar.
	if EstadoPartida.fondo_actual == "":
		EstadoPartida.fondo_actual = Contenido.fondo_inicial_de_capitulo(id_capitulo)
	if EstadoPartida.paisaje_actual == "":
		EstadoPartida.paisaje_actual = Contenido.paisaje_inicial_de_capitulo(id_capitulo)
	escena_cambiada.emit(EstadoPartida.fondo_actual, EstadoPartida.paisaje_actual, true, false, [])
	_cargando = true
	_ir_a(id_nodo)
	_cargando = false


func _ir_a(id_nodo: String) -> void:
	var nodos: Dictionary = _capitulo.get("nodos", {})
	# Los nodos de efecto y condición se resuelven al instante, sin mostrarse.
	for _salto in MAXIMO_SALTOS:
		if not nodos.has(id_nodo):
			_mostrar_error("El guion no tiene el nodo «%s»." % id_nodo)
			return
		var nodo: Dictionary = nodos[id_nodo]
		_aplicar_escena(nodo)
		# «sonido»: efecto de audio/sfx/ al llegar al nodo (no se repite al cargar).
		if nodo.has("sonido") and not _cargando:
			Sonidos.reproducir(str(nodo["sonido"]))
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


## Si el nodo indica «fondo» o «paisaje», cambia la escena (con fundido) y lo recuerda la partida.
## Con "transicion": "negro", el cambio pasa por negro (fade out / fade in). Un nodo puede
## pedir el fundido a negro sin cambiar de fondo (por ejemplo, al entrar en un minijuego);
## al cargar una partida en ese nodo no se repite.
func _aplicar_escena(nodo: Dictionary) -> void:
	var fondo := str(nodo.get("fondo", EstadoPartida.fondo_actual))
	var paisaje := str(nodo.get("paisaje", EstadoPartida.paisaje_actual))
	var por_negro := str(nodo.get("transicion", "")) == "negro"
	var rotulo: Array = _rotulo_de(nodo) if por_negro else []
	if fondo == EstadoPartida.fondo_actual and paisaje == EstadoPartida.paisaje_actual:
		if por_negro and not _cargando:
			escena_cambiada.emit(fondo, paisaje, false, true, rotulo)
		return
	EstadoPartida.fondo_actual = fondo
	EstadoPartida.paisaje_actual = paisaje
	escena_cambiada.emit(fondo, paisaje, false, por_negro, rotulo)


## Líneas del "rotulo" del nodo (se ven en el negro). «{estacion}» = nombre de la parada actual.
func _rotulo_de(nodo: Dictionary) -> Array:
	var lineas: Array = []
	var estacion := str(Contenido.estacion_de_capitulo(_id_capitulo).get("nombre", _capitulo.get("titulo", "")))
	for linea in nodo.get("rotulo", []):
		if linea is Dictionary:
			var copia := {"texto": str(linea.get("texto", "")).replace("{estacion}", estacion)}
			if linea.has("luego"):
				copia["luego"] = str(linea["luego"]).replace("{estacion}", estacion)
			lineas.append(copia)
		else:
			lineas.append(str(linea).replace("{estacion}", estacion))
	return lineas


func _mostrar_nodo(id_nodo: String, nodo: Dictionary) -> void:
	_nodo = nodo
	_id_nodo = id_nodo
	# Solo se guarda la posición en nodos visibles: al cargar, los efectos no se repiten.
	EstadoPartida.nodo_actual = id_nodo
	# Al volver a mostrar el mismo nodo tras cargar, su vocabulario no se cuenta otra vez
	# y tampoco se repite en el historial.
	if EstadoPartida.nodo_registrado != id_nodo:
		EstadoPartida.nodo_registrado = id_nodo
		for id_vocablo in nodo.get("vocabulario", []):
			EstadoPartida.registrar_vocablo(id_vocablo)
		_registrar_en_historial(nodo)
	if str(EstadoPartida.estado_minijuego.get("nodo", "")) != id_nodo:
		EstadoPartida.estado_minijuego.clear()
	_panel_opciones.hide()
	_caja.show()
	_mostrar_personaje(str(nodo.get("personaje", "")), str(nodo.get("expresion", "")))
	_colocar_retrato(str(nodo.get("retrato", POSICION_RETRATO_NORMAL)))
	# Autoguardado en cada decisión, minijuego y final (no al retomar justo después de cargar).
	if str(nodo.get("tipo", "dialogo")) != "dialogo" and not _cargando:
		Guardado.autoguardar()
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
			_minijuego.iniciar(nodo, EstadoPartida.estado_minijuego)
		"atrapar", "disparar", "clasificar", "memoria":
			_escribir(str(nodo.get("texto", "")), str(nodo.get("traduccion", "")))
			_siguiente.hide()
			_arcade.iniciar(nodo, EstadoPartida.estado_minijuego)
		"fin":
			_mostrar_personaje("", "")
			_nombre.text = str(nodo.get("titulo", "Fin del capítulo"))
			_nombre.show()
			_escribir(str(nodo.get("texto", "")), "")
			_siguiente.text = "Ver resumen"
			_siguiente.show()
			Foco.enfocar_luego(_siguiente)
		var desconocido:
			_mostrar_error("Tipo de nodo desconocido: «%s»." % desconocido)


## Copia en el historial lo que muestra un nodo: quién habla (o narración), texto y traducción.
func _registrar_en_historial(nodo: Dictionary) -> void:
	var texto := str(nodo.get("texto", ""))
	if str(nodo.get("tipo", "dialogo")) == "fin":
		EstadoPartida.registrar_en_historial("fin", "", str(nodo.get("titulo", "Fin del capítulo")), texto)
		return
	if texto == "":
		return
	var id_personaje := str(nodo.get("personaje", ""))
	EstadoPartida.registrar_en_historial("linea", id_personaje, Contenido.nombre_personaje(id_personaje), texto, str(nodo.get("traduccion", "")))


func _mostrar_personaje(id_personaje: String, id_expresion: String) -> void:
	var personaje := Contenido.obtener_personaje(id_personaje)
	var nombre := str(personaje.get("nombre", ""))
	_nombre.text = nombre
	_nombre.visible = nombre != ""
	if personaje.is_empty() or personaje.get("sin_retrato", false):
		_retrato.hide()
		return
	_retrato.show()
	# Retrato de art/retratos/ (<personaje>_<expresión>.png o <personaje>.png). Si no hay
	# PNG, se muestra un recuadro del «color» del personaje con su inicial.
	var imagen := Arte.retrato(id_personaje, id_expresion)
	_imagen_retrato.texture = imagen
	_imagen_retrato.visible = imagen != null
	_color_retrato.visible = imagen == null
	_color_retrato.color = Color.from_string(str(personaje.get("color", "#2e86ab")), Color(0.18, 0.52, 0.67))
	_inicial.text = nombre.substr(0, 1) if nombre != "" else "?"
	_nombre_retrato.text = nombre
	_expresion.text = Contenido.describir_expresion(id_expresion)


## Coloca el retrato según el "retrato" del nodo: "izquierda" (normal), "derecha" (más grande,
## como alguien de pie que te mira desde arriba) u "oculto" (p. ej. si sale en el fondo, en la TV).
func _colocar_retrato(posicion: String) -> void:
	if posicion == "oculto":
		_retrato.hide()
		return
	var anclas: Array = POSICIONES_RETRATO.get(posicion, POSICIONES_RETRATO[POSICION_RETRATO_NORMAL])
	_retrato.anchor_left = anclas[0]
	_retrato.anchor_top = anclas[1]
	_retrato.anchor_right = anclas[2]
	_retrato.anchor_bottom = anclas[3]
	_retrato.offset_left = 0
	_retrato.offset_top = 0
	_retrato.offset_right = 0
	_retrato.offset_bottom = 0


func _escribir(texto: String, traduccion: String) -> void:
	_texto.text = texto
	_traduccion.text = traduccion
	if _tween_texto:
		_tween_texto.kill()
	# Velocidad elegida en Ajustes (Preferencias.velocidad_texto); 0 = el texto aparece entero.
	var velocidad := Preferencias.velocidad_texto()
	if velocidad <= 0.0:
		_completar_texto()
		return
	_texto.visible_ratio = 0.0
	_actualizar_traducciones()
	var duracion := maxf(0.1, texto.length() / velocidad)
	_tween_texto = create_tween()
	_tween_texto.tween_property(_texto, "visible_ratio", 1.0, duracion)
	# La traducción aparece cuando el portugués termina de escribirse.
	_tween_texto.tween_callback(_actualizar_traducciones)


func _texto_completo() -> bool:
	return _texto.visible_ratio >= 1.0


func _completar_texto() -> void:
	if _tween_texto:
		_tween_texto.kill()
	_texto.visible_ratio = 1.0
	_actualizar_traducciones()


func _crear_opciones(opciones: Array) -> void:
	for hijo in _opciones.get_children():
		_opciones.remove_child(hijo)
		hijo.queue_free()
	for i in opciones.size():
		var opcion: Dictionary = opciones[i]
		var bloque := VBoxContainer.new()
		bloque.add_theme_constant_override("separation", 2)
		var boton := Button.new()
		# El número indica la tecla que la elige (1 a 9).
		boton.text = ("%d. " % (i + 1) if i < 9 else "") + str(opcion.get("texto", ""))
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
	EstadoPartida.registrar_en_historial("opcion", "", "", str(opcion.get("texto", "")), str(opcion.get("traduccion", "")))
	for id_vocablo in opcion.get("vocabulario", []):
		EstadoPartida.registrar_vocablo(id_vocablo)
	EstadoPartida.aplicar_efectos(opcion.get("efectos", {}))
	_ir_a(str(opcion.get("siguiente", "")))


## Detiene el minijuego arcade mientras hay un panel abierto encima (cuaderno, vínculos...).
func pausar_minijuego(pausa: bool) -> void:
	_arcade.pausar(pausa)


## Indica si hay un minijuego abierto (sirve para la prueba de humo y las capturas).
func minijuego_abierto() -> bool:
	return _minijuego.visible or _arcade.visible


## Atajo del panel de desarrollo (F12): cierra el minijuego abierto como si se hubiera
## terminado con «resultado» (ver nivel_resultado).
func forzar_fin_minijuego(resultado: Dictionary) -> void:
	if not minijuego_abierto():
		return
	_minijuego.hide()
	_arcade.hide()
	_arcade.pausar(true)
	_al_terminar_minijuego(resultado)


func _al_cambiar_minijuego(estado: Dictionary) -> void:
	EstadoPartida.estado_minijuego = estado.duplicate(true)
	EstadoPartida.estado_minijuego["nodo"] = _id_nodo


func _al_terminar_minijuego(resultado: Dictionary) -> void:
	EstadoPartida.estado_minijuego.clear()
	EstadoPartida.aplicar_efectos(_nodo.get("efectos", {}))
	if resultado.get("primer_intento", false):
		EstadoPartida.aplicar_efectos(_nodo.get("efectos_primer_intento", {}))
	var segun_resultado: Dictionary = _nodo.get("efectos_segun_resultado", {})
	EstadoPartida.aplicar_efectos(segun_resultado.get(nivel_resultado(resultado), {}))
	_ir_a(str(_nodo.get("siguiente", "")))


## Nivel de un minijuego terminado: «excelente» (sin errores, pistas ni ayuda),
## «con_ayuda» (Carlos lo terminó o se vio la solución) o «bien» (todo lo demás).
static func nivel_resultado(resultado: Dictionary) -> String:
	if resultado.get("ayuda_usada", false) or resultado.get("solucion_vista", false):
		return "con_ayuda"
	if resultado.get("primer_intento", false):
		return "excelente"
	return "bien"


func _avanzar() -> void:
	# Sin capítulo (p. ej. un segundo «Ver resumen» tras cerrar) no hay nada que avanzar:
	# repetirlo cerraría el capítulo otra vez y el cierre se quedaría sin capítulo que repetir.
	if _capitulo.is_empty():
		return
	if not _texto_completo():
		_completar_texto()
		return
	var tipo := str(_nodo.get("tipo", "dialogo"))
	Sonidos.reproducir("avance")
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
	# Las teclas 1 a 9 eligen la opción con ese número.
	if _panel_opciones.visible and evento is InputEventKey and evento.pressed and not evento.echo:
		var indice: int = evento.keycode - KEY_1
		if evento.keycode >= KEY_KP_1 and evento.keycode <= KEY_KP_9:
			indice = evento.keycode - KEY_KP_1
		if indice >= 0 and indice < mini(9, _opciones.get_child_count()):
			get_viewport().set_input_as_handled()
			_opciones.get_child(indice).get_child(0).pressed.emit()
			return
	# Intro o Espacio también avanzan si el foco no está en otro botón.
	if _caja.visible and _siguiente.visible and evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_avanzar()


func _actualizar_traducciones() -> void:
	var mostrar := Preferencias.mostrar_traducciones
	_traduccion.visible = mostrar and _traduccion.text != "" and _texto_completo()
	for etiqueta in get_tree().get_nodes_in_group("traducciones_opciones"):
		etiqueta.visible = mostrar


func _mostrar_error(mensaje: String) -> void:
	push_error("Reproductor: " + mensaje)
	_caja.show()
	_panel_opciones.hide()
	_nombre.text = "Error en el guion"
	_nombre.show()
	_texto.text = mensaje
	_texto.visible_ratio = 1.0
	_traduccion.text = ""
	_siguiente.hide()
