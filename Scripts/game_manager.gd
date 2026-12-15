extends Node

@export var data: SaveData = SaveData.new()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("paint"):
		var canvas = get_tree().current_scene.get_node_or_null("%Canvas")
		
		if canvas:
			canvas.show()

func open_gallery() -> void:
	get_tree().change_scene_to_file("res://Scenes/gallery.tscn")


func open_game() -> void:
	get_tree().change_scene_to_file("res://Scenes/game.tscn")

var saved_paintings: Array = []

func save_to_gallery() -> void:
	if data.painting.colors:
		saved_paintings.append(data.painting.colors.duplicate())
