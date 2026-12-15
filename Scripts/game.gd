extends Node

@onready var input: LineEdit = $CanvasLayer/Input
@onready var painting: Node2D = $Painting

var http_request: HTTPRequest
const API_URL = "https://jo9ymrkwnj.execute-api.us-east-2.amazonaws.com"
var current_request_type: String = ""

func _ready() -> void:
	http_request = HTTPRequest.new()
	add_child(http_request)
	
	http_request.request_completed.connect(
		_on_share_request_completed
	)

func _on_share_request_completed(
	result: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray
) -> void:

	var response_text = body.get_string_from_utf8()

	# Check network-level errors
	if result != HTTPRequest.RESULT_SUCCESS:
		print("Network error: ", result)
		return

	# Parse JSON
	var response = JSON.parse_string(response_text)

	if response == null:
		print("Invalid JSON response: ", response_text)
		return

	# Handle POST
	if current_request_type == "POST":

		if response_code != 201:
			print("Error sharing: ", response)
			return

		var share_url = response.get("share_url", "")
		var painting_id = response.get("painting_id", "")
		DisplayServer.clipboard_set(painting_id)

		print("Painting ID copied: ", painting_id)

		print("Successfully shared: ", share_url)

	# Handle GET
	elif current_request_type == "GET":

		if response_code != 200:
			print("Error loading painting: ", response)
			return

		print("Painting successfully retrieved!")

		apply_shared_painting(response)

func serialize_painting() -> Dictionary:
	var colors_result: Array = []
	
	for color in GameManager.data.painting.colors:
		colors_result.append(color.to_html(false))
	
	return {
		"grid_size": GameManager.data.GRID_SIZE,
		"colors": colors_result
	}

func share_painting() -> void:
	current_request_type = "POST"

	var painting_data = serialize_painting()
	var json_body = JSON.stringify(painting_data)

	var error = http_request.request(
		API_URL + "/painting",
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		json_body
	)

	if error != OK:
		print("Error sending painting: ", error)

func load_shared_painting(painting_id: String) -> void:
	current_request_type = "GET"

	var url = API_URL + "/paintings/" + painting_id

	var error = http_request.request(
		url,
		["Content-Type: application/json"],
		HTTPClient.METHOD_GET
	)

	if error != OK:
		print("Could not start request: ", error)
	


func apply_shared_painting(data: Dictionary) -> void:
	var colors: Array = data["colors"]
	var grid_size: int = int(data["grid_size"])
	
	# Validate dimensions
	if grid_size != GameManager.data.GRID_SIZE:
		print("Incompatible grid size")
		return
	
	if colors.size() != grid_size * grid_size:
		print("Invalid painting dimensions")
		return
	
	# Convert received hex strings into Color objects
	var new_colors: Array[Color] = []
	
	for hex_color in colors:
		if not hex_color is String:
			print("Invalid color data")
			return
	
		new_colors.append(
			Color.from_string(hex_color, Color.WHITE)
		)
	
	# Update painting resource
	GameManager.data.painting.colors = new_colors

	# Update the visual representation
	painting.apply_texture()
	
func _on_gallery_pressed() -> void:
	GameManager.open_gallery()


func _on_save_pressed() -> void:
	GameManager.save_to_gallery()


func _on_share_pressed() -> void:
	share_painting()


func _on_import_pressed() -> void:
	input.show()

func _on_input_text_submitted(new_text: String) -> void:
	load_shared_painting(new_text)
	input.hide()
