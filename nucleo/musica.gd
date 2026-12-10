extends AudioStreamPlayer
## Música de fondo por el bus «Musica»; sigue sonando al cambiar de escena y en pausa.
## El menú tiene su pista en bucle; el viaje, una lista que se repite pista tras pista.
## Todas son de DJXenon (Newgrounds), licencia CC BY-NC-SA 3.0 (ver Créditos).

const PISTA_MENU := "res://audio/musica/Fever-Dream.ogg"
const LISTA_VIAJE: Array[String] = [
	"res://audio/musica/Narcoleptic.ogg",
	"res://audio/musica/other_world.ogg",
	"res://audio/musica/Co-existence.ogg",
]
## Por debajo del volumen elegido por el jugador, para que acompañe sin tapar la lectura.
const ATENUACION_DB := -16.0
const FUNDIDO := 1.0

enum Modo { SILENCIO, MENU, VIAJE }

var modo := Modo.SILENCIO
var _indice_viaje := 0
var _tween: Tween


func _ready() -> void:
	bus = &"Musica"
	volume_db = ATENUACION_DB
	process_mode = Node.PROCESS_MODE_ALWAYS
	finished.connect(_al_terminar_pista)


func menu() -> void:
	_cambiar(Modo.MENU)


func viaje() -> void:
	_cambiar(Modo.VIAJE)


## Para los momentos que deben oírse en silencio (el negro y la TV del principio).
func silenciar() -> void:
	_cambiar(Modo.SILENCIO)


func _cambiar(nuevo: Modo) -> void:
	if nuevo == modo:
		return
	modo = nuevo
	if _tween:
		_tween.kill()
	if not playing:
		_poner_pista()
		return
	_tween = create_tween()
	_tween.tween_property(self, "volume_db", -60.0, FUNDIDO)
	_tween.tween_callback(_poner_pista)


func _poner_pista() -> void:
	stop()
	stream = null
	match modo:
		Modo.MENU:
			var pista := load(PISTA_MENU) as AudioStreamOggVorbis
			pista.loop = true
			stream = pista
		Modo.VIAJE:
			# Sin bucle: al acabar, «finished» pasa a la siguiente de la lista.
			var pista := load(LISTA_VIAJE[_indice_viaje]) as AudioStreamOggVorbis
			pista.loop = false
			stream = pista
		_:
			return
	volume_db = ATENUACION_DB
	play()


func _al_terminar_pista() -> void:
	if modo == Modo.VIAJE:
		_indice_viaje = (_indice_viaje + 1) % LISTA_VIAJE.size()
		_poner_pista()


## Soltar la pista al cerrar evita que Godot avise de recursos sin liberar.
func _exit_tree() -> void:
	if _tween:
		_tween.kill()
	stop()
	stream = null
