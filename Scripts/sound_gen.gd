extends AudioStreamPlayer

var FREQUENCY = 440.0 # A4 note
const SAMPLE_RATE = 44100.0
const AMPLITUDE = 0.5
const BPM = 120.0
const BEATS_PER_COLUMN = 4

var samples_per_column = int(SAMPLE_RATE * (60.0 / BPM) * BEATS_PER_COLUMN)

# C, C#, D, D#, E, F, F#, G, G#, A, A#, B
const NOTES = [
	"C", "C#", "D", "D#", "E", "F",
	"F#", "G", "G#", "A", "A#", "B"
]

const NOTE_TO_FREQ = {
	"C": 16.35, "C#": 17.32, "D": 18.35, "D#": 19.45, "E": 20.60, "F": 21.83,
	"F#": 23.12, "G": 24.50, "G#": 25.96, "A": 27.50, "A#": 29.14, "B": 30.87
}

var playback: AudioStreamGeneratorPlayback
var current_column = 0
var sample_counter = 0

var active_oscillators: Array = []

var is_sequencing = false

var current_colors: Array = []
var current_grid_size = 0

func _ready():
	var generator = AudioStreamGenerator.new()
	generator.mix_rate = SAMPLE_RATE
	generator.buffer_length = 0.1

	stream = generator
	play()

	playback = get_stream_playback()

func _process(_delta):
	if playback == null:
		return
	
	var frames_available = playback.get_frames_available()
	
	for i in range(frames_available):
		var sample = 0.0
	
		if is_sequencing:
			sample = generate_audio_sample()
	
			sample_counter += 1
	
			if sample_counter >= samples_per_column:
				sample_counter = 0
				advance_column()
	
		playback.push_frame(Vector2(sample, sample))	

func color_to_pitch(color: Color) -> float:
	# Map hue to 48 semitones (4 octaves).
	var semitones = roundi(color.h * 48.0)
	# Start at MIDI C1 (24).
	var midi = 24 + semitones
	var note_index = posmod(midi, 12)
	var octave = floori(float(midi) / 12.0) - 1
	var note = NOTES[note_index]
	return NOTE_TO_FREQ[note] * pow(2.0, octave)


func color_to_wave(color: Color) -> String:
	var saturation = color.s

	if saturation < 0.25:
		return "Sine"
	elif saturation < 0.50:
		return "Square"
	elif saturation < 0.75:
		return "Sawtooth"
	else:
		return "Triangle"


# Adds random noice to a wave, White noise Pink noise Brown noise
var brown_noise = 0.0

var pink_b0 = 0.0
var pink_b1 = 0.0
var pink_b2 = 0.0
var pink_b3 = 0.0
var pink_b4 = 0.0
var pink_b5 = 0.0
var pink_b6 = 0.0

func color_to_noise(color: Color) -> String:
	var value = color.v
	
	if value < 0.25:
		return "None"
	elif value < 0.50:
		return "White"
	elif value < 0.75:
		return "Pink"
	else:
		return "Brown"

func generate_white_noise() -> float:
	return randf_range(-1.0, 1.0)

func generate_pink_noise() -> float:
	var white = randf_range(-1.0, 1.0)
	
	pink_b0 = 0.99886 * pink_b0 + white * 0.0555179
	pink_b1 = 0.99332 * pink_b1 + white * 0.0750759
	pink_b2 = 0.96900 * pink_b2 + white * 0.1538520
	pink_b3 = 0.86650 * pink_b3 + white * 0.3104856
	pink_b4 = 0.55000 * pink_b4 + white * 0.5329522
	pink_b5 = -0.7616 * pink_b5 - white * 0.0168980
	
	var pink = (
		pink_b0 + pink_b1 + pink_b2 +
		pink_b3 + pink_b4 + pink_b5 +
		pink_b6 + white * 0.5362
	)
	
	pink_b6 = white * 0.115926
	
	return pink * 0.11

