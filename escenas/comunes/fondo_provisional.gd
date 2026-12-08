extends Control
## Marcador que dibuja un fondo mientras no existe su imagen PNG.
##
## Lo crea Escenario: dibuja el paisaje (cielo, horizonte, siluetas y el nombre del lugar)
## y, encima, la pared del fondo con huecos donde están sus «ventanas», además de sus
## «franjas». Así se ve la composición final por capas antes de tener el arte.

## Datos del fondo (de contenido/fondos.json). Vacío = solo se dibuja el paisaje.
var fondo: Dictionary = {}
## Datos del paisaje que se ve tras las ventanas. Vacío = no se dibuja paisaje.
var paisaje: Dictionary = {}
var id_paisaje := ""
## Si el paisaje ya tiene su PNG (pero el fondo no), se dibuja esa imagen tras las ventanas.
var textura_paisaje: Texture2D = null
## Texto pequeño que recuerda qué imagen falta. Solo se muestra en versiones de depuración.
var aviso := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	if not paisaje.is_empty() or textura_paisaje:
		_dibujar_paisaje()
	if not fondo.is_empty():
		_dibujar_fondo()
	if aviso != "" and OS.is_debug_build():
		_dibujar_aviso()


func _dibujar_paisaje() -> void:
	if textura_paisaje:
		_dibujar_textura_cubriendo(textura_paisaje)
		return
	var horizonte := size.y * float(paisaje.get("altura_horizonte", 0.6))
	var cielo := _color(paisaje, "cielo", "#2b3f66")
	var claro := _color(paisaje, "horizonte", "#e8a66b")
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, horizonte), Vector2(0, horizonte)]),
		PackedColorArray([cielo, cielo, claro, claro]))
	draw_rect(Rect2(0, horizonte, size.x, size.y - horizonte), _color(paisaje, "suelo", "#173049"))
	# Siluetas de edificios o árboles: siempre las mismas para cada paisaje.
	var azar := RandomNumberGenerator.new()
	azar.seed = hash(id_paisaje)
	var silueta := _color(paisaje, "siluetas", "#22283a")
	var x := 0.0
	while x < size.x:
		var ancho := size.x * azar.randf_range(0.03, 0.08)
		var alto := size.y * azar.randf_range(0.03, 0.16)
		draw_rect(Rect2(x, horizonte - alto, ancho, alto), silueta)
		x += ancho + size.x * azar.randf_range(0.0, 0.02)
	# Nombre del lugar, grande y tenue, para reconocer el paisaje en las pruebas.
	var nombre := str(paisaje.get("nombre", id_paisaje))
	var fuente := ThemeDB.fallback_font
	var tamano := int(size.y * 0.09)
	var medida := fuente.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano)
	draw_string(fuente, Vector2((size.x - medida.x) / 2.0, horizonte * 0.55), nombre,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, Color(1, 1, 1, 0.35))


func _dibujar_fondo() -> void:
	var huecos: Array[Rect2] = []
	for ventana in fondo.get("ventanas", []):
		huecos.append(_rect_relativo(ventana))
	_dibujar_pared(_color(fondo, "color", "#202020"), huecos)
	for franja in fondo.get("franjas", []):
		var desde := size.y * float(franja.get("desde", 0.0))
		var hasta := size.y * float(franja.get("hasta", 1.0))
		draw_rect(Rect2(0, desde, size.x, hasta - desde), _color(franja, "color", "#000000"))
	# Marcos de los vitrales: borde, parteluz central y un travesaño alto.
	var marco := _color(fondo, "color_marco", "#c9a14a")
	var grosor := maxf(3.0, size.y * 0.009)
	for hueco in huecos:
		draw_rect(hueco, marco, false, grosor)
		var centro := hueco.position.x + hueco.size.x / 2.0
		draw_line(Vector2(centro, hueco.position.y), Vector2(centro, hueco.end.y), marco, grosor * 0.6)
		var travesano := hueco.position.y + hueco.size.y * 0.28
		draw_line(Vector2(hueco.position.x, travesano), Vector2(hueco.end.x, travesano), marco, grosor * 0.6)


## Rellena la pantalla con un color dejando libres los huecos. Recorre franjas horizontales
## entre los bordes de los huecos y pinta solo los tramos que no cubre ninguno.
func _dibujar_pared(color: Color, huecos: Array[Rect2]) -> void:
	var cortes: Array[float] = [0.0, size.y]
	for hueco in huecos:
		cortes.append(clampf(hueco.position.y, 0.0, size.y))
		cortes.append(clampf(hueco.end.y, 0.0, size.y))
	cortes.sort()
	for i in cortes.size() - 1:
		var arriba := cortes[i]
		var abajo := cortes[i + 1]
		if abajo - arriba <= 0.0:
			continue
		var tramos: Array[Vector2] = []
		for hueco in huecos:
			if hueco.position.y <= arriba and hueco.end.y >= abajo:
				tramos.append(Vector2(hueco.position.x, hueco.end.x))
		tramos.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var x := 0.0
		for tramo in tramos:
			if tramo.x > x:
				draw_rect(Rect2(x, arriba, tramo.x - x, abajo - arriba), color)
			x = maxf(x, tramo.y)
		if x < size.x:
			draw_rect(Rect2(x, arriba, size.x - x, abajo - arriba), color)


## Dibuja una textura que cubre toda la pantalla sin deformarse (recorta lo que sobra).
func _dibujar_textura_cubriendo(textura: Texture2D) -> void:
	var tamano_textura := textura.get_size()
	var escala := maxf(size.x / tamano_textura.x, size.y / tamano_textura.y)
	var destino := tamano_textura * escala
	draw_texture_rect(textura, Rect2((size - destino) / 2.0, destino), false)


func _dibujar_aviso() -> void:
	var fuente := ThemeDB.fallback_font
	var tamano := 12
	# Abajo a la derecha, bajo la caja de diálogo, para no tapar avisos ni textos.
	var medida := fuente.get_string_size(aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano)
	var posicion := Vector2(size.x - medida.x - 10, size.y - 6)
	draw_rect(Rect2(posicion - Vector2(4, medida.y - 2), medida + Vector2(8, 2)), Color(0, 0, 0, 0.55))
	draw_string(fuente, posicion, aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, Color(1, 1, 1, 0.75))


func _rect_relativo(valores: Variant) -> Rect2:
	if not valores is Array or valores.size() != 4:
		return Rect2()
	return Rect2(size.x * float(valores[0]), size.y * float(valores[1]), size.x * float(valores[2]), size.y * float(valores[3]))


func _color(datos: Dictionary, clave: String, por_defecto: String) -> Color:
	return Color.from_string(str(datos.get(clave, por_defecto)), Color.from_string(por_defecto, Color.BLACK))
