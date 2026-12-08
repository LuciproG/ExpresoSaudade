class_name ModoAtrapar
extends ModoArcade
## «Atrapa las palabras»: las palabras caen desde arriba y el jugador las recoge con una
## bandeja, en el orden de la frase. Las palabras que se escapan vuelven a caer más tarde;
## atrapar una que no toca solo produce una reacción y una pista.
##
## Datos del nodo: «objetivos» (palabras de la frase, en orden) y «distractores»
## (lista de {"texto", "pista", "reaccion"}).

const VELOCIDAD_CAIDA := 85.0
const INTERVALO_APARICION := 1.25
const MAXIMO_EN_PANTALLA := 4
const VELOCIDAD_BANDEJA := 520.0
const ANCHO_BANDEJA := 170.0
const ALTO_BANDEJA := 18.0

## Palabras cayendo: {"texto", "indice" (-1 si es distractor), "distractor", "pos": Vector2, "ancho"}.
var _cayendo: Array = []
var _siguiente := 0
var _bandeja_x := 0.0
var _espera := 0.3
var _sin_objetivo := 0
var _resaltar := false
var _destello_error := 0.0


func reiniciar() -> void:
	super.reiniciar()
	_cayendo.clear()
	_siguiente = 0
	_bandeja_x = size.x / 2.0
	_espera = 0.3
	_sin_objetivo = 0
	_resaltar = false
	_avisar_progreso()


func texto_controles() -> String:
	return "← → o ratón: mover la bandeja"


func _objetivos() -> Array:
	return datos.get("objetivos", [])


func _process(delta: float) -> void:
	if _destello_error > 0.0:
		_destello_error = maxf(0.0, _destello_error - delta)
		queue_redraw()
	if not activo or terminado:
		return
	var limite := ANCHO_BANDEJA / 2.0
	_bandeja_x = clampf(_bandeja_x + _direccion_teclado() * VELOCIDAD_BANDEJA * delta, limite, size.x - limite)
	_espera -= delta * velocidad
	if _espera <= 0.0 and _cayendo.size() < MAXIMO_EN_PANTALLA:
		_aparecer()
		_espera = INTERVALO_APARICION
	var tope_bandeja := size.y - ALTO_BANDEJA - 8.0
	var alto := _alto_ficha()
	for palabra in _cayendo.duplicate():
		var posicion: Vector2 = palabra["pos"]
		posicion.y += VELOCIDAD_CAIDA * velocidad * delta
		palabra["pos"] = posicion
		var izquierda: float = palabra["pos"].x
		var derecha: float = izquierda + palabra["ancho"]
		var abajo: float = palabra["pos"].y + alto
		var sobre_bandeja := derecha > _bandeja_x - ANCHO_BANDEJA / 2.0 and izquierda < _bandeja_x + ANCHO_BANDEJA / 2.0
		if abajo >= tope_bandeja and abajo <= tope_bandeja + ALTO_BANDEJA + 6.0 and sobre_bandeja:
			_cayendo.erase(palabra)
			_atrapar(palabra)
			if terminado:
				return
		elif palabra["pos"].y > size.y:
			_cayendo.erase(palabra)  # Se escapó: sin castigo, volverá a caer.
	queue_redraw()


