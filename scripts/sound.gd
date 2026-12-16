extends AudioStreamPlayer
# All audio is synthesised here: engine, brake hiss, UI click, music.
var rpm := 0.0
var load_on := 0.0
var braking := false
var music := true
var click := 0.0
var t := 0.0
var phase := 0.0

func _ready() -> void:
	var g := AudioStreamGenerator.new()
	g.mix_rate = 22050
	g.buffer_length = 0.15
	stream = g
	play()

func _process(_d: float) -> void:
	var pb: AudioStreamGeneratorPlayback = get_stream_playback()
	var notes := [220.0, 277.2, 329.6, 440.0, 196.0, 246.9, 293.7, 392.0]
	for i in pb.get_frames_available():
		t += 1.0 / 22050.0
		phase = fmod(phase + (45.0 + rpm * 130.0) / 22050.0, 1.0)
		var v := (sin(phase * TAU) + 0.5 * sin(phase * TAU * 2.0) + 0.25 * sin(phase * TAU * 3.0)) * (0.07 + 0.07 * load_on)
		if braking:
			v += randf_range(-0.05, 0.05)
		if music:
			v += sin(t * TAU * notes[int(t * 3.0) % 8]) * 0.05 * (1.0 - fmod(t * 3.0, 1.0))
		if click > 0.0:
			click -= 1.0 / 22050.0
			v += sin(t * TAU * 900.0) * 0.2
		pb.push_frame(Vector2(v, v))
