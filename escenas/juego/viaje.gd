extends Control
## Pantalla de juego: fondo a pantalla completa (Escenario), barra superior, reproductor de capítulos, mapa, cuaderno,
## vínculos, historial de diálogos, cierre de capítulo y menú de pausa. Coordina estas piezas, pero no contiene historia.

const DURACION_AVISO := 2.4
## Máximo de avisos esperando. Si hay más, se descartan los menos importantes y más antiguos.
const MAXIMO_AVISOS_EN_COLA := 3
## Tiempo para juntar varias palabras nuevas en un solo aviso.
const ESPERA_AGRUPAR_PALABRAS := 0.6

enum Prioridad { PALABRAS, VINCULO, RECUERDO, SISTEMA }

## Cada aviso es {"texto": String, "prioridad": Prioridad}.
var _cola_avisos: Array = []
var _mostrando_aviso := false
var _palabras_pendientes: PackedStringArray = []
var _temporizador_palabras: Timer
var _tween_aviso: Tween
var _aviso_actual: Dictionary = {}

@onready var _reproductor = %Reproductor
@onready var _estacion: Label = %Estacion
@onready var _escenario = %Escenario
@onready var _aviso: Label = %Aviso
@onready var _panel_mapa = %PanelMapa
@onready var _panel_cuaderno: PanelSuperpuesto = %PanelCuaderno
@onready var _panel_vinculos: PanelSuperpuesto = %PanelVinculos
@onready var _panel_historial: PanelSuperpuesto = %PanelHistorial
@onready var _panel_cierre = %PanelCierre
@onready var _menu_pausa = %MenuPausa


func _ready() -> void:
	%BotonMapa.pressed.connect(_panel_mapa.abrir)
	%BotonCuaderno.pressed.connect(_panel_cuaderno.abrir)
	%BotonVinculos.pressed.connect(_panel_vinculos.abrir)
	%BotonHistorial.pressed.connect(_panel_historial.abrir)
	%BotonPausa.pressed.connect(_menu_pausa.abrir)
	_reproductor.capitulo_terminado.connect(_al_terminar_capitulo)
	_reproductor.escena_cambiada.connect(_escenario.mostrar)
	_reproductor.escena_cambiada.connect(_al_cambiar_escena)
	_panel_mapa.estacion_elegida.connect(_viajar_a)
	_panel_cierre.repetir_pedido.connect(_viajar_a)
	_panel_cierre.repasar_pedido.connect(_panel_cuaderno.abrir)
	_panel_cierre.mapa_pedido.connect(_ir_al_mapa_desde_cierre)
	_panel_cierre.menu_pedido.connect(_menu_pausa.pedir_volver_al_menu)
	EstadoPartida.vocabulario_descubierto.connect(_al_descubrir_vocablo)
	EstadoPartida.recuerdo_desbloqueado.connect(_al_desbloquear_recuerdo)
	EstadoPartida.vinculo_cambiado.connect(_al_cambiar_vinculo)
	# Los minijuegos arcade se detienen mientras hay un panel abierto encima.
	for panel in _paneles():
		panel.visibility_changed.connect(_al_cambiar_paneles)
	for juego in [_reproductor.get_node("%Minijuego"), _reproductor.get_node("%Arcade")]:
		juego.visibility_changed.connect(_retirar_aviso_si_hay_minijuego)

	_temporizador_palabras = Timer.new()
	_temporizador_palabras.one_shot = true
	_temporizador_palabras.wait_time = ESPERA_AGRUPAR_PALABRAS
	_temporizador_palabras.timeout.connect(_publicar_palabras)
	add_child(_temporizador_palabras)

	# Permite probar esta escena sola con F6: si no hay partida, se empieza una nueva.
	if not EstadoPartida.en_partida:
		EstadoPartida.nueva_partida()
	var mensaje := GestorEscenas.tomar_mensaje()
	if mensaje != "":
		_avisar(mensaje, Prioridad.SISTEMA)
	_comenzar()


func _comenzar() -> void:
	if EstadoPartida.capitulo_actual != "" and Contenido.existe_capitulo(EstadoPartida.capitulo_actual):
		_reproductor.iniciar(EstadoPartida.capitulo_actual, EstadoPartida.nodo_actual)
		if EstadoPartida.en_practica():
			_avisar("Modo práctica: lo que pase no cambia tu partida.", Prioridad.SISTEMA)
	else:
		EstadoPartida.capitulo_actual = ""
		EstadoPartida.nodo_actual = ""
		_reproductor.mostrar_vacio()
		_panel_mapa.abrir()
	_actualizar_estacion()


