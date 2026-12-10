class_name ModoClasificar
extends ModoArcade
## «Encaja las frases»: piezas con frases caen despacio, como en los juegos de bloques, y el
## jugador las guía hasta la columna de su categoría. Las piezas bien colocadas se apilan y,
## cuando todas las columnas tienen una pieza abajo, se completa una línea y desaparece.
## Si una pieza cae en la columna equivocada, vuelve a subir con una pista.
##
## Datos del nodo: «categorias» (lista de {"id", "titulo"}) y «piezas» (lista de
## {"texto", "traduccion", "categorias": [ids válidos], "nota", "pista", "reaccion"}).
## Una pieza puede valer para varias categorías: entonces se acepta en cualquiera y se
## muestra su «nota» con el matiz.

const VELOCIDAD_CAIDA := 48.0
const VELOCIDAD_RAPIDA := 620.0
const ALTO_CABECERA := 34.0
const SEPARACION := 4.0

var _orden: Array = []
var _actual := 0
var _carril := 0
var _y := 0.0
var _rapida := false
var _pilas: Array = []
var _carriles_resaltados: Array = []
var _lineas := 0
var _destello_error := 0.0


func reiniciar() -> void:
	super.reiniciar()
	_orden = datos.get("piezas", []).duplicate()
	_orden.shuffle()
	_actual = 0
	_pilas.clear()
	for _categoria in _categorias():
		_pilas.append([])
	_lineas = 0
	_nueva_pieza()


func texto_controles() -> String:
	return "← → o ratón: columna · ↓, Espacio o clic: soltar"


func _categorias() -> Array:
	return datos.get("categorias", [])


func _ancho_carril() -> float:
	return size.x / maxf(1.0, _categorias().size())


func _nueva_pieza() -> void:
	_y = ALTO_CABECERA + 4.0
	_rapida = false
	_carriles_resaltados.clear()
	_carril = int(_categorias().size() / 2.0 - 0.5) if _categorias().size() > 1 else 0
	_avisar_progreso()
	queue_redraw()


func _pieza_actual() -> Dictionary:
	return _orden[_actual] if _actual < _orden.size() else {}


func _process(delta: float) -> void:
	if _destello_error > 0.0:
		_destello_error = maxf(0.0, _destello_error - delta)
		queue_redraw()
	if not activo or terminado or _pieza_actual().is_empty():
		return
	_y += (VELOCIDAD_RAPIDA if _rapida else VELOCIDAD_CAIDA * velocidad) * delta
	var suelo := _altura_suelo(_carril)
	if _y + _alto_ficha() >= suelo:
		_aterrizar()
	queue_redraw()


## Altura (y) donde se apoyaría una pieza en el carril indicado.
func _altura_suelo(carril: int) -> float:
	var pila: Array = _pilas[carril]
	return size.y - SEPARACION - pila.size() * (_alto_ficha() + SEPARACION)


func _aterrizar() -> void:
	Sonidos.reproducir("encajar")
	var pieza := _pieza_actual()
	var categoria: Dictionary = _categorias()[_carril]
	var validas: Array = pieza.get("categorias", [])
	var info := pieza.duplicate()
	if str(categoria.get("id", "")) in validas:
		_pilas[_carril].append(pieza)
		_actual += 1
		acierto.emit(info)
		_completar_lineas()
		if _actual >= _orden.size():
			_terminar()
		else:
			_nueva_pieza()
	else:
		_destello_error = 0.45
		if not info.has("pista"):
			info["pista"] = "Esta no va en «%s». Prueba en otra columna." % categoria.get("titulo", "")
		fallo.emit(info)
		_nueva_pieza()


## Si todas las columnas tienen al menos una pieza, se borra la fila de abajo.
func _completar_lineas() -> void:
	if _pilas.size() < 2:
		return
	for pila in _pilas:
		if pila.is_empty():
			return
	for pila in _pilas:
		pila.pop_front()
	_lineas += 1


func _avisar_progreso() -> void:
	var total := _orden.size()
	var texto := "Colocadas: %d de %d" % [mini(_actual, total), total]
	if _lineas > 0:
		texto += " · Líneas: %d" % _lineas
	if _actual + 1 < total:
		texto += " · Siguiente: «%s»" % _orden[_actual + 1].get("texto", "")
	progreso_cambiado.emit(texto)


func direccion_pulsada(direccion: int) -> void:
	if not activo or terminado:
		return
	_carril = clampi(_carril + direccion, 0, _categorias().size() - 1)
	# No se puede meter una pieza dentro de una pila que ya la supera en altura.
	if _y + _alto_ficha() > _altura_suelo(_carril):
		_carril = clampi(_carril - direccion, 0, _categorias().size() - 1)
	queue_redraw()


