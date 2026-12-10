class_name ModoMemoria
extends ModoArcade
## «Memoria»: cartas boca abajo que esconden parejas (por ejemplo, un verbo en presente y
## su pasado). Al empezar se ven todas unos segundos; luego se dan la vuelta y hay que
## encontrar las parejas levantando dos cartas. Fallar al azar no cuenta como error: solo
## cuenta si la pareja correcta ya se había visto (había que recordarla).
##
## Datos del nodo: «parejas» (lista de {"a", "b", "nota"}; de 2 a 8). Al acertar se
## muestra la «nota» (o «a → b»).

const MAXIMO_PAREJAS := 8
## Segundos que se ven todas las cartas al empezar (más en el modo tranquilo).
const TIEMPO_VISTA_PREVIA := 3.0
## Segundos que quedan a la vista dos cartas que no son pareja.
const TIEMPO_FALLO := 0.9
const SEPARACION := 8.0

## Cartas: {"texto", "pareja" (índice en «parejas»), "encontrada": bool}.
var _cartas: Array = []
var _cursor := 0
## Índices de las cartas levantadas en este turno (0, 1 o 2).
var _levantadas: Array = []
## Índices de las cartas que el jugador ya vio alguna vez (después de la vista previa).
var _vistas: Array = []
var _vista_previa := 0.0
var _espera_fallo := 0.0
var _resaltadas: Array = []
var _destello_error := 0.0
var _encontradas := 0


func reiniciar() -> void:
	super.reiniciar()
	_cartas.clear()
	var parejas := _parejas()
	for i in parejas.size():
		_cartas.append({"texto": str(parejas[i].get("a", "")), "pareja": i, "encontrada": false})
		_cartas.append({"texto": str(parejas[i].get("b", "")), "pareja": i, "encontrada": false})
	_cartas.shuffle()
	_cursor = 0
	_levantadas.clear()
	_vistas.clear()
	_resaltadas.clear()
	_encontradas = 0
	_espera_fallo = 0.0
	_vista_previa = TIEMPO_VISTA_PREVIA
	_avisar_progreso()


func texto_controles() -> String:
	return "← → o ratón: elegir carta · Espacio o clic: darle la vuelta"


func _parejas() -> Array:
	return datos.get("parejas", [])


func _columnas() -> int:
	return clampi(ceili(sqrt(float(_cartas.size()) * 1.6)), 2, 6)


func _filas() -> int:
	return ceili(float(_cartas.size()) / _columnas())


func _rect_carta(indice: int) -> Rect2:
	var columnas := _columnas()
	var ancho := (size.x - SEPARACION * (columnas + 1)) / columnas
	var alto := minf(_alto_ficha() * 1.6, (size.y - SEPARACION * (_filas() + 1)) / maxf(1.0, _filas()))
	var alto_total := _filas() * alto + (_filas() - 1) * SEPARACION
	var arriba := (size.y - alto_total) / 2.0
	var columna := indice % columnas
	var fila := indice / columnas
	return Rect2(SEPARACION + columna * (ancho + SEPARACION), arriba + fila * (alto + SEPARACION), ancho, alto)


func _process(delta: float) -> void:
	if _destello_error > 0.0:
		_destello_error = maxf(0.0, _destello_error - delta)
		queue_redraw()
	if not activo or terminado:
		return
	if _vista_previa > 0.0:
		# En el modo tranquilo (velocidad < 1) la vista previa dura más.
		_vista_previa = maxf(0.0, _vista_previa - delta * velocidad)
		queue_redraw()
		return
	if _espera_fallo > 0.0:
		_espera_fallo = maxf(0.0, _espera_fallo - delta * velocidad)
		if _espera_fallo == 0.0:
			_levantadas.clear()
		queue_redraw()


func _boca_arriba(indice: int) -> bool:
	# Antes de pulsar «Empezar» se ven boca abajo: al empezar se barajan y se muestran.
	return (_vista_previa > 0.0 and activo) or terminado or _cartas[indice]["encontrada"] or indice in _levantadas


func direccion_pulsada(direccion: int) -> void:
	if not activo or terminado or _cartas.is_empty():
		return
	_cursor = posmod(_cursor + direccion, _cartas.size())
	queue_redraw()


func accion() -> void:
	levantar(_cursor)


