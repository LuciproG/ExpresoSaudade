class_name ModoDisparar
extends ModoArcade
## «Lanza el anzuelo»: una formación de palabras avanza de lado a lado y baja poco a poco,
## como en los clásicos de naves. El jugador mueve su lanzador y dispara a las palabras que
## cumplen la consigna. Si dispara a una que no, la palabra se esfuma y hay una pista; si la
## formación llega abajo, vuelve a subir. Nunca se pierde.
##
## Datos del nodo: «objetivos» y «distractores», listas de
## {"texto", "traduccion", "pista", "reaccion"} (en los objetivos basta «texto» y «traduccion»).

const COLUMNAS := 4
const ANCHO_CELDA := 178.0
const VELOCIDAD_FORMACION := 70.0
const BAJADA := 16.0
const VELOCIDAD_LANZADOR := 540.0
const ANCHO_LANZADOR := 56.0
const VELOCIDAD_DISPARO := 820.0
## Margen extra alrededor de cada palabra para que acertar no sea cuestión de píxeles.
const MARGEN_IMPACTO := 10.0

## Palabras de la formación: {"texto", "objetivo": bool, "datos", "celda": Vector2i, "ancho"}.
var _palabras: Array = []
var _desplazamiento := Vector2.ZERO
var _sentido := 1.0
var _lanzador_x := 0.0
## Disparo en vuelo (posición de la punta) o null si no hay ninguno.
var _disparo: Variant = null
var _resaltada := ""
var _destellos: Array = []  # [{"rect": Rect2, "tiempo": float, "color": Color}]


func reiniciar() -> void:
	super.reiniciar()
	_palabras.clear()
	var todas: Array = []
	for objetivo in datos.get("objetivos", []):
		todas.append({"texto": str(objetivo.get("texto", "")), "objetivo": true, "datos": objetivo})
	for distractor in datos.get("distractores", []):
		todas.append({"texto": str(distractor.get("texto", "")), "objetivo": false, "datos": distractor})
	todas.shuffle()
	for i in todas.size():
		var palabra: Dictionary = todas[i]
		palabra["celda"] = Vector2i(i % COLUMNAS, i / COLUMNAS)
		palabra["ancho"] = minf(ANCHO_CELDA - 12.0, _ancho_texto(palabra["texto"]) + 26.0)
		_palabras.append(palabra)
	_desplazamiento = Vector2(8.0, 8.0)
	_sentido = 1.0
	_lanzador_x = size.x / 2.0
	_disparo = null
	_resaltada = ""
	_destellos.clear()
	_avisar_progreso()


func texto_controles() -> String:
	return "← → o ratón: moverse · Espacio o clic: lanzar"


func _process(delta: float) -> void:
	for destello in _destellos.duplicate():
		destello["tiempo"] -= delta
		if destello["tiempo"] <= 0.0:
			_destellos.erase(destello)
	if not activo or terminado:
		queue_redraw()
		return
	var limite := ANCHO_LANZADOR / 2.0
	_lanzador_x = clampf(_lanzador_x + _direccion_teclado() * VELOCIDAD_LANZADOR * delta, limite, size.x - limite)
	_mover_formacion(delta)
	_mover_disparo(delta)
	queue_redraw()


func _mover_formacion(delta: float) -> void:
	if _palabras.is_empty():
		return
	_desplazamiento.x += _sentido * VELOCIDAD_FORMACION * velocidad * delta
	var izquierda := INF
	var derecha := -INF
	var abajo := -INF
	for palabra in _palabras:
		var rect := _rect_palabra(palabra)
		izquierda = minf(izquierda, rect.position.x)
		derecha = maxf(derecha, rect.end.x)
		abajo = maxf(abajo, rect.end.y)
	if derecha > size.x - 4.0 and _sentido > 0.0:
		_sentido = -1.0
		_desplazamiento.y += BAJADA
	elif izquierda < 4.0 and _sentido < 0.0:
		_sentido = 1.0
		_desplazamiento.y += BAJADA
	# Si llega a la altura del lanzador, vuelve arriba: sin castigo.
	if abajo > size.y - 70.0:
		_desplazamiento.y = 8.0
		progreso_cambiado.emit("La formación vuelve arriba. Sin prisa: tómate tu tiempo.")


func _mover_disparo(delta: float) -> void:
	if _disparo == null:
		return
	var punta: Vector2 = _disparo
	punta.y -= VELOCIDAD_DISPARO * delta
	if punta.y < 0.0:
		_disparo = null
		return
	_disparo = punta
	for palabra in _palabras:
		var rect := _rect_palabra(palabra)
		if rect.grow(MARGEN_IMPACTO).has_point(punta):
			_disparo = null
			_alcanzar(palabra, rect)
			return


