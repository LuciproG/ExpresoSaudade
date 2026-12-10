extends Control
## Marco común de los minijuegos de estilo arcade (atrapar, disparar, clasificar, memoria).
##
## Muestra el título, la consigna, la arena de juego y los botones. El modo de juego concreto
## se crea según el «tipo» del nodo. Los errores nunca castigan: el pasajero reacciona, hay una
## pista y, tras varios errores, el juego va más despacio y Carlos ofrece terminarlo por ti.

signal terminado(resultado: Dictionary)
## Se emite cuando cambian los contadores, para poder guardarlos y retomarlos.
signal estado_cambiado(estado: Dictionary)

## Errores tras los que el juego se vuelve más lento y aparece la ayuda de Carlos.
const ERRORES_PARA_AYUDA := 3
const VELOCIDAD_TRANQUILA := 0.6
const MODOS := {
	"atrapar": preload("res://escenas/juego/minijuegos/modo_atrapar.gd"),
	"disparar": preload("res://escenas/juego/minijuegos/modo_disparar.gd"),
	"clasificar": preload("res://escenas/juego/minijuegos/modo_clasificar.gd"),
	"memoria": preload("res://escenas/juego/minijuegos/modo_memoria.gd"),
}

var _datos: Dictionary = {}
var _modo: ModoArcade
var _errores := 0
var _pistas_usadas := 0
var _ayuda_usada := false
var _resuelto := false
var _jugando := false
var _pausado := false
var _indice_reaccion := 0

@onready var _titulo: Label = %Titulo
@onready var _consigna: Label = %Consigna
@onready var _significado: Label = %Significado
@onready var _arena: Control = %Arena
@onready var _controles: Label = %Controles
@onready var _progreso: Label = %Progreso
@onready var _reaccion: Label = %Reaccion
@onready var _reaccion_traduccion: Label = %ReaccionTraduccion
@onready var _pista: Label = %Pista
@onready var _boton_empezar: Button = %Empezar
@onready var _boton_pista: Button = %PedirPista
@onready var _boton_ayuda: Button = %Ayuda
@onready var _boton_continuar: Button = %Continuar


func _ready() -> void:
	_boton_empezar.pressed.connect(_empezar)
	_boton_pista.pressed.connect(_pedir_pista)
	_boton_ayuda.pressed.connect(_ayudar)
	_boton_continuar.pressed.connect(_continuar)
	Preferencias.preferencias_cambiadas.connect(_actualizar_traducciones)
	_arena.resized.connect(_ajustar_modo)


static func es_tipo_arcade(tipo: String) -> bool:
	return MODOS.has(tipo)


## Problemas de contenido de un nodo arcade (los usa Contenido.validar_capitulo).
static func validar_nodo(nodo: Dictionary) -> PackedStringArray:
	var tipo := str(nodo.get("tipo", ""))
	if not MODOS.has(tipo):
		return PackedStringArray(["tipo de minijuego desconocido «%s»" % tipo])
	return MODOS[tipo].validar(nodo)


