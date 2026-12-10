extends Control
## Fondo a pantalla completa, al estilo de una novela visual.
##
## Se compone por capas, de atrás hacia delante:
##   1. Paisaje: lo que se ve por los vitrales del tren (cambia según la estación).
##   2. Fondo: la imagen principal (por ejemplo, el interior del tren con los vitrales
##      transparentes en el PNG). Si el fondo no tiene «vitrales», tapa todo y el paisaje no se usa.
## Los fondos y paisajes se describen en contenido/fondos.json. Si su PNG aún no existe,
## se dibuja un marcador provisional (fondo_provisional.gd) con la misma composición.
## Al cambiar de fondo o de paisaje, la nueva composición aparece con un fundido. Con «por_negro»,
## la escena se funde a negro y luego la nueva aparece desde negro (fade out / fade in).

const FondoProvisional := preload("res://escenas/comunes/fondo_provisional.gd")
const DURACION_FUNDIDO := 0.6
## Duración de cada mitad del fundido a negro (oscurecer y aclarar).
const DURACION_MEDIO_NEGRO := 1.2
## Tiempo que la pantalla se queda totalmente en negro entre oscurecer y aclarar.
const DURACION_EN_NEGRO := 1.0
## Con rótulo (por ejemplo «Día 1 · Cais do Sodré · Mañana»), el negro dura más: el rótulo
## aparece, se queda y desaparece antes de aclarar.
const DURACION_ROTULO_APARECER := 0.8
const DURACION_ROTULO_VISIBLE := 2.0
## Si una línea del rótulo cambia (p. ej. «Tarde» pasa a portugués), cuánto tarda en cambiar.
const DURACION_ROTULO_CAMBIO := 0.5
## Capa del fundido a negro: por encima de toda la interfaz (caja de diálogo, barra, paneles).
const CAPA_CORTINA := 100
const CARPETA_FONDOS := "res://art/fondos/"
const CARPETA_PAISAJES := "res://art/fondos/paisajes/"

## Fondo y paisaje que se muestran al abrir la escena (vacío = los de por defecto en fondos.json).
@export var fondo_inicial := ""
@export var paisaje_inicial := ""

var id_fondo := ""
var id_paisaje := ""
## Indica si la composición actual usa algún marcador provisional (falta algún PNG).
var es_provisional := false

var _composicion: Control
var _fundido: Tween
var _cortina: CanvasLayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mostrar(fondo_inicial, paisaje_inicial, true)


## Muestra un fondo y, si tiene vitrales, el paisaje tras ellos. Sin «instantaneo», hace un fundido
## (cruzado, o pasando por negro si «por_negro»).
## «rotulo»: líneas que aparecen centradas mientras la pantalla está en negro. Cada línea es
## un texto o {"texto": ..., "luego": ...}: tras un rato, «texto» se transforma en «luego».
func mostrar(nuevo_fondo: String, nuevo_paisaje := "", instantaneo := false, por_negro := false,
		rotulo: Array = []) -> void:
	if nuevo_fondo == "":
		nuevo_fondo = Contenido.fondo_por_defecto
	if nuevo_paisaje == "":
		nuevo_paisaje = Contenido.paisaje_por_defecto
	# Con «por_negro» se hace el fundido aunque la escena no cambie (por ejemplo, al entrar
	# en un minijuego): la pantalla entera pasa por negro y vuelve igual.
	if _composicion and nuevo_fondo == id_fondo and nuevo_paisaje == id_paisaje and not (por_negro and not instantaneo):
		return
	# Si un fundido anterior no terminó, se completa al instante antes de empezar otro.
	if _fundido and _fundido.is_valid():
		_fundido.kill()
	for hijo in get_children():
		if hijo != _composicion:
			remove_child(hijo)
			hijo.queue_free()
	_cortina = null
	if _composicion:
		_composicion.modulate.a = 1.0
		_composicion.show()

	id_fondo = nuevo_fondo
	id_paisaje = nuevo_paisaje
	var anterior := _composicion
	_composicion = _crear_composicion()
	add_child(_composicion)
	if anterior == null or instantaneo or not is_inside_tree():
		if anterior:
			anterior.queue_free()
		return
	if por_negro:
		_fundido_por_negro(anterior, rotulo)
		return
	_composicion.modulate.a = 0.0
	_fundido = create_tween()
	_fundido.tween_property(_composicion, "modulate:a", 1.0, DURACION_FUNDIDO)
	_fundido.tween_callback(anterior.queue_free)


