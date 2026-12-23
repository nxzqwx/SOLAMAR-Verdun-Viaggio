extends Area3D
class_name Interactable

## Minimalist diegetic world interactable (prompts strictly "INTERACT" — never spoils puzzle solutions).

signal activated

@export var prompt_label: String = "INTERACT"
@export var is_note: bool = false
@export var note_title: String = ""
@export_multiline var note_body: String = ""
@export var whisper_text: String = ""
@export var whisper_duration: float = 3.2
@export var sfx_path: String = "res://assets/audio/sfx_paper_rustle.wav"
@export var sfx_volume_db: float = -6.0
@export var set_story_flag: String = ""
@export var target_scene_path: String = ""
@export var target_spawn_id: String = ""

func interact() -> void:
	activated.emit()
	if sfx_path != "":
		AudioManager.play_sfx(sfx_path, sfx_volume_db, 0.95, 1.05)
	if set_story_flag != "":
		GameState.set_flag(set_story_flag, true)
	if target_scene_path != "":
		GameState.transition_to_scene(target_scene_path, target_spawn_id)
		return
	if is_note:
		GameState.open_note(note_title, note_body)
	elif whisper_text != "":
		GameState.request_whisper(whisper_text, whisper_duration)
