class_name PlayerCursor
extends RefCounted

## Hardware cursors use a common 32px canvas. Restore the system arrow over UI.
enum Shape { SYSTEM, HAND, SWORD, AIM, BLOCKED }
const HOTSPOTS := [Vector2.ZERO, Vector2(7, 3), Vector2(3, 3), Vector2(16, 16), Vector2(16, 16)]
const ICONS: Array[Texture2D] = [
	null,
	preload("res://art/cursors/hand.svg"),
	preload("res://art/cursors/sword.svg"),
	preload("res://art/cursors/aim.svg"),
	preload("res://art/cursors/blocked.svg"),
]

var shape := Shape.SYSTEM

func show(next: Shape) -> void:
	if next == shape:
		return
	shape = next
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(ICONS[next], Input.CURSOR_ARROW, HOTSPOTS[next])