func _alcanzar(palabra: Dictionary, rect: Rect2) -> void:
	_palabras.erase(palabra)
	var info: Dictionary = palabra["datos"].duplicate()
	info["texto"] = palabra["texto"]
	if palabra["objetivo"]:
		_destellos.append({"rect": rect, "tiempo": 0.35, "color": COLOR_RESALTE})
		if _resaltada == palabra["texto"]:
			_resaltada = ""
		acierto.emit(info)
		_avisar_progreso()
		if _objetivos_restantes() == 0:
			_terminar()
	else:
		_destellos.append({"rect": rect, "tiempo": 0.5, "color": COLOR_ERROR})
		if not info.has("pista"):
			info["pista"] = "«%s» no encaja con la consigna." % palabra["texto"]
		fallo.emit(info)


func _objetivos_restantes() -> int:
	var restantes := 0
	for palabra in _palabras:
		if palabra["objetivo"]:
			restantes += 1
	return restantes


func _avisar_progreso() -> void:
	var total: int = datos.get("objetivos", []).size()
	progreso_cambiado.emit("Atrapadas: %d de %d" % [total - _objetivos_restantes(), total])


func _rect_palabra(palabra: Dictionary) -> Rect2:
	var celda: Vector2i = palabra["celda"]
	var alto := _alto_ficha()
	var x: float = _desplazamiento.x + celda.x * ANCHO_CELDA + (ANCHO_CELDA - palabra["ancho"]) / 2.0
	var y := _desplazamiento.y + celda.y * (alto + 12.0)
	return Rect2(x, y, palabra["ancho"], alto)


func accion() -> void:
	if activo and not terminado and _disparo == null:
		_disparo = Vector2(_lanzador_x, size.y - 40.0)


func mover_a(x: float) -> void:
	_lanzador_x = clampf(x, ANCHO_LANZADOR / 2.0, size.x - ANCHO_LANZADOR / 2.0)


func pedir_pista() -> String:
	for palabra in _palabras:
		if palabra["objetivo"]:
			_resaltada = palabra["texto"]
			queue_redraw()
			return "Fíjate en «%s»: sí encaja. Está marcada en verde." % palabra["texto"]
	return ""


func completar_con_ayuda() -> void:
	for palabra in _palabras.duplicate():
		if palabra["objetivo"]:
			_palabras.erase(palabra)
	_avisar_progreso()
	_terminar()


static func validar(nodo: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	var objetivos: Array = nodo.get("objetivos", [])
	if objetivos.is_empty():
		problemas.append("necesita una lista «objetivos»")
	if objetivos.size() + nodo.get("distractores", []).size() > COLUMNAS * 3:
		problemas.append("tiene más de %d palabras y no caben en la formación" % (COLUMNAS * 3))
	return problemas


func _draw() -> void:
	for palabra in _palabras:
		var borde := COLOR_RESALTE if palabra["texto"] == _resaltada else Color(0, 0, 0, 0)
		_dibujar_ficha(_rect_palabra(palabra), palabra["texto"], COLOR_FICHA, borde)
	for destello in _destellos:
		var color: Color = destello["color"]
		color.a = clampf(destello["tiempo"] * 2.0, 0.0, 0.8)
		draw_rect(destello["rect"], color)
	# Lanzador: una barca pequeña con su caña.
	var base := size.y - 14.0
	var barca := PackedVector2Array([
		Vector2(_lanzador_x - ANCHO_LANZADOR / 2.0, base - 16.0),
		Vector2(_lanzador_x + ANCHO_LANZADOR / 2.0, base - 16.0),
		Vector2(_lanzador_x + ANCHO_LANZADOR / 2.0 - 10.0, base),
		Vector2(_lanzador_x - ANCHO_LANZADOR / 2.0 + 10.0, base),
	])
	draw_colored_polygon(barca, COLOR_JUGADOR)
	draw_line(Vector2(_lanzador_x, base - 16.0), Vector2(_lanzador_x, base - 40.0), COLOR_JUGADOR, 3.0)
	if _disparo != null:
		var punta: Vector2 = _disparo
		draw_line(Vector2(_lanzador_x, base - 40.0), punta, Color(1, 1, 1, 0.35), 1.0)
		draw_arc(punta + Vector2(0, 6), 6.0, 0.0, PI, 8, Color(1, 1, 1, 0.95), 2.5)