## Da la vuelta a una carta (con el teclado o el ratón).
func levantar(indice: int) -> void:
	if not activo or terminado or _vista_previa > 0.0 or indice < 0 or indice >= _cartas.size():
		return
	if _espera_fallo > 0.0:
		# Levantar otra carta mientras se ven las dos falladas las vuelve a tapar al instante.
		_espera_fallo = 0.0
		_levantadas.clear()
	if _cartas[indice]["encontrada"] or indice in _levantadas:
		return
	_cursor = indice
	_resaltadas.clear()
	_levantadas.append(indice)
	Sonidos.reproducir("carta")
	queue_redraw()
	if _levantadas.size() < 2:
		_marcar_vista(indice)
		return
	var primera: int = _levantadas[0]
	var segunda: int = _levantadas[1]
	var pareja: int = _cartas[primera]["pareja"]
	if _cartas[segunda]["pareja"] == pareja:
		_cartas[primera]["encontrada"] = true
		_cartas[segunda]["encontrada"] = true
		_levantadas.clear()
		_encontradas += 1
		var datos_pareja: Dictionary = _parejas()[pareja]
		var nota := str(datos_pareja.get("nota", ""))
		if nota == "":
			nota = "%s → %s" % [datos_pareja.get("a", ""), datos_pareja.get("b", "")]
		acierto.emit({"texto": _cartas[primera]["texto"], "nota": nota, "reaccion": datos_pareja.get("reaccion", {})})
		_avisar_progreso()
		if _encontradas >= _parejas().size():
			_terminar()
		_marcar_vista(segunda)
		return
	# No son pareja. Solo es un error si la pareja de la primera carta ya se había visto.
	var companera := _companera(primera)
	var habia_que_recordar := companera in _vistas and companera != segunda
	_marcar_vista(segunda)
	_espera_fallo = TIEMPO_FALLO
	if habia_que_recordar:
		_destello_error = 0.45
		var datos_pareja: Dictionary = _parejas()[pareja]
		fallo.emit({
			"texto": _cartas[segunda]["texto"],
			"pista": str(datos_pareja.get("pista", "La pareja de «%s» ya había salido: «%s»." % [_cartas[primera]["texto"], _cartas[companera]["texto"]])),
		})


func _companera(indice: int) -> int:
	for i in _cartas.size():
		if i != indice and _cartas[i]["pareja"] == _cartas[indice]["pareja"]:
			return i
	return -1


func _carta_en(posicion: Vector2) -> int:
	for i in _cartas.size():
		if _rect_carta(i).has_point(posicion):
			return i
	return -1


func _gui_input(evento: InputEvent) -> void:
	if not activo:
		return
	if evento is InputEventMouseMotion:
		var indice := _carta_en(evento.position)
		if indice >= 0 and indice != _cursor:
			_cursor = indice
			queue_redraw()
	elif evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		var indice := _carta_en(evento.position)
		if indice >= 0:
			levantar(indice)
		accept_event()


func _avisar_progreso() -> void:
	progreso_cambiado.emit("Parejas: %d de %d" % [_encontradas, _parejas().size()])


func pedir_pista() -> String:
	if _vista_previa > 0.0:
		return "Fíjate bien ahora: en un momento las cartas se dan la vuelta."
	for i in _cartas.size():
		if not _cartas[i]["encontrada"]:
			_resaltadas = [i, _companera(i)]
			queue_redraw()
			var datos_pareja: Dictionary = _parejas()[_cartas[i]["pareja"]]
			return "«%s» va con «%s». Sus cartas tienen el borde verde." % [datos_pareja.get("a", ""), datos_pareja.get("b", "")]
	return ""


func completar_con_ayuda() -> void:
	for carta in _cartas:
		carta["encontrada"] = true
	_levantadas.clear()
	_encontradas = _parejas().size()
	_avisar_progreso()
	_terminar()


static func validar(nodo: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	var parejas: Array = nodo.get("parejas", [])
	if parejas.size() < 2 or parejas.size() > MAXIMO_PAREJAS:
		problemas.append("necesita entre 2 y %d «parejas»" % MAXIMO_PAREJAS)
	for pareja in parejas:
		if str(pareja.get("a", "")) == "" or str(pareja.get("b", "")) == "":
			problemas.append("cada pareja necesita «a» y «b»")
			break
	return problemas


func _draw() -> void:
	for i in _cartas.size():
		var rect := _rect_carta(i)
		var carta: Dictionary = _cartas[i]
		var borde := Color(0, 0, 0, 0)
		if i in _resaltadas:
			borde = COLOR_RESALTE
		elif i == _cursor and activo and not terminado:
			borde = COLOR_JUGADOR
		if i in _levantadas and _espera_fallo > 0.0 and _destello_error > 0.0:
			borde = COLOR_ERROR
		if _boca_arriba(i):
			_dibujar_ficha(rect, str(carta["texto"]), carta["encontrada"] and not terminado, borde)
		else:
			# Dorso: carril de art/minijuegos con un signo de interrogación.
			var caja: StyleBox = Arte.caja(Arte.CABECERA_CARRIL, 6)
			if caja:
				_dibujar_caja_tenida(caja, rect, Color.WHITE)
			else:
				draw_rect(rect, Color(0.2, 0.25, 0.35))
			if borde.a > 0.0:
				draw_rect(rect, borde, false, 3.0)
			_dibujar_texto_centrado(rect, "?", COLOR_JUGADOR)
	if _vista_previa > 0.0 and activo:
		var aviso := "Memoriza... %d" % ceili(_vista_previa)
		draw_string(_fuente, Vector2(0, size.y - 6.0), aviso, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8.0, _tamano_fuente, COLOR_JUGADOR)


func _marcar_vista(indice: int) -> void:
	if not indice in _vistas:
		_vistas.append(indice)
