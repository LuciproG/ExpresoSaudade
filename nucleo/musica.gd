extends AudioStreamPlayer
## Música de fondo: suena en bucle desde el arranque y sigue al cambiar de escena.
## «Narcoleptic» de DJXenon (Newgrounds), licencia CC BY-NC-SA 3.0.

const PISTA := "res://audio/musica/Narcoleptic.ogg"
## Por debajo del volumen elegido por el jugador, para que acompañe sin tapar la lectura.
const ATENUACION_DB := -16.0


func _ready() -> void:
	var pista := load(PISTA) as AudioStreamOggVorbis
	pista.loop = true
	stream = pista
	bus = &"Musica"
	volume_db = ATENUACION_DB
	# Sigue sonando con el juego en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	play()


## Soltar la pista al cerrar evita que Godot avise de recursos sin liberar.
func _exit_tree() -> void:
	stop()
	stream = null
