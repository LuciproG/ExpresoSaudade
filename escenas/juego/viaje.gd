extends Control
## Pantalla de juego: barra superior, reproductor de capítulos, mapa, cuaderno,
## vínculos y menú de pausa. Coordina estas piezas, pero no contiene historia.

const DURACION_AVISO := 2.6

var _cola_avisos: PackedStringArray = []
var _mostrando_aviso := false

@onready var _reproductor = %Reproductor
@onready var _estacion: Label = %Estacion
@onready var _nombre_fondo: Label = %NombreFondo
@onready var _aviso: Label = %Aviso
@onready var _panel_mapa = %PanelMapa
@onready var _panel_cuaderno: PanelSuperpuesto = %PanelCuaderno
@onready var _panel_vinculos: PanelSuperpuesto = %PanelVinculos
@onready var _menu_pausa = %MenuPausa


func _ready() -> void:
	%BotonMapa.pressed.connect(_panel_mapa.abrir)
	%BotonCuaderno.pressed.connect(_panel_cuaderno.abrir)
	%BotonVinculos.pressed.connect(_panel_vinculos.abrir)
	%BotonPausa.pressed.connect(_menu_pausa.abrir)
	_reproductor.capitulo_terminado.connect(_al_terminar_capitulo)
	_panel_mapa.estacion_elegida.connect(_viajar_a)
	EstadoPartida.vocabulario_descubierto.connect(_al_descubrir_vocablo)
	EstadoPartida.recuerdo_desbloqueado.connect(_al_desbloquear_recuerdo)
	EstadoPartida.vinculo_cambiado.connect(_al_cambiar_vinculo)

	# Permite probar esta escena sola con F6: si no hay partida, se empieza una nueva.
	if not EstadoPartida.en_partida:
		EstadoPartida.nueva_partida()
	var mensaje := GestorEscenas.tomar_mensaje()
	if mensaje != "":
		_avisar(mensaje)
	_comenzar()


func _comenzar() -> void:
	if EstadoPartida.capitulo_actual != "" and Contenido.existe_capitulo(EstadoPartida.capitulo_actual):
		_reproductor.iniciar(EstadoPartida.capitulo_actual, EstadoPartida.nodo_actual)
	else:
		EstadoPartida.capitulo_actual = ""
		EstadoPartida.nodo_actual = ""
		_reproductor.mostrar_vacio()
		_panel_mapa.abrir()
	_actualizar_estacion()


func _viajar_a(id_estacion: String) -> void:
	EstadoPartida.iniciar_capitulo(id_estacion)
	_panel_mapa.cerrar()
	_reproductor.iniciar(EstadoPartida.capitulo_actual, EstadoPartida.nodo_actual)
	_actualizar_estacion()


func _al_terminar_capitulo(_id_capitulo: String) -> void:
	EstadoPartida.completar_capitulo()
	_actualizar_estacion()
	_panel_mapa.abrir()


func _actualizar_estacion() -> void:
	var estacion := Contenido.obtener_estacion(EstadoPartida.capitulo_actual)
	if estacion.is_empty():
		_estacion.text = "Expreso Saudade · En la vía"
		_nombre_fondo.text = ""
	else:
		_estacion.text = "Expreso Saudade · Parada: %s" % estacion.get("nombre", "")
		_nombre_fondo.text = str(estacion.get("nombre", ""))


func _unhandled_input(evento: InputEvent) -> void:
	# Los paneles abiertos consumen Esc antes; si llega aquí, se abre la pausa.
	if evento.is_action_pressed("ui_cancel") and not _menu_pausa.esta_abierto():
		get_viewport().set_input_as_handled()
		_menu_pausa.abrir()


# --- Avisos breves ---------------------------------------------------------------------

func _al_descubrir_vocablo(id_vocablo: String) -> void:
	var vocablo: Dictionary = Contenido.vocabulario.get(id_vocablo, {})
	_avisar("Nuevo en el cuaderno: %s" % vocablo.get("pt", id_vocablo))


func _al_desbloquear_recuerdo(id_recuerdo: String) -> void:
	var recuerdo: Dictionary = Contenido.recuerdos.get(id_recuerdo, {})
	_avisar("Recuerdo desbloqueado: %s" % recuerdo.get("titulo", id_recuerdo))


func _al_cambiar_vinculo(id_personaje: String, _valor: int, diferencia: int) -> void:
	if diferencia == 0:
		return
	var sentido := "mejora" if diferencia > 0 else "empeora"
	_avisar("Tu vínculo con %s %s (%+d)" % [Contenido.nombre_personaje(id_personaje), sentido, diferencia])


func _avisar(texto: String) -> void:
	_cola_avisos.append(texto)
	if not _mostrando_aviso:
		_mostrar_siguiente_aviso()


func _mostrar_siguiente_aviso() -> void:
	if _cola_avisos.is_empty():
		_mostrando_aviso = false
		return
	_mostrando_aviso = true
	_aviso.text = _cola_avisos[0]
	_cola_avisos.remove_at(0)
	var tween := create_tween()
	tween.tween_property(_aviso, "modulate:a", 1.0, 0.2)
	tween.tween_interval(DURACION_AVISO)
	tween.tween_property(_aviso, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_mostrar_siguiente_aviso)
