extends Control

var GRID_SIZE: int = GameManager.data.GRID_SIZE
var active_color: Color = Color(0,0,0)
var is_painting = false

var http_request: HTTPRequest
const API_URL = ""

@onready var grid_container: GridContainer = $CenterContainer/PanelContainer/MarginContainer/VSplitContainer/Drawing/GridContainer
@onready var color_picker_button: ColorPickerButton = $CenterContainer/PanelContainer/MarginContainer/VSplitContainer/Drawing/ColorPickerButton
@onready var painting: Node2D = $"../../Painting"
@onready var audio_stream_player: AudioStreamPlayer = $"../../AudioStreamPlayer"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	generate_grid()
	color_picker_button.color = active_color

func generate_grid() -> void:
	grid_container.columns = GRID_SIZE
	
	for i in range(GRID_SIZE*GRID_SIZE):
		# No es necesario usar TextureButton, cambiar a textura
		var cell = TextureButton.new()
		
		cell.custom_minimum_size = Vector2(16,16)
		cell.stretch_mode = TextureButton.STRETCH_SCALE
		cell.ignore_texture_size = true
		
		cell.texture_normal = load("res://Sprites/square.png")
		cell.modulate = Color(1,1,1)
		
		grid_container.add_child(cell)

func get_selected_cell_pos():
	# Convert mouse position to grid-local coordinates
	var local_pos = grid_container.get_local_mouse_position()

	# Get the size of each cell
	var cell_size = grid_container.get_child(0).size
	# Calculate column and row
	var column = int(local_pos.x / cell_size.x)
	var row = int(local_pos.y / cell_size.y)
	# Check boundaries
	if column < 0 or column >= GRID_SIZE:
		return null
	if row < 0 or row >= GRID_SIZE:
		return null
	# Calculate the corresponding child index
	var index = row * GRID_SIZE + column
	return grid_container.get_child(index) as TextureButton

func change_cell_color(row: int, column: int, color: Color) -> void:
	if row < 0 or row >= GRID_SIZE:
		return
	if column < 0 or column >= GRID_SIZE:
		return
	
	var index = row * GRID_SIZE + column
	var cell = grid_container.get_child(index) as TextureButton
	
	cell.modulate = color

func get_triadic(color: Color) -> Color:
	var offset = 1.0 / 3.0 if randf() < 0.5 else 2.0 / 3.0
	var h = fposmod(color.h + offset, 1.0)

	return Color.from_hsv(h, color.s, color.v, color.a)

func get_monochrome(color: Color) -> Color:
	var h = color.h
	var s = color.s
	var v = color.v

	# Alternate between saturation and value
	if randf() < 0.5:
		s = clampf(s + randf_range(-0.2, 0.2), 0.0, 1.0)
	else:
		v = clampf(v + randf_range(-0.2, 0.2), 0.0, 1.0)
	
	return Color.from_hsv(h, s, v, color.a)


func get_complementary(color: Color) -> Color:
	var h = fposmod(color.h + 0.5, 1.0)
	return Color.from_hsv(h, color.s, color.v, color.a)


func get_analagous(color: Color) -> Color:
	var offset: float
	
	if randf() < 0.5:
		# Move 30 degrees clockwise
		offset = 1.0 / 12.0
	else:
		# Move 30 degrees counterclockwise
		offset = -1.0 / 12.0
	
	var h = fposmod(color.h + offset, 1.0)
	
	return Color.from_hsv(h, color.s, color.v, color.a)


func change_color_from_neigh(index: int, prev_index: int):
				# Check up
			var scheme = randi_range(0,2)
			var color: Color
			var prev_cell = grid_container.get_child(prev_index) as TextureButton
	
			var prev_color: Color = prev_cell.modulate
			match scheme:
				0:
					color = get_monochrome(prev_color)
				1:
					color = get_complementary(prev_color)
				2:
					color = get_analagous(prev_color)
			
			var cell = grid_container.get_child(index) as TextureButton
			cell.modulate = color


func get_hue_distance(a: Color, b: Color) -> float:
	var distance = absf(a.h - b.h)
	return minf(distance, 1.0 - distance)


func get_next_color(above: Color, left: Color) -> Color:
	var hue_distance = get_hue_distance(above, left)
	var saturation_distance = absf(above.s - left.s)
	var value_distance = absf(above.v - left.v)

	# Both colors are practically identical
	if hue_distance < 0.05 \
	and saturation_distance < 0.1 \
	and value_distance < 0.1:
		return get_triadic(above)

	# Similar hues, different saturation
	if hue_distance < 0.08 and saturation_distance > 0.2:
		return get_monochrome(above)

	# Similar hues, different brightness
	if hue_distance < 0.08 and value_distance > 0.2:
		return get_monochrome(above)

	# Similar hues, but some variation
	if hue_distance < 0.12:
		return get_analagous(above)

	# Different hues, similar saturation and brightness
	if saturation_distance < 0.15 and value_distance < 0.15:
		return get_complementary(above)

	# Both colors are very different
	return get_monochrome(
		above if randf() < 0.5 else left
	)



func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and self.is_visible_in_tree():
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			is_painting = true
			
			var selected_cell = get_selected_cell_pos()
			if selected_cell:
				selected_cell.modulate = active_color
				
		if event.button_index == MOUSE_BUTTON_LEFT and !event.pressed:
			is_painting = false
			
	if event is InputEventMouseMotion and is_painting:
		var selected_cell = get_selected_cell_pos()
		if selected_cell and !selected_cell.modulate.is_equal_approx(active_color):
			selected_cell.modulate = active_color


func _on_color_picker_button_color_changed(color: Color) -> void:
	active_color = color
	# var p = audio_stream_player.color_to_note(active_color)


func _on_save_pressed() -> void:
	GameManager.data.painting.create_from_grid(grid_container.get_children())
	painting.apply_texture()
	self.hide()


func _on_reset_pressed() -> void:
	# Inicializar el arreglo colors con gridsize y todo blanco
	if GameManager.data.painting.colors.size() > 0:
		GameManager.data.painting.load_to_grid(grid_container.get_children())


func _on_random_pressed() -> void:
	for column in range(GRID_SIZE):
		for row in range(GRID_SIZE):
			if row == 0 and column == 0:
				var hue = randf()
				change_cell_color(row, column, Color.from_hsv(hue, 1.0, 1.0))
				continue
			
			var index = row * GRID_SIZE + column
			var up = (row-1) * GRID_SIZE + column
			if column == 0:
				# Check above cell
				change_color_from_neigh(index, up)
				continue
			
			#acá tienes que checar arriba e izquierda
			var left = index-1
			if row == 0:
				change_color_from_neigh(index, left)
				continue
			
			var left_cell = grid_container.get_child(left) as TextureButton
			var above_cell = grid_container.get_child(up) as TextureButton
			
			var left_color = left_cell.modulate
			var above_color = above_cell.modulate
			
			var cell = grid_container.get_child(index) as TextureButton
			var color = get_next_color(above_color, left_color)
			
			cell.modulate = color
			
	GameManager.data.painting.create_from_grid(grid_container.get_children())
	painting.apply_texture()
