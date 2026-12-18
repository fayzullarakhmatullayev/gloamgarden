class_name Audio
extends RefCounted
## Static, null-safe bridge to the `Sfx` autoload.
##
## Unit tests and headless tool scripts run without the autoload tree, so game
## code never calls `Sfx` directly — it goes through these helpers, which simply
## do nothing when the director is absent.


static func _director(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_node_or_null("/root/Sfx")


static func sfx(node: Node, sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var d := _director(node)
	if d != null:
		d.play(sound, volume_db, pitch)


static func ui(node: Node, sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var d := _director(node)
	if d != null:
		d.play_ui(sound, volume_db, pitch)


static func music(node: Node, on: bool = true) -> void:
	var d := _director(node)
	if d == null:
		return
	if on:
		d.start_music()
	else:
		d.stop_music()