func _viajar_a(id_estacion: String) -> void:
	_limpiar_avisos()
	EstadoPartida.iniciar_capitulo(id_estacion)
	_panel_mapa.cerrar()
	_panel_cierre.cerrar()
	_reproductor.iniciar(EstadoPartida.capitulo_actual, EstadoPartida.nodo_actual)
	if EstadoPartida.en_practica():
		_avisar("Modo práctica: lo que pase no cambia tu partida.", Prioridad.SISTEMA)
	_actualizar_estacion()


func _al_terminar_capitulo(id_capitulo: String) -> void:
	_limpiar_avisos()
	# El resumen se prepara antes de cerrar el capítulo (en práctica, el cierre restaura el estado real).
	_panel_cierre.preparar(id_capitulo)
	EstadoPartida.completar_capitulo()
	Guardado.autoguardar()
	_actualizar_estacion()
	_panel_cierre.abrir()


func _ir_al_mapa_desde_cierre() -> void:
	_panel_cierre.cerrar()
	_panel_mapa.abrir()


func _actualizar_estacion() -> void:
	var estacion := Contenido.obtener_estacion(EstadoPartida.capitulo_actual)
	if estacion.is_empty():
		_estacion.text = "Expreso Saudade · En la vía"
		_estacion.tooltip_text = ""
	else:
		var practica := " (práctica)" if EstadoPartida.en_practica() else ""
		# Sin el nombre del juego delante: con texto grande no cabía la parada.
		_estacion.text = "Parada: %s%s" % [estacion.get("nombre", ""), practica]
		# Si aun así no cabe, se corta con «…» y el texto completo queda en la descripción emergente.
		_estacion.tooltip_text = _estacion.text


## La música calla en los fondos con «silencio» (el negro y la TV del principio) y el
## ambiente sigue a la escena (el traqueteo, solo en la vía y dentro del vagón).
func _al_cambiar_escena(id_fondo: String, id_paisaje: String, _instantaneo: bool, _por_negro: bool, _rotulo: Array) -> void:
	if Contenido.obtener_fondo(id_fondo).get("silencio", false):
		Musica.silenciar()
	else:
		Musica.viaje()
	Sonidos.ambiente(Contenido.ambiente_de(id_fondo, id_paisaje))


func _exit_tree() -> void:
	Sonidos.ambiente("")


## Al cerrar la ventana se autoguarda (al volver al menú lo hace GestorEscenas.ir_al_menu).
func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST:
		Guardado.autoguardar()


func _paneles() -> Array:
	return [_panel_mapa, _panel_cuaderno, _panel_vinculos, _panel_historial, _panel_cierre]


func _input(evento: InputEvent) -> void:
	# Rueda del ratón hacia arriba = releer el historial, como en las novelas visuales.
	# Se atiende antes que la interfaz para que funcione también sobre la caja de diálogo.
	# En los minijuegos no, para no abrirlo sin querer (allí queda el botón o la tecla H).
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_WHEEL_UP:
		if not _hay_panel_abierto() and not _reproductor.minijuego_abierto():
			get_viewport().set_input_as_handled()
			_panel_historial.abrir()


func _unhandled_input(evento: InputEvent) -> void:
	# Los paneles abiertos consumen Esc antes; si llega aquí, se abre la pausa.
	if evento.is_action_pressed("ui_cancel") and not _menu_pausa.esta_abierto():
		get_viewport().set_input_as_handled()
		_menu_pausa.abrir()
	elif evento.is_action_pressed("historial") and not _hay_panel_abierto():
		get_viewport().set_input_as_handled()
		_panel_historial.abrir()


# --- Avisos breves ---------------------------------------------------------------------

## Las palabras nuevas se juntan unos instantes para mostrar un solo aviso.
func _al_descubrir_vocablo(id_vocablo: String) -> void:
	var vocablo: Dictionary = Contenido.vocabulario.get(id_vocablo, {})
	_palabras_pendientes.append(str(vocablo.get("pt", id_vocablo)))
	_temporizador_palabras.start()