func _aparecer() -> void:
	var objetivos := _objetivos()
	if _siguiente >= objetivos.size():
		return
	var hay_siguiente := false
	for palabra in _cayendo:
		if palabra["indice"] == _siguiente:
			hay_siguiente = true
	var nueva := {}
	# La palabra que toca aparece a menudo, y nunca pasan más de dos sin ella.
	if not hay_siguiente and (_sin_objetivo >= 2 or randf() < 0.5):
		nueva = {"texto": str(objetivos[_siguiente]), "indice": _siguiente, "distractor": {}}
		_sin_objetivo = 0
	else:
		var candidatos: Array = []
		for i in range(_siguiente + 1, objetivos.size()):
			candidatos.append({"texto": str(objetivos[i]), "indice": i, "distractor": {}})
		for distractor in datos.get("distractores", []):
			candidatos.append({"texto": str(distractor.get("texto", "")), "indice": -1, "distractor": distractor})
		if candidatos.is_empty():
			nueva = {"texto": str(objetivos[_siguiente]), "indice": _siguiente, "distractor": {}}
		else:
			nueva = candidatos.pick_random()
			_sin_objetivo += 1
	var ancho := _ancho_texto(nueva["texto"]) + 28.0
	# Cada palabra cae lejos de la anterior, para que siempre se pueda esquivar.
	var x := randf_range(4.0, maxf(4.0, size.x - ancho - 4.0))
	if not _cayendo.is_empty():
		var anterior: Dictionary = _cayendo.back()
		var centro_anterior: float = anterior["pos"].x + anterior["ancho"] / 2.0
		for _intento in 12:
			if absf(x + ancho / 2.0 - centro_anterior) > ANCHO_BANDEJA + 60.0:
				break
			x = randf_range(4.0, maxf(4.0, size.x - ancho - 4.0))
	nueva["pos"] = Vector2(x, -_alto_ficha())
	nueva["ancho"] = ancho
	_cayendo.append(nueva)


func _atrapar(palabra: Dictionary) -> void:
	var objetivos := _objetivos()
	if palabra["indice"] == _siguiente:
		_siguiente += 1
		_resaltar = false
		acierto.emit({"texto": palabra["texto"]})
		_avisar_progreso()
		if _siguiente >= objetivos.size():
			_cayendo.clear()
			_terminar()
		return
	_destello_error = 0.4
	if palabra["indice"] > _siguiente:
		fallo.emit({
			"texto": palabra["texto"],
			"pista": "«%s» va más adelante. Ahora toca la palabra número %d." % [palabra["texto"], _siguiente + 1],
		})
	else:
		var distractor: Dictionary = palabra["distractor"]
		fallo.emit({
			"texto": palabra["texto"],
			"pista": str(distractor.get("pista", "«%s» no forma parte de esta frase." % palabra["texto"])),
			"reaccion": distractor.get("reaccion", {}),
		})


func _avisar_progreso() -> void:
	var partes: PackedStringArray = []
	var objetivos := _objetivos()
	for i in objetivos.size():
		partes.append(str(objetivos[i]) if i < _siguiente else "____")
	progreso_cambiado.emit("Tu frase: " + " ".join(partes))


func accion() -> void:
	pass


func mover_a(x: float) -> void:
	_bandeja_x = clampf(x, ANCHO_BANDEJA / 2.0, size.x - ANCHO_BANDEJA / 2.0)


func pedir_pista() -> String:
	var objetivos := _objetivos()
	if _siguiente >= objetivos.size():
		return ""
	_resaltar = true
	queue_redraw()
	return "Ahora toca «%s». Las fichas con borde verde son las que buscas." % objetivos[_siguiente]


func completar_con_ayuda() -> void:
	_siguiente = _objetivos().size()
	_cayendo.clear()
	_avisar_progreso()
	_terminar()


static func validar(nodo: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	if not nodo.get("objetivos") is Array or nodo.get("objetivos", []).is_empty():
		problemas.append("necesita una lista «objetivos» con las palabras de la frase")
	return problemas


func _draw() -> void:
	var alto := _alto_ficha()
	# Bandeja del conductor.
	var tope := size.y - ALTO_BANDEJA - 8.0
	var bandeja := Rect2(_bandeja_x - ANCHO_BANDEJA / 2.0, tope, ANCHO_BANDEJA, ALTO_BANDEJA)
	var color_bandeja := COLOR_ERROR if _destello_error > 0.0 else COLOR_JUGADOR
	draw_rect(bandeja, color_bandeja)
	draw_rect(Rect2(bandeja.position.x - 6.0, tope - 10.0, 6.0, ALTO_BANDEJA + 10.0), color_bandeja)
	draw_rect(Rect2(bandeja.end.x, tope - 10.0, 6.0, ALTO_BANDEJA + 10.0), color_bandeja)
	for palabra in _cayendo:
		var rect := Rect2(palabra["pos"], Vector2(palabra["ancho"], alto))
		var borde := COLOR_RESALTE if _resaltar and palabra["indice"] == _siguiente else Color(0, 0, 0, 0)
		_dibujar_ficha(rect, palabra["texto"], COLOR_FICHA, borde)
