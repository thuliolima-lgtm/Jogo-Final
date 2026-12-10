@tool
extends Node

## Garante que a prévia apareça no editor e nunca interfira na partida.
func _enter_tree() -> void:
	var parent := get_parent()
	if parent is CanvasItem:
		(parent as CanvasItem).visible = Engine.is_editor_hint()
