extends Node
## Preferencias del jugador: pantalla, volumen y lectura.
##
## Se guardan en user://preferencias.cfg, separadas de las partidas. Si el archivo está
## dañado se usan los valores por defecto y se avisa en la consola, sin bloquear el juego.

signal preferencias_cambiadas

const RUTA_ARCHIVO_POR_DEFECTO := "user://preferencias.cfg"
const RUTA_TEMA := "res://recursos/tema.tres"
const SECCION := "preferencias"

## Resoluciones de ventana disponibles. Las de 1280×800 y 1920×1200 son el equivalente 16:10.
const RESOLUCIONES := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(1920, 1200)]
const NOMBRES_RESOLUCIONES := ["1280×720 — 16:9", "1280×800 — 16:10", "1920×1080 — 16:9", "1920×1200 — 16:10"]

## Velocidades del efecto de escritura, en caracteres por segundo (0 = el texto aparece entero).
const VELOCIDADES_TEXTO := [28.0, 55.0, 110.0, 0.0]
const NOMBRES_VELOCIDADES := ["Lenta", "Normal", "Rápida", "Instantánea"]

const TAMANO_TEXTO_NORMAL := 20
const TAMANO_TEXTO_GRANDE := 26
## Tamaño base (texto normal) de las variaciones de título del tema.
const TAMANOS_TITULOS := {"Titulo": 44, "Subtitulo": 26}

const VALORES_POR_DEFECTO := {
	"indice_resolucion": 0,
	"pantalla_completa": false,
	"volumen_musica": 0.8,
	"volumen_sfx": 0.8,
	"texto_grande": false,
	"mostrar_traducciones": true,
	"indice_velocidad": 1,
}

## Ruta del archivo. Las pruebas automáticas la cambian para no tocar los datos reales.
var ruta_archivo := RUTA_ARCHIVO_POR_DEFECTO

var indice_resolucion: int = 0
var pantalla_completa: bool = false
var volumen_musica: float = 0.8
var volumen_sfx: float = 0.8
var texto_grande: bool = false
var mostrar_traducciones: bool = true
var indice_velocidad: int = 1
## Mensaje para el jugador si el archivo de preferencias no se pudo leer.
var aviso_carga := ""

var _tema: Theme


func _ready() -> void:
	# Se usa el mismo objeto que el tema del proyecto, para que el cambio llegue a todas partes.
	_tema = ThemeDB.get_project_theme()
	if _tema == null:
		_tema = load(RUTA_TEMA) as Theme
	if _tema == null:
		_tema = Theme.new()
	cargar()
	aplicar_todo()


# --- Lectura y escritura -------------------------------------------------------------

func cargar() -> void:
	_poner_valores_por_defecto()
	aviso_carga = ""
	if not FileAccess.file_exists(ruta_archivo):
		return
	var archivo := ConfigFile.new()
	var error := archivo.load(ruta_archivo)
	if error != OK:
		aviso_carga = "No se pudieron leer las preferencias guardadas; se usarán los valores iniciales."
		push_warning("Preferencias: archivo dañado (%s). Se usan valores por defecto." % error_string(error))
		return
	# Cada valor se valida: un archivo editado a mano no debe romper el juego.
	indice_resolucion = clampi(int(archivo.get_value(SECCION, "indice_resolucion", 0)), 0, RESOLUCIONES.size() - 1)
	pantalla_completa = bool(archivo.get_value(SECCION, "pantalla_completa", false))
	# «volumen» es la clave del antiguo control único: sirve de valor inicial para los dos.
	var antiguo: Variant = archivo.get_value(SECCION, "volumen", 0.8)
	volumen_musica = clampf(float(archivo.get_value(SECCION, "volumen_musica", antiguo)), 0.0, 1.0)
	volumen_sfx = clampf(float(archivo.get_value(SECCION, "volumen_sfx", antiguo)), 0.0, 1.0)
	texto_grande = bool(archivo.get_value(SECCION, "texto_grande", false))
	mostrar_traducciones = bool(archivo.get_value(SECCION, "mostrar_traducciones", true))
	indice_velocidad = clampi(int(archivo.get_value(SECCION, "indice_velocidad", 1)), 0, VELOCIDADES_TEXTO.size() - 1)


func guardar() -> void:
	var archivo := ConfigFile.new()
	archivo.set_value(SECCION, "indice_resolucion", indice_resolucion)
	archivo.set_value(SECCION, "pantalla_completa", pantalla_completa)
	archivo.set_value(SECCION, "volumen_musica", volumen_musica)
	archivo.set_value(SECCION, "volumen_sfx", volumen_sfx)
	archivo.set_value(SECCION, "texto_grande", texto_grande)
	archivo.set_value(SECCION, "mostrar_traducciones", mostrar_traducciones)
	archivo.set_value(SECCION, "indice_velocidad", indice_velocidad)
	var error := archivo.save(ruta_archivo)
	if error != OK:
		push_warning("Preferencias: no se pudieron guardar (%s)." % error_string(error))


## Vuelve a los valores iniciales y los aplica. No escribe archivo: se creará al cambiar algo.
func restablecer() -> void:
	_poner_valores_por_defecto()
	aplicar_todo()
	preferencias_cambiadas.emit()


