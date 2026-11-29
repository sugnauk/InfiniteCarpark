extends Node

const ROAD = preload("res://audio/tarmac.wav")
const EFFECTS := {
	"indicator": preload("res://audio/indicator.wav"),
	"pump": preload("res://audio/pump.wav"),
	"till": preload("res://audio/till.wav"),
	"catch": preload("res://audio/catch.wav"),
	"classic": preload("res://audio/classic.wav"),
	"coach": preload("res://audio/coach.wav"),
	"build": preload("res://audio/build.wav"),
	"tow": preload("res://audio/tow.wav"),
}
var ambience := 0.5
var effects := 0.5
var road := AudioStreamPlayer.new()
var one_shot := AudioStreamPlayer.new()
var audible := true

func _ready() -> void:
	add_child(road)
	add_child(one_shot)
	var loop := ROAD.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = 6 * loop.mix_rate
	road.stream = loop
	one_shot.max_polyphony = 3
	refresh()
	if DisplayServer.get_name() != "headless":
		road.play()

func refresh() -> void:
	road.volume_db = linear_to_db(maxf(0.0001, ambience)) - 12.0
	one_shot.volume_db = linear_to_db(maxf(0.0001, effects)) - 9.0
	road.stream_paused = not audible or ambience <= 0.0
	if not audible or effects <= 0.0:
		one_shot.stop()

func play_cue(cue: String) -> void:
	if not audible or effects <= 0.0 or DisplayServer.get_name() == "headless":
		return
	one_shot.stream = EFFECTS[cue]
	one_shot.play()
