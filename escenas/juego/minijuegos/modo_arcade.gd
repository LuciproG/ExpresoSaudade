class_name ModoArcade
extends Control
## Base de los modos de juego de MinijuegoArcade (atrapar, disparar, clasificar...).
##
## Cada modo dibuja su propia «arena» con _draw y avisa al marco con señales. El marco se
## encarga de las reacciones del pasajero, las pistas, la ayuda y el guardado. Los errores
## nunca terminan la partida: solo producen una reacción y una pista.

## El jugador hizo algo bien. «objeto» puede traer «texto», «traduccion», «nota», «reaccion».
signal acierto(objeto: Dictionary)
## El jugador se equivocó. «objeto» puede traer «texto», «pista» y «reaccion».
signal fallo(objeto: Dictionary)
## Se terminó el ejercicio.
signal completado
## Texto de progreso para mostrar bajo la arena (por ejemplo, la frase que se va formando).
signal progreso_cambiado(texto: String)

const COLOR_FICHA := Color(0.96, 0.9, 0.74)
const COLOR_FICHA_TEXTO := Color(0.12, 0.12, 0.15)
const COLOR_RESALTE := Color(0.55, 0.95, 0.6)
const COLOR_ERROR := Color(0.95, 0.45, 0.4)
const COLOR_JUGADOR := Color(0.949, 0.761, 0.188)
const COLOR_SUAVE := Color(1, 1, 1, 0.12)

## Datos del nodo del capítulo.
var datos: Dictionary = {}
## Multiplicador de velocidad. El marco lo baja tras varios errores («modo tranquilo»).
var velocidad := 1.0
## Solo se mueve y responde mientras está activo (no antes de «Empezar» ni en pausa).
var activo := false
## Verdadero cuando ya se completó el ejercicio.
var terminado := false

var _fuente: Font
## Copias teñidas de las cajas de art/, por caja y color, para no crear una en cada fotograma.
var _cajas_tenidas: Dictionary = {}
var _tamano_fuente := 20


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_fuente = get_theme_font("font", "Label")
	_tamano_fuente = get_theme_font_size("font_size", "Label")


## Recibe los datos del nodo. Se llama antes de entrar en el árbol o justo después.
func configurar(datos_nodo: Dictionary) -> void:
	datos = datos_nodo


## Prepara una ronda nueva desde cero (las subclases la sobrescriben).
func reiniciar() -> void:
	terminado = false
	queue_redraw()


## Texto con los controles de este modo.
func texto_controles() -> String:
	return "← → o ratón: moverse · Espacio o clic: actuar"


## Acción principal (Espacio o clic): disparar, soltar...
func accion() -> void:
	pass


## Flecha pulsada una vez (-1 izquierda, 1 derecha), para los modos que se mueven por casillas.
func direccion_pulsada(_direccion: int) -> void:
	pass


## Mueve al jugador hacia una posición horizontal de la arena (ratón).
func mover_a(_x: float) -> void:
	pass


## Resalta lo que toca hacer ahora y devuelve un texto de pista.
func pedir_pista() -> String:
	return ""


## Termina el ejercicio resolviendo lo que falta (ayuda de Carlos).
func completar_con_ayuda() -> void:
	_terminar()


## Problemas del contenido de este modo (para Contenido.validar_capitulo).
static func validar(_nodo: Dictionary) -> PackedStringArray:
	return PackedStringArray()


func _terminar() -> void:
	if terminado:
		return
	terminado = true
	activo = false
	queue_redraw()
	completado.emit()


## Dirección de movimiento según el teclado: -1, 0 o 1.
func _direccion_teclado() -> float:
	var direccion := 0.0
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		direccion -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		direccion += 1.0
	return direccion


func _gui_input(evento: InputEvent) -> void:
	if not activo:
		return
	if evento is InputEventMouseMotion:
		mover_a(evento.position.x)
	elif evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		mover_a(evento.position.x)
		accion()
		accept_event()


# --- Dibujo ----------------------------------------------------------------------------

func _ancho_texto(texto: String) -> float:
	return _fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamano_fuente).x


## Dibuja una ficha de palabra con el texto centrado. Usa art/minijuegos/ficha.png y, si
## lleva «borde», art/minijuegos/ficha_borde.png teñido de ese color. «atenuada» la oscurece
## (por ejemplo, las piezas ya apiladas).
func _dibujar_ficha(rect: Rect2, texto: String, atenuada := false, borde := Color(0, 0, 0, 0)) -> void:
	var tono := Color(0.75, 0.75, 0.75) if atenuada else Color.WHITE
	var caja: StyleBox = Arte.caja(Arte.FICHA, 12)
	if caja:
		_dibujar_caja_tenida(caja, rect, tono)
	else:
		var plana := StyleBoxFlat.new()
		plana.bg_color = COLOR_FICHA * tono
		plana.set_corner_radius_all(8)
		draw_style_box(plana, rect)
	if borde.a > 0.0:
		var marco: StyleBox = Arte.caja(Arte.FICHA_BORDE, 12)
		if marco:
			_dibujar_caja_tenida(marco, rect, borde)
		else:
			draw_rect(rect, borde, false, 3.0)
	_dibujar_texto_centrado(rect, texto, COLOR_FICHA_TEXTO)


## Dibuja una caja de art/ multiplicando sus colores por «tono».
func _dibujar_caja_tenida(caja: StyleBox, rect: Rect2, tono: Color) -> void:
	if tono == Color.WHITE:
		draw_style_box(caja, rect)
		return
	var clave := [caja, tono]
	if not _cajas_tenidas.has(clave):
		var tenida := caja.duplicate() as StyleBoxTexture
		tenida.modulate_color = tono
		_cajas_tenidas[clave] = tenida
	draw_style_box(_cajas_tenidas[clave], rect)


## Dibuja una imagen de art/ en un rectángulo; si falta, un rectángulo del color dado.
func _dibujar_imagen(ruta: String, rect: Rect2, tono := Color.WHITE, color_si_falta := COLOR_JUGADOR) -> void:
	var imagen := Arte.textura(ruta)
	if imagen:
		draw_texture_rect(imagen, rect, false, tono)
	else:
		draw_rect(rect, color_si_falta * tono)


func _dibujar_texto_centrado(rect: Rect2, texto: String, color: Color) -> void:
	var alto := _fuente.get_height(_tamano_fuente)
	var base := rect.position.y + (rect.size.y - alto) / 2.0 + _fuente.get_ascent(_tamano_fuente)
	draw_string(_fuente, Vector2(rect.position.x, base), texto, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, _tamano_fuente, color)


func _alto_ficha() -> float:
	return _fuente.get_height(_tamano_fuente) + 12.0
