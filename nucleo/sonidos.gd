extends Node
## Efectos de sonido (bus «SFX»): Sonidos.reproducir("clic") busca res://audio/sfx/clic.ogg.
##
## También pone solo el clic a todos los botones, el aviso grave a las ventanas de
## confirmación y lleva un sonido de ambiente en bucle (el tren, la estática de la TV).
## Los créditos de cada archivo están en audio/LEEME.txt y en la pantalla de créditos.

const CARPETA := "res://audio/sfx/"
## Reproductores a la vez; si se llenan, el sonido más viejo se corta.
const CANALES := 8
const ATENUACION_AMBIENTE_DB := -10.0
const FUNDIDO_AMBIENTE := 0.8
## Un botón con este meta no suena al pulsarlo (ya tiene su propio sonido).
const SIN_CLIC := &"sin_clic"

var _canales: Array[AudioStreamPlayer] = []
var _siguiente_canal := 0
var _ambiente: AudioStreamPlayer
var _id_ambiente := ""
var _tween_ambiente: Tween


func _ready() -> void:
	# Los menús de pausa también suenan.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in CANALES:
		var canal := AudioStreamPlayer.new()
		canal.bus = &"SFX"
		add_child(canal)
		_canales.append(canal)
	_ambiente = AudioStreamPlayer.new()
	_ambiente.bus = &"SFX"
	add_child(_ambiente)
	get_tree().node_added.connect(_al_anadir_nodo)


static func existe(id: String) -> bool:
	return ResourceLoader.exists(CARPETA + id + ".ogg")


func reproducir(id: String, volumen_db := 0.0) -> void:
	if not existe(id):
		push_error("Sonidos: no existe «%s%s.ogg»." % [CARPETA, id])
		return
	var canal := _canales[_siguiente_canal]
	_siguiente_canal = (_siguiente_canal + 1) % CANALES
	canal.stream = load(CARPETA + id + ".ogg")
	canal.volume_db = volumen_db
	canal.play()


## Sonido de fondo en bucle; "" lo apaga. Pedir el que ya suena no lo reinicia.
func ambiente(id: String) -> void:
	if id == _id_ambiente:
		return
	_id_ambiente = id
	if _tween_ambiente:
		_tween_ambiente.kill()
	_tween_ambiente = create_tween()
	if _ambiente.playing:
		_tween_ambiente.tween_property(_ambiente, "volume_db", -60.0, FUNDIDO_AMBIENTE)
	_tween_ambiente.tween_callback(_cambiar_ambiente.bind(id))
	if id != "":
		_tween_ambiente.tween_property(_ambiente, "volume_db", ATENUACION_AMBIENTE_DB, FUNDIDO_AMBIENTE)


func _cambiar_ambiente(id: String) -> void:
	_ambiente.stop()
	_ambiente.stream = null
	if id == "" or not existe(id):
		return
	var pista := load(CARPETA + id + ".ogg") as AudioStreamOggVorbis
	pista.loop = true
	_ambiente.stream = pista
	_ambiente.volume_db = -60.0
	_ambiente.play()


func _al_anadir_nodo(nodo: Node) -> void:
	# Un nodo que se saca y se vuelve a meter en el árbol solo se conecta una vez.
	if nodo.has_meta(&"_sonidos"):
		return
	if nodo is BaseButton or nodo is ConfirmationDialog:
		nodo.set_meta(&"_sonidos", true)
	if nodo is BaseButton:
		nodo.pressed.connect(_al_pulsar_boton.bind(nodo))
	elif nodo is ConfirmationDialog:
		nodo.about_to_popup.connect(reproducir.bind("aviso"))


func _al_pulsar_boton(boton: BaseButton) -> void:
	if not boton.has_meta(SIN_CLIC):
		reproducir("clic")


## Soltar las pistas al cerrar evita que Godot avise de recursos sin liberar.
func _exit_tree() -> void:
	for canal in _canales + [_ambiente]:
		canal.stop()
		canal.stream = null