## Fundido a negro de TODA la pantalla (fondo e interfaz): se congela una captura de lo que
## se veía, se oscurece hasta negro, se cambia a la nueva escena y se aclara desde negro,
## ya con la caja de diálogo y los botones nuevos. Mientras dura, se ignora la entrada.
func _fundido_por_negro(anterior: Control, rotulo: Array = []) -> void:
	_composicion.hide()
	_cortina = CanvasLayer.new()
	_cortina.name = "Cortina"
	_cortina.layer = CAPA_CORTINA
	var captura := TextureRect.new()
	captura.name = "Captura"
	captura.texture = _capturar_pantalla()
	captura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	captura.stretch_mode = TextureRect.STRETCH_SCALE
	var negro := ColorRect.new()
	negro.name = "Negro"
	negro.color = Color.BLACK
	negro.modulate.a = 0.0
	for capa: Control in [captura, negro]:
		capa.mouse_filter = Control.MOUSE_FILTER_STOP
		capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_cortina.add_child(capa)
	var textos := _crear_rotulo(rotulo)
	if textos:
		_cortina.add_child(textos)
	add_child(_cortina)
	var nueva := _composicion
	var cortina := _cortina
	_fundido = create_tween()
	_fundido.tween_property(negro, "modulate:a", 1.0, DURACION_MEDIO_NEGRO)
	_fundido.tween_callback(func() -> void:
		captura.queue_free()
		anterior.queue_free()
		nueva.show())
	if textos:
		_fundido.tween_callback(Sonidos.reproducir.bind("rotulo"))
		_fundido.tween_property(textos, "modulate:a", 1.0, DURACION_ROTULO_APARECER)
		_fundido.tween_interval(DURACION_ROTULO_VISIBLE)
		var cambiantes := _lineas_que_cambian(textos)
		if not cambiantes.is_empty():
			_fundir_lineas(cambiantes, 0.0)
			_fundido.tween_callback(func() -> void:
				for etiqueta in cambiantes:
					etiqueta.text = str(etiqueta.get_meta("luego")))
			_fundir_lineas(cambiantes, 1.0)
			_fundido.tween_interval(DURACION_ROTULO_VISIBLE)
		_fundido.tween_property(textos, "modulate:a", 0.0, DURACION_ROTULO_APARECER)
		_fundido.tween_interval(DURACION_EN_NEGRO * 0.5)
	else:
		_fundido.tween_interval(DURACION_EN_NEGRO)
	_fundido.tween_property(negro, "modulate:a", 0.0, DURACION_MEDIO_NEGRO)
	_fundido.tween_callback(func() -> void:
		if cortina == _cortina:
			_cortina = null
		cortina.queue_free())


## Tiempo total que la pantalla se queda en negro (más largo si hay rótulo, y más aún si
## alguna línea cambia).
static func duracion_en_negro(rotulo: Array = []) -> float:
	if rotulo.is_empty():
		return DURACION_EN_NEGRO
	var total := DURACION_ROTULO_APARECER * 2.0 + DURACION_ROTULO_VISIBLE + DURACION_EN_NEGRO * 0.5
	for linea in rotulo:
		if linea is Dictionary and linea.has("luego"):
			return total + DURACION_ROTULO_CAMBIO * 2.0 + DURACION_ROTULO_VISIBLE
	return total


## Funde a la vez (en el fundido en curso) la opacidad de varias líneas del rótulo.
func _fundir_lineas(etiquetas: Array[Label], opacidad: float) -> void:
	for i in etiquetas.size():
		var paso := _fundido.parallel() if i > 0 else _fundido
		paso.tween_property(etiquetas[i], "modulate:a", opacidad, DURACION_ROTULO_CAMBIO)


func _lineas_que_cambian(textos: Control) -> Array[Label]:
	var cambiantes: Array[Label] = []
	for etiqueta in textos.get_child(0).get_children():
		if etiqueta.has_meta("luego"):
			cambiantes.append(etiqueta)
	return cambiantes


## Rótulo centrado sobre el negro: la primera línea grande (p. ej. «Día 1»), el resto debajo.
func _crear_rotulo(lineas: Array) -> Control:
	if lineas.is_empty():
		return null
	var centro := CenterContainer.new()
	centro.name = "Rotulo"
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.modulate.a = 0.0
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	centro.add_child(columna)
	for i in lineas.size():
		var etiqueta := Label.new()
		var linea = lineas[i]
		if linea is Dictionary:
			etiqueta.text = str(linea.get("texto", ""))
			if linea.has("luego"):
				etiqueta.set_meta("luego", str(linea["luego"]))
		else:
			etiqueta.text = str(linea)
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i == 0:
			etiqueta.theme_type_variation = &"Titulo"
			etiqueta.add_theme_font_size_override("font_size", 64)
		else:
			etiqueta.theme_type_variation = &"Subtitulo"
			etiqueta.add_theme_font_size_override("font_size", 32)
		columna.add_child(etiqueta)
	return centro


