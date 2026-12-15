extends Node

func _on_gallery_pressed() -> void:
	GameManager.open_gallery()


func _on_save_pressed() -> void:
	GameManager.save_to_gallery()
