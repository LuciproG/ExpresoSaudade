class_name Foco
## Utilidades para mover el foco del teclado de forma segura.


## Da el foco al control en el próximo momento seguro, solo si sigue existiendo,
## está dentro del árbol y es visible (evita errores si se borró o se ocultó antes).
static func enfocar_luego(control: Control) -> void:
	var enfocar := func() -> void:
		if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
			control.grab_focus()
	enfocar.call_deferred()
