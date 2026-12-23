extends AudioStreamPlayer

# Local to the room so a scene change also cancels pending dialogue.
const GAINS := {6: 0.0, 7: 4.0, 8: 5.0, 9: 4.0}
var _mix: StringName
var _fade: Tween
var _busy := false
var _pending := {}

func _ready() -> void:
	_mix = "AlpineBed_%s" % get_instance_id()
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, _mix)

func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(_mix)
	if index > 0:
		AudioServer.remove_bus(index)

func soften_during_speech(bed: AudioStreamPlayer) -> void:
	bed.bus = _mix

func _duck(db: float, duration: float) -> void:
	if _fade:
		_fade.kill()
	var index := AudioServer.get_bus_index(_mix)
	_fade = create_tween()
	_fade.tween_method(_set_gain, AudioServer.get_bus_volume_db(index), db, duration)

func _set_gain(db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_mix), db)

func cue(number: int, delay: float, during_cinematic := false) -> void:
	var flag := "heard_alpine_%d" % number
	if GameState.has_flag(flag) or _pending.has(number):
		return
	var path := "res://assets/audio/voiceline%d.mp3" % number
	if not ResourceLoader.exists(path):
		return
	_pending[number] = true
	await get_tree().create_timer(delay, false).timeout
	var player := get_parent().get_node("Player") as PlayerController
	while _busy or GameState.is_reading_note or (player.controls_locked and not during_cinematic):
		await get_tree().create_timer(.2, false).timeout
	_pending.erase(number)
	if GameState.is_transitioning or (number == 6 and GameState.has_flag("ticket_punched")):
		return
	stream = load(path) as AudioStream
	if not stream:
		return
	_busy = true
	GameState.set_flag(flag)
	volume_db = GAINS[number]
	_duck(-4.0, .28)
	play()
	preload("res://scripts/ui/refuge_subtitles.gd").new().follow(self,number)
	await finished
	_duck(0.0, .95)
	await get_tree().create_timer(5.0, false).timeout
	_busy = false