## Indica si hay un fundido a negro en curso (la pantalla entera está tapada o tapándose).
func en_fundido_a_negro() -> bool:
	return _cortina != null


## Imagen del último fotograma dibujado (lo que el jugador ve ahora), o null si no se puede.
func _capturar_pantalla() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var imagen := get_viewport().get_texture().get_image()
	if imagen == null or imagen.is_empty():
		return null
	return ImageTexture.create_from_image(imagen)


func _input(evento: InputEvent) -> void:
	# Durante el fundido a negro no se puede avanzar el diálogo ni pulsar nada.
	if _cortina and not evento is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


## Ruta del PNG de un fondo: la de «imagen» en fondos.json o, si falta, art/fondos/<id>.png.
func ruta_imagen_fondo(id: String) -> String:
	return str(Contenido.obtener_fondo(id).get("imagen", CARPETA_FONDOS + id + ".png"))


func ruta_imagen_paisaje(id: String) -> String:
	return str(Contenido.obtener_paisaje(id).get("imagen", CARPETA_PAISAJES + id + ".png"))


## Carga una imagen si existe (importada por Godot). Devuelve null si todavía no está.
func cargar_textura(ruta: String) -> Texture2D:
	if ruta == "" or not ResourceLoader.exists(ruta):
		return null
	return load(ruta) as Texture2D


func _crear_composicion() -> Control:
	var raiz := Control.new()
	raiz.name = "Composicion"
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var datos_fondo := Contenido.obtener_fondo(id_fondo)
	if datos_fondo.is_empty():
		push_warning("Escenario: el fondo «%s» no está en contenido/fondos.json." % id_fondo)
		datos_fondo = {"color": "#1a1a1a"}
	var datos_paisaje := Contenido.obtener_paisaje(id_paisaje)
	var usa_paisaje := bool(datos_fondo.get("vitrales", false))
	if usa_paisaje and datos_paisaje.is_empty():
		push_warning("Escenario: el paisaje «%s» no está en contenido/fondos.json." % id_paisaje)
		datos_paisaje = {"nombre": id_paisaje}

	var ruta_fondo := ruta_imagen_fondo(id_fondo)
	var ruta_paisaje := ruta_imagen_paisaje(id_paisaje)
	var textura_fondo: Texture2D = cargar_textura(ruta_fondo)
	var textura_paisaje: Texture2D = cargar_textura(ruta_paisaje) if usa_paisaje else null
	var faltan: PackedStringArray = []
	if not textura_fondo:
		faltan.append(ruta_fondo.get_file())
	if usa_paisaje and not textura_paisaje:
		faltan.append("paisajes/" + ruta_paisaje.get_file())
	es_provisional = not faltan.is_empty()
	var aviso := "Fondo provisional · falta: " + ", ".join(faltan) if es_provisional else ""

	if textura_fondo:
		if usa_paisaje:
			if textura_paisaje:
				raiz.add_child(_crear_imagen(textura_paisaje, "Paisaje"))
			else:
				raiz.add_child(_crear_provisional({}, datos_paisaje, null, aviso))
		raiz.add_child(_crear_imagen(textura_fondo, "Fondo"))
	else:
		raiz.add_child(_crear_provisional(datos_fondo, datos_paisaje if usa_paisaje else {}, textura_paisaje, aviso))
	return raiz


## Imagen a pantalla completa que cubre todo sin deformarse: si la pantalla no es 16:9,
## se recortan un poco los bordes en lugar de dejar franjas negras.
func _crear_imagen(textura: Texture2D, nombre: String) -> TextureRect:
	var imagen := TextureRect.new()
	imagen.name = nombre
	imagen.texture = textura
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return imagen


func _crear_provisional(datos_fondo: Dictionary, datos_paisaje: Dictionary, textura_paisaje: Texture2D, aviso: String) -> Control:
	var provisional := FondoProvisional.new()
	provisional.name = "Provisional"
	provisional.fondo = datos_fondo
	provisional.paisaje = datos_paisaje
	provisional.id_paisaje = id_paisaje
	provisional.textura_paisaje = textura_paisaje
	provisional.aviso = aviso
	return provisional
