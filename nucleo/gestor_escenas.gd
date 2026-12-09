extends Node
## Navegación entre las pantallas principales y acciones que cruzan varias de ellas
## (empezar, cargar, volver al menú y borrar todos los datos).

const ESCENA_MENU := "res://escenas/menus/menu_principal.tscn"
const ESCENA_VIAJE := "res://escenas/juego/viaje.tscn"

## Mensaje que la próxima pantalla mostrará al abrirse (por ejemplo, «Partida cargada»).
var _mensaje_pendiente := ""


## Antes de salir se autoguarda la partida en curso. Tras «Borrar todos los datos» ya no hay
## partida y no se guarda nada. (Al cargar otra partida no se autoguarda: se pisaría el
## autoguardado con la partida recién cargada.)
func ir_al_menu(mensaje := "") -> void:
	Guardado.autoguardar()
	_cambiar_a(ESCENA_MENU, mensaje)


func ir_al_viaje(mensaje := "") -> void:
	_cambiar_a(ESCENA_VIAJE, mensaje)


func nuevo_viaje() -> void:
	EstadoPartida.nueva_partida()
	ir_al_viaje()


## Carga una ranura y, si funciona, abre el viaje. Devuelve el resultado de Guardado.cargar().
func cargar_partida(ranura: int) -> Dictionary:
	var resultado := Guardado.cargar(ranura)
	if resultado["ok"]:
		ir_al_viaje(resultado["mensaje"])
	return resultado


## Elimina partidas y preferencias, restablece los ajustes y vuelve al menú principal.
func borrar_todos_los_datos() -> void:
	Guardado.borrar_todos_los_datos()
	Preferencias.restablecer()
	EstadoPartida.reiniciar()
	ir_al_menu("Se borraron todos los datos del juego y se restablecieron los ajustes.")


## Devuelve el mensaje pendiente y lo vacía.
func tomar_mensaje() -> String:
	var mensaje := _mensaje_pendiente
	_mensaje_pendiente = ""
	return mensaje


func _cambiar_a(ruta: String, mensaje: String) -> void:
	_mensaje_pendiente = mensaje
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(ruta)
