class_name Foco
## Utilidades para mover el foco del teclado de forma segura.


## Da el foco al control en el próximo momento seguro, solo si sigue existiendo,
## está dentro del árbol y es visible (evita errores si se borró o se ocultó antes).
static func enfocar_luego(control: Control) -> void:
	# Se guarda el id y no el control: si se libera antes, Godot avisaría de una captura liberada.
	var id := control.get_instance_id()
	var enfocar := func() -> void:
		var vivo := instance_from_id(id) as Control
		if vivo and vivo.is_inside_tree() and vivo.is_visible_in_tree():
			vivo.grab_focus()
	enfocar.call_deferred()