func _publicar_palabras() -> void:
	if _palabras_pendientes.is_empty():
		return
	var cantidad := _palabras_pendientes.size()
	var texto := ""
	if cantidad == 1:
		texto = "Nueva palabra en el cuaderno: %s" % _palabras_pendientes[0]
	else:
		var muestra := _palabras_pendientes.slice(0, 3)
		var resto := " y %d más" % (cantidad - 3) if cantidad > 3 else ""
		texto = "%d palabras nuevas en el cuaderno: %s%s" % [cantidad, ", ".join(muestra), resto]
	_palabras_pendientes.clear()
	Sonidos.reproducir("lapiz")
	# Un aviso de palabras anterior que aún espera queda sustituido por el más reciente.
	_cola_avisos = _cola_avisos.filter(func(aviso): return aviso["prioridad"] != Prioridad.PALABRAS)
	_avisar(texto, Prioridad.PALABRAS)


func _al_desbloquear_recuerdo(id_recuerdo: String) -> void:
	var recuerdo: Dictionary = Contenido.recuerdos.get(id_recuerdo, {})
	Sonidos.reproducir("recuerdo")
	_avisar("Recuerdo desbloqueado: %s" % recuerdo.get("titulo", id_recuerdo), Prioridad.RECUERDO)


func _al_cambiar_vinculo(id_personaje: String, _valor: int, diferencia: int) -> void:
	if diferencia == 0:
		return
	var sentido := "mejora" if diferencia > 0 else "empeora"
	Sonidos.reproducir("vinculo_sube" if diferencia > 0 else "vinculo_baja")
	_avisar("Tu vínculo con %s %s" % [Contenido.nombre_personaje(id_personaje), sentido], Prioridad.VINCULO)


func _avisar(texto: String, prioridad: Prioridad) -> void:
	_cola_avisos.append({"texto": texto, "prioridad": prioridad})
	# Si la cola crece demasiado, se descarta el aviso menos importante y más antiguo.
	while _cola_avisos.size() > MAXIMO_AVISOS_EN_COLA:
		var indice_menor := 0
		for i in _cola_avisos.size():
			if _cola_avisos[i]["prioridad"] < _cola_avisos[indice_menor]["prioridad"]:
				indice_menor = i
		_cola_avisos.remove_at(indice_menor)
	if not _mostrando_aviso:
		_mostrar_siguiente_aviso()


## Un aviso a medio mostrar taparía el título del minijuego que se acaba de abrir:
## se retira y vuelve el primero a la cola, para verse al cerrar el minijuego.
func _retirar_aviso_si_hay_minijuego() -> void:
	if not _reproductor.minijuego_abierto() or not _tween_aviso or not _tween_aviso.is_running():
		return
	_tween_aviso.kill()
	_aviso.modulate.a = 0.0
	_cola_avisos.push_front(_aviso_actual)
	_mostrar_siguiente_aviso()


func _al_cambiar_paneles() -> void:
	var abierto := false
	for panel in _paneles():
		abierto = abierto or panel.visible
	_reproductor.pausar_minijuego(abierto)


func _hay_panel_abierto() -> bool:
	for panel in _paneles():
		if panel.visible:
			return true
	return _menu_pausa.esta_abierto()


func _limpiar_avisos() -> void:
	_cola_avisos.clear()
	_palabras_pendientes.clear()
	_temporizador_palabras.stop()


func _mostrar_siguiente_aviso() -> void:
	if _cola_avisos.is_empty():
		_mostrando_aviso = false
		return
	# Con un panel, la pausa o un minijuego abiertos, los avisos esperan para no tapar los títulos.
	if _hay_panel_abierto() or _reproductor.minijuego_abierto():
		_mostrando_aviso = true
		get_tree().create_timer(0.3, true).timeout.connect(_mostrar_siguiente_aviso)
		return
	_mostrando_aviso = true
	var aviso: Dictionary = _cola_avisos.pop_front()
	_aviso_actual = aviso
	_aviso.text = aviso["texto"]
	# El aviso se procesa siempre (también en pausa), así nunca se queda congelado en pantalla.
	_tween_aviso = _aviso.create_tween()
	_tween_aviso.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_aviso.tween_property(_aviso, "modulate:a", 1.0, 0.2)
	_tween_aviso.tween_interval(DURACION_AVISO)
	_tween_aviso.tween_property(_aviso, "modulate:a", 0.0, 0.3)
	_tween_aviso.tween_callback(_mostrar_siguiente_aviso)
