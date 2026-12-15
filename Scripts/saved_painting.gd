extends Control

@onready var painting_sprite: TextureRect = $Painting
@onready var frame: TextureButton = $Frame

var colors_global: Array

func set_painting(colors: Array) -> void:
	colors_global = colors
	var grid_size = int(sqrt(colors.size()))
	
	var image = Image.create(
		grid_size,
		grid_size,
		false,
		Image.FORMAT_RGBA8
	)
	
	for y in range(grid_size):
		for x in range(grid_size):
			var index = x + (y * grid_size)
			image.set_pixel(x, y, colors[index])
	
	painting_sprite.texture = ImageTexture.create_from_image(image)


func _on_frame_pressed() -> void:
	GameManager.data.painting.load_to_grid(colors_global)
	GameManager.open_game()