## Prepara el minijuego con los datos del nodo. Con un estado guardado (ver obtener_estado)
## se conservan los errores, pistas y ayuda, y la ronda vuelve a empezar.
func iniciar(datos: Dictionary, estado_guardado: Dictionary = {}) -> void:
	_datos = datos
	_errores = int(estado_guardado.get("errores", 0))
	_pistas_usadas = int(estado_guardado.get("pistas_usadas", 0))
	_ayuda_usada = bool(estado_guardado.get("ayuda_usada", false))
	_indice_reaccion = int(estado_guardado.get("indice_reaccion", 0))
	_resuelto = false
	_jugando = false
	_pausado = false
	if _modo:
		_arena.remove_child(_modo)
		_modo.queue_free()
		_modo = null
	var tipo := str(datos.get("tipo", ""))
	if not MODOS.has(tipo):
		push_error("Minijuego arcade: tipo desconocido «%s»." % tipo)
		return
	_modo = MODOS[tipo].new()
	_modo.configurar(datos)
	_arena.add_child(_modo)
	_ajustar_modo()
	_modo.acierto.connect(_al_acertar)
	_modo.fallo.connect(_al_fallar)
	_modo.completado.connect(_al_completar)
	_modo.progreso_cambiado.connect(_al_cambiar_progreso)
	_modo.velocidad = VELOCIDAD_TRANQUILA if _errores >= ERRORES_PARA_AYUDA else 1.0

	_titulo.text = str(datos.get("titulo", "Minijuego"))
	_consigna.text = str(datos.get("consigna", ""))
	var traduccion := str(datos.get("traduccion", ""))
	_significado.text = "Significado: " + traduccion if traduccion != "" else ""
	_controles.text = _modo.texto_controles()
	_progreso.text = ""
	_mostrar_reaccion({}, "")
	if _errores > 0 or _pistas_usadas > 0:
		_pista.text = "La ronda vuelve a empezar desde el principio."
	_poner_estado_botones()
	_actualizar_traducciones()
	show()
	Foco.enfocar_luego(_boton_empezar)


## Contadores actuales, listos para guardarse en JSON.
func obtener_estado() -> Dictionary:
	return {
		"errores": _errores,
		"pistas_usadas": _pistas_usadas,
		"ayuda_usada": _ayuda_usada,
		"indice_reaccion": _indice_reaccion,
	}


## Detiene el juego mientras hay un panel abierto encima (cuaderno, vínculos, mapa).
func pausar(pausa: bool) -> void:
	_pausado = pausa
	if _modo:
		_modo.activo = _jugando and not _pausado


func _empezar() -> void:
	if not _modo:
		return
	_jugando = true
	_ajustar_modo()
	_modo.reiniciar()
	_modo.activo = not _pausado
	_mostrar_reaccion({}, "")
	_poner_estado_botones()
	# Sin foco en los botones, Espacio y las flechas van al juego.
	get_viewport().gui_release_focus()


## El modo ocupa toda la arena (también si se creó mientras el minijuego estaba oculto).
## Antes de empezar, se prepara una vista previa quieta de la ronda.
func _ajustar_modo() -> void:
	if not _modo:
		return
	_modo.position = Vector2.ZERO
	_modo.size = _arena.size
	if not _jugando and not _resuelto and _arena.size.x > 0.0:
		_modo.reiniciar()


func _input(evento: InputEvent) -> void:
	if not visible or not _jugando or _pausado or _resuelto or not _modo:
		return
	if evento.is_action_pressed("ui_accept") or evento.is_action_pressed("ui_down"):
		_modo.accion()
		get_viewport().set_input_as_handled()
	elif evento.is_action_pressed("ui_left"):
		_modo.direccion_pulsada(-1)
		get_viewport().set_input_as_handled()
	elif evento.is_action_pressed("ui_right"):
		_modo.direccion_pulsada(1)
		get_viewport().set_input_as_handled()
	elif evento.is_action("ui_left") or evento.is_action("ui_right") or evento.is_action("ui_up"):
		# Se consumen para que el foco no salte entre botones mientras se juega.
		get_viewport().set_input_as_handled()


func _al_cambiar_progreso(texto: String) -> void:
	_progreso.text = texto


func _al_acertar(objeto: Dictionary) -> void:
	Sonidos.reproducir("acierto")
	var reaccion: Dictionary = objeto.get("reaccion", {})
	var nota := str(objeto.get("nota", ""))
	if nota == "" and str(objeto.get("traduccion", "")) != "":
		nota = "«%s» = %s" % [objeto.get("texto", ""), objeto["traduccion"]]
	_mostrar_reaccion(reaccion, nota)


