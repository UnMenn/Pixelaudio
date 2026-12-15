extends Node

const GALLERY_ITEM = preload("res://Scenes/saved_painting.tscn")

@onready var grid_container: GridContainer = $ScrollContainer/GridContainer

func _ready() -> void:
	generate_gallery()
	
func generate_gallery() -> void:
	grid_container.columns = 2
	
	for colors in GameManager.saved_paintings:
		var item = GALLERY_ITEM.instantiate()
	
		grid_container.add_child(item)
		item.set_painting(colors)
	
	print("Children created: ", grid_container.get_child_count())

func _on_exit_pressed() -> void:
	GameManager.open_game()