func accion() -> void:
	if activo and not terminado:
		_rapida = true


func mover_a(x: float) -> void:
	var carril := clampi(int(x / _ancho_carril()), 0, _categorias().size() - 1)
	if carril != _carril:
		direccion_pulsada(carril - _carril)


func pedir_pista() -> String:
	var pieza := _pieza_actual()
	if pieza.is_empty():
		return ""
	_carriles_resaltados.clear()
	var titulos: PackedStringArray = []
	var categorias := _categorias()
	for i in categorias.size():
		if str(categorias[i].get("id", "")) in pieza.get("categorias", []):
			_carriles_resaltados.append(i)
			titulos.append("«%s»" % categorias[i].get("titulo", ""))
	queue_redraw()
	var texto := str(pieza.get("pista", ""))
	if texto == "":
		texto = "«%s» va en %s." % [pieza.get("texto", ""), " o ".join(titulos)]
	return texto + " La columna correcta está marcada en verde."


func completar_con_ayuda() -> void:
	_actual = _orden.size()
	_avisar_progreso()
	_terminar()


static func validar(nodo: Dictionary) -> PackedStringArray:
	var problemas: PackedStringArray = []
	var ids: Array = []
	for categoria in nodo.get("categorias", []):
		ids.append(str(categoria.get("id", "")))
	if ids.size() < 2:
		problemas.append("necesita al menos dos «categorias»")
	var piezas: Array = nodo.get("piezas", [])
	if piezas.is_empty():
		problemas.append("necesita una lista «piezas»")
	for pieza in piezas:
		var validas: Array = pieza.get("categorias", [])
		if validas.is_empty():
			problemas.append("la pieza «%s» no tiene «categorias»" % pieza.get("texto", ""))
		for id_categoria in validas:
			if not str(id_categoria) in ids:
				problemas.append("la pieza «%s» usa una categoría desconocida «%s»" % [pieza.get("texto", ""), id_categoria])
	return problemas


func _draw() -> void:
	var categorias := _categorias()
	var ancho := _ancho_carril()
	var alto := _alto_ficha()
	for i in categorias.size():
		var x := i * ancho
		var fondo := COLOR_SUAVE
		if i in _carriles_resaltados:
			fondo = Color(COLOR_RESALTE, 0.18)
		elif i == _carril and _destello_error > 0.0:
			fondo = Color(COLOR_ERROR, 0.25)
		elif i == _carril:
			fondo = Color(1, 1, 1, 0.07)
		_dibujar_carril(Arte.CARRIL, Rect2(x + 3.0, 0.0, ancho - 6.0, size.y), fondo)
		var cabecera := Rect2(x + 3.0, 0.0, ancho - 6.0, ALTO_CABECERA)
		_dibujar_carril(Arte.CABECERA_CARRIL, cabecera, Color.WHITE, Color(0, 0, 0, 0.35))
		_dibujar_texto_centrado(cabecera, str(categorias[i].get("titulo", "")), COLOR_JUGADOR)
		var pila: Array = _pilas[i] if i < _pilas.size() else []
		for j in pila.size():
			var y := size.y - SEPARACION - (j + 1) * (alto + SEPARACION)
			var rect := _rect_en_carril(i, str(pila[j].get("texto", "")), y)
			_dibujar_ficha(rect, str(pila[j].get("texto", "")), true)
	var pieza := _pieza_actual()
	if not pieza.is_empty() and not terminado:
		var texto := str(pieza.get("texto", ""))
		var rect := _rect_en_carril(_carril, texto, _y)
		# Sombra que indica dónde caerá.
		var sombra := _rect_en_carril(_carril, texto, _altura_suelo(_carril) - alto)
		draw_rect(sombra, Color(1, 1, 1, 0.1))
		_dibujar_ficha(rect, texto, false, COLOR_JUGADOR)


## Columna o cabecera: caja estirable de art/minijuegos teñida con «tono».
func _dibujar_carril(ruta: String, rect: Rect2, tono: Color, color_si_falta := Color.WHITE) -> void:
	var caja: StyleBox = Arte.caja(ruta, 6)
	if caja:
		_dibujar_caja_tenida(caja, rect, tono)
	else:
		draw_rect(rect, color_si_falta * tono)


func _rect_en_carril(carril: int, texto: String, y: float) -> Rect2:
	var ancho_carril := _ancho_carril()
	var ancho := minf(ancho_carril - 20.0, _ancho_texto(texto) + 28.0)
	return Rect2(carril * ancho_carril + (ancho_carril - ancho) / 2.0, y, ancho, _alto_ficha())