func _al_fallar(objeto: Dictionary) -> void:
	Sonidos.reproducir("error")
	_errores += 1
	var reaccion: Dictionary = objeto.get("reaccion", {})
	if reaccion.is_empty():
		var reacciones: Array = _datos.get("reacciones_error", [])
		if not reacciones.is_empty():
			reaccion = reacciones[_indice_reaccion % reacciones.size()]
			_indice_reaccion += 1
	var pista := str(objeto.get("pista", ""))
	if _errores == ERRORES_PARA_AYUDA:
		_modo.velocidad = VELOCIDAD_TRANQUILA
		pista += "\nCarlos baja la velocidad del tren. Si quieres, puede ayudarte a terminar."
	_mostrar_reaccion(reaccion, pista)
	_poner_estado_botones()
	estado_cambiado.emit(obtener_estado())


func _pedir_pista() -> void:
	if not _modo or _resuelto:
		return
	_pistas_usadas += 1
	var texto := _modo.pedir_pista()
	var pistas: Array = _datos.get("pistas", [])
	if texto == "" and not pistas.is_empty():
		texto = str(pistas[(_pistas_usadas - 1) % pistas.size()])
	_pista.text = "Pista: " + texto if texto != "" else ""
	_actualizar_traducciones()
	estado_cambiado.emit(obtener_estado())
	get_viewport().gui_release_focus()


## Carlos termina el ejercicio por ti. No hay castigo, solo se pierde la bonificación.
func _ayudar() -> void:
	if not _modo or _resuelto:
		return
	_ayuda_usada = true
	_jugando = true
	_modo.completar_con_ayuda()


func _al_completar() -> void:
	Sonidos.reproducir("completado")
	_resuelto = true
	_jugando = false
	estado_cambiado.emit(obtener_estado())
	var reaccion: Dictionary = _datos.get("reaccion_exito", {})
	if _ayuda_usada:
		reaccion = _datos.get("reaccion_con_ayuda", reaccion)
	var nota := str(_datos.get("nota_final", ""))
	_mostrar_reaccion(reaccion, nota)
	_poner_estado_botones()
	Foco.enfocar_luego(_boton_continuar)


func _continuar() -> void:
	hide()
	if _modo:
		_modo.activo = false
	terminado.emit({
		"primer_intento": _errores == 0 and _pistas_usadas == 0 and not _ayuda_usada,
		"errores": _errores,
		"pistas_usadas": _pistas_usadas,
		"ayuda_usada": _ayuda_usada,
	})


## Muestra la reacción del personaje ({"personaje", "expresion", "texto", "traduccion"}) y una pista.
func _mostrar_reaccion(reaccion: Dictionary, pista: String) -> void:
	if reaccion.is_empty():
		_reaccion.text = ""
		_reaccion_traduccion.text = ""
	else:
		var nombre := Contenido.nombre_personaje(str(reaccion.get("personaje", "")))
		var gesto := Contenido.describir_expresion(str(reaccion.get("expresion", "")))
		var prefijo := nombre
		if gesto != "":
			prefijo += " (%s)" % gesto
		_reaccion.text = "%s: «%s»" % [prefijo, reaccion.get("texto", "")] if prefijo != "" else str(reaccion.get("texto", ""))
		_reaccion_traduccion.text = str(reaccion.get("traduccion", ""))
	_pista.text = pista
	_actualizar_traducciones()


func _poner_estado_botones() -> void:
	_boton_empezar.visible = not _jugando and not _resuelto
	_boton_pista.visible = _jugando and not _resuelto
	_boton_ayuda.visible = _jugando and not _resuelto and _errores >= ERRORES_PARA_AYUDA
	_boton_continuar.visible = _resuelto
	_controles.visible = not _resuelto


func _actualizar_traducciones() -> void:
	_significado.visible = Preferencias.mostrar_traducciones and _significado.text != ""
	_reaccion_traduccion.visible = Preferencias.mostrar_traducciones and _reaccion_traduccion.text != ""