func generate_brown_noise() -> float:
	var white = randf_range(-1.0, 1.0)
	
	brown_noise += white * 0.02
	brown_noise = clampf(brown_noise, -1.0, 1.0)
	
	return brown_noise

func generate_noise(noise_type: String) -> float:
	match noise_type:
		"White":
			return generate_white_noise()
		
		"Pink":
			return generate_pink_noise()
		
		"Brown":
			return generate_brown_noise()
	
	return 0.0


func color_to_duration(color: Color) -> float:
	var alpha = color.a
	
	if alpha == 0.0:
		return 0.0
	elif alpha <= 0.25:
		return 0.125
	elif alpha <= 0.50:
		return 0.25
	elif alpha <= 0.75:
		return 0.5
	else:
		return 2.0

func duration_to_samples(duration: float) -> int:
	return roundi(duration * SAMPLE_RATE)

func get_column_sound_data(column: int, colors: Array, grid_size: int) -> Array:
	var sounds = []
	
	for row in range(grid_size):
		var index = row * grid_size + column
		var color = colors[index]
	
		var duration = color_to_duration(color)
		
		if duration == 0.0:
			continue
	
		var pitch = color_to_pitch(color)
		var wave = color_to_wave(color)
		var noise = color_to_noise(color)
	
		sounds.append({
			"frequency": pitch,
			"wave": wave,
			"noise": noise,
			"duration": duration_to_samples(duration)
		})

	return sounds

func create_oscillators(sound_data: Array) -> Array:
	var oscillators = []
	
	for sound in sound_data:
		oscillators.append({
			"frequency": sound.frequency,
			"wave": sound.wave,
			"noise": sound.noise,
			"duration": sound.duration,
			"sample_counter": 0,
			"phase": 0.0
		})
	
	return oscillators


func generate_audio_sample() -> float:
	if active_oscillators.is_empty():
		return 0.0

	var mixed_sample = 0.0
	var active_count = 0

	for i in range(active_oscillators.size()):
		var oscillator = active_oscillators[i]
		if oscillator.sample_counter >= oscillator.duration:
			continue
		
		var frequency = oscillator.frequency
		var wave = oscillator.wave
		var phase = oscillator.phase
		var noise_sample = generate_noise(oscillator.noise)
		
		# Generate waveform sample.
		var sample = 0.0
		
		match wave:
			"Sine":
				sample = sin(phase)
		
			"Square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
		
			"Sawtooth":
				sample = 2.0 * (phase / TAU) - 1.0
		
			"Triangle":
				sample = 1.0 - 4.0 * absf(
					(phase / TAU) - 0.5
				)
		
		sample += noise_sample * 0.15
		mixed_sample += sample
		
		active_count += 1
		# Advance oscillator phase.
		phase += TAU * frequency / SAMPLE_RATE
		active_oscillators[i].phase = fposmod(phase, TAU)
		
		active_oscillators[i].sample_counter += 1
	
	if active_count == 0:
		return 0.0
	# Normalize the mixed signal.
	mixed_sample /= active_oscillators.size()

	return mixed_sample * AMPLITUDE

func advance_column():
	current_column += 1

	if current_column >= current_grid_size:
		is_sequencing = false
		active_oscillators.clear()
		print("Sequence finished!")
		return

	var sound_data = get_column_sound_data(
		current_column,
		current_colors,
		current_grid_size
	)

	active_oscillators = create_oscillators(sound_data)

func _on_play_pressed() -> void:
	var colors = GameManager.data.painting.colors
	
	if colors.is_empty():
		print("No painting data!")
		return
	
	current_colors = colors
	current_grid_size = GameManager.data.GRID_SIZE
	
	current_column = 0
	sample_counter = 0
	
	var sound_data = get_column_sound_data(
		current_column,
		current_colors,
		current_grid_size
	)
	
	active_oscillators = create_oscillators(sound_data)
	
	is_sequencing = true


func _on_stop_pressed() -> void:
	is_sequencing = false
	active_oscillators.clear()
	current_column = 0
	sample_counter = 0