func _poner_valores_por_defecto() -> void:
	indice_resolucion = VALORES_POR_DEFECTO["indice_resolucion"]
	pantalla_completa = VALORES_POR_DEFECTO["pantalla_completa"]
	volumen_musica = VALORES_POR_DEFECTO["volumen_musica"]
	volumen_sfx = VALORES_POR_DEFECTO["volumen_sfx"]
	texto_grande = VALORES_POR_DEFECTO["texto_grande"]
	mostrar_traducciones = VALORES_POR_DEFECTO["mostrar_traducciones"]
	indice_velocidad = VALORES_POR_DEFECTO["indice_velocidad"]


# --- Cambios desde la pantalla de ajustes ------------------------------------------

func establecer_resolucion(indice: int) -> void:
	indice_resolucion = clampi(indice, 0, RESOLUCIONES.size() - 1)
	# En pantalla completa solo se recuerda: se aplicará al volver al modo ventana.
	aplicar_pantalla()
	_guardar_y_avisar()


func establecer_pantalla_completa(activar: bool) -> void:
	pantalla_completa = activar
	aplicar_pantalla()
	_guardar_y_avisar()


## Con «guardar» falso solo se aplica (mientras se arrastra el control); se guarda al soltarlo.
## «bus» es "Musica" o "SFX".
func establecer_volumen(bus: String, valor: float, guardar := true) -> void:
	if bus == "Musica":
		volumen_musica = clampf(valor, 0.0, 1.0)
	else:
		volumen_sfx = clampf(valor, 0.0, 1.0)
	aplicar_volumen()
	if guardar:
		_guardar_y_avisar()


func establecer_texto_grande(activar: bool) -> void:
	texto_grande = activar
	aplicar_texto()
	_guardar_y_avisar()


func establecer_traducciones(mostrar: bool) -> void:
	mostrar_traducciones = mostrar
	_guardar_y_avisar()


func establecer_velocidad_texto(indice: int) -> void:
	indice_velocidad = clampi(indice, 0, VELOCIDADES_TEXTO.size() - 1)
	_guardar_y_avisar()


## Caracteres por segundo del efecto de escritura (0 = sin efecto).
func velocidad_texto() -> float:
	return VELOCIDADES_TEXTO[indice_velocidad]


func _guardar_y_avisar() -> void:
	guardar()
	preferencias_cambiadas.emit()


# --- Aplicación ----------------------------------------------------------------------

func aplicar_todo() -> void:
	aplicar_texto()
	aplicar_volumen()
	aplicar_pantalla()


## Pantalla completa sin bordes usa la resolución nativa del monitor.
## En modo ventana se usa la resolución elegida, reducida si no cabe en el monitor.
func aplicar_pantalla() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if pantalla_completa:
		# WINDOW_MODE_FULLSCREEN es la pantalla completa sin bordes (no exclusiva) de Godot 4.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# El cambio de modo tarda un fotograma en algunos sistemas; se ajusta después.
		_ajustar_ventana.call_deferred()


func _ajustar_ventana() -> void:
	if pantalla_completa or DisplayServer.get_name() == "headless":
		return
	var tamano := tamano_ventana_efectivo()
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_size(tamano)
	DisplayServer.window_set_position(area.position + (area.size - tamano) / 2)


## Tamaño que tendrá la ventana: la resolución elegida o, si no cabe, la mayor que mantenga la proporción.
func tamano_ventana_efectivo() -> Vector2i:
	var tamano: Vector2i = RESOLUCIONES[indice_resolucion]
	if DisplayServer.get_name() == "headless":
		return tamano
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var escala := minf(1.0, minf(float(area.size.x) / tamano.x, float(area.size.y) / tamano.y))
	if escala < 1.0:
		tamano = Vector2i(floori(tamano.x * escala), floori(tamano.y * escala))
	return tamano


func resolucion_nativa() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


func aplicar_volumen() -> void:
	_aplicar_bus("Musica", volumen_musica)
	_aplicar_bus("SFX", volumen_sfx)


func _aplicar_bus(nombre: String, valor: float) -> void:
	var bus := AudioServer.get_bus_index(nombre)
	AudioServer.set_bus_mute(bus, valor <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(valor, 0.0001)))


## El tema es el «tema del proyecto» (Proyecto > Configuración > GUI > Tema), así llega también
## a los controles bajo un CanvasLayer (pausa) y a los diálogos. Al cambiar el tamaño de letra
## se avisa a todo el árbol para que los controles se vuelvan a dibujar.
func aplicar_texto() -> void:
	_tema.default_font_size = TAMANO_TEXTO_GRANDE if texto_grande else TAMANO_TEXTO_NORMAL
	# Los títulos crecen en la misma proporción para seguir destacando sobre el texto.
	for variacion in TAMANOS_TITULOS:
		var base: int = TAMANOS_TITULOS[variacion]
		var tamano := roundi(base * TAMANO_TEXTO_GRANDE / float(TAMANO_TEXTO_NORMAL)) if texto_grande else base
		_tema.set_font_size("font_size", variacion, tamano)
	_tema.set_font_size("title_font_size", "Window", TAMANO_TEXTO_GRANDE if texto_grande else TAMANO_TEXTO_NORMAL)
	var raiz := get_tree().root
	raiz.theme = null
	raiz.theme = _tema
	raiz.propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
