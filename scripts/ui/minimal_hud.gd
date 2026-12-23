extends Control
class_name MinimalHUD

## Strict Solamar '99 minimalist HUD:
## - NO crosshair in normal gameplay
## - Clean "INTERACT" hover prompt only
## - Brief poetic whisper line & warm aged-amber parchment note card (2-4 lines max)
## - Strictly node-bound Tweens (zero freed-lambda timers)

var _prompt_box: PanelContainer = null
var _prompt_label: Label = null
var _prompt_text := "INTERACT"
var _whisper_label: Label = null
var _note_backdrop: ColorRect = null
var _note_title: Label = null
var _note_body: Label = null

var _prompt_tween: Tween = null
var _whisper_tween: Tween = null
var _note_tween: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	GameState.gamepad_changed.connect(_refresh_prompt)

	if not GameState.note_state_changed.is_connected(_on_note_state_changed):
		GameState.note_state_changed.connect(_on_note_state_changed)
	if not GameState.status_whisper_requested.is_connected(_on_whisper_requested):
		GameState.status_whisper_requested.connect(_on_whisper_requested)

func bind_player(player: PlayerController) -> void:
	if player != null and not player.hover_changed.is_connected(_on_hover_changed):
		player.hover_changed.connect(_on_hover_changed)

func _build_ui() -> void:
	# 1. Minimalist INTERACT prompt (centered slightly below screen middle — NO crosshair!)
	_prompt_box = PanelContainer.new()
	_prompt_box.name = "InteractPromptBox"
	_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.06, 0.06, 0.05, 0.72)
	pstyle.border_color = Color(0.84, 0.78, 0.64, 0.55)
	pstyle.set_border_width_all(1)
	pstyle.set_corner_radius_all(2)
	pstyle.content_margin_left = 14
	pstyle.content_margin_right = 14
	pstyle.content_margin_top = 5
	pstyle.content_margin_bottom = 5
	_prompt_box.add_theme_stylebox_override("panel", pstyle)
	_prompt_box.modulate.a = 0.0
	add_child(_prompt_box)
	_prompt_box.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_box.offset_left = -58.0
	_prompt_box.offset_right = 58.0
	_prompt_box.offset_top = 56.0
	_prompt_box.offset_bottom = 86.0
	_prompt_box.custom_minimum_size = Vector2(116.0, 30.0)

	_prompt_label = Label.new()
	_prompt_label.text = "INTERACT"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80, 0.96))
	_prompt_label.add_theme_font_size_override("font_size", 16)
	_prompt_box.add_child(_prompt_label)

	# 2. Subtle poetic whisper line near bottom-center
	_whisper_label = Label.new()
	_whisper_label.name = "WhisperLabel"
	_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_whisper_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_whisper_label)
	_whisper_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_whisper_label.offset_left = 220.0
	_whisper_label.offset_right = -220.0
	_whisper_label.offset_top = -126.0
	_whisper_label.offset_bottom = -64.0
	_whisper_label.add_theme_color_override("font_color", Color(0.94, 0.90, 0.80, 0.96))
	_whisper_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.02, 0.92))
	_whisper_label.add_theme_constant_override("shadow_offset_x", 2)
	_whisper_label.add_theme_constant_override("shadow_offset_y", 2)
	_whisper_label.add_theme_font_size_override("font_size", 20)
	_whisper_label.modulate.a = 0.0

	# 3. High-contrast warm aged-amber parchment note overlay
	_note_backdrop = ColorRect.new()
	_note_backdrop.name = "NoteBackdrop"
	_note_backdrop.color = Color(0.02, 0.02, 0.02, 0.52)
	_note_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_backdrop.visible = false
	_note_backdrop.modulate.a = 0.0
	add_child(_note_backdrop)
	_note_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(540.0, 260.0)
	var paper_style: StyleBoxFlat = StyleBoxFlat.new()
	paper_style.bg_color = Color(0.84, 0.76, 0.60, 0.98)
	paper_style.border_color = Color(0.30, 0.22, 0.14, 0.92)
	paper_style.set_border_width_all(3)
	paper_style.set_corner_radius_all(3)
	paper_style.content_margin_left = 34
	paper_style.content_margin_right = 34
	paper_style.content_margin_top = 28
	paper_style.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", paper_style)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	_note_title = Label.new()
	_note_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_title.add_theme_color_override("font_color", Color(0.16, 0.11, 0.07, 1.0))
	_note_title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_note_title)

	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)

	_note_body = Label.new()
	_note_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_body.add_theme_color_override("font_color", Color(0.18, 0.13, 0.08, 1.0))
	_note_body.add_theme_font_size_override("font_size", 19)
	vbox.add_child(_note_body)

func _on_hover_changed(active: bool, prompt_text: String) -> void:
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	if active:
		_prompt_text = prompt_text if prompt_text != "" else "INTERACT"
		_refresh_prompt(GameState.using_gamepad)
	_prompt_tween = create_tween()
	_prompt_tween.tween_property(_prompt_box, "modulate:a", 1.0 if active else 0.0, 0.14)

func _refresh_prompt(gamepad: bool) -> void:
	_prompt_label.text = ("[X]  " if gamepad else "") + _prompt_text

func _on_whisper_requested(text: String, duration: float) -> void:
	if _whisper_tween != null and _whisper_tween.is_valid():
		_whisper_tween.kill()
	_whisper_label.text = text
	_whisper_tween = create_tween()
	_whisper_tween.tween_property(_whisper_label, "modulate:a", 1.0, 0.25)
	_whisper_tween.tween_interval(maxf(0.8, duration))
	_whisper_tween.tween_property(_whisper_label, "modulate:a", 0.0, 0.45)

func set_note_handwriting() -> void:
	var handwriting := SystemFont.new()
	handwriting.font_names = PackedStringArray(["Segoe Print","Bradley Hand","Ink Free"])
	_note_body.add_theme_font_override("font",handwriting)

func _on_note_state_changed(is_open: bool, title: String, body: String) -> void:
	if _note_tween != null and _note_tween.is_valid():
		_note_tween.kill()
	if is_open:
		_note_title.text = title
		_note_body.text = body
		_note_backdrop.visible = true
		_note_tween = create_tween()
		_note_tween.tween_property(_note_backdrop, "modulate:a", 1.0, 0.18)
	else:
		_note_tween = create_tween()
		_note_tween.tween_property(_note_backdrop, "modulate:a", 0.0, 0.16)
		_note_tween.tween_callback(_hide_note_backdrop)

func _hide_note_backdrop() -> void:
	_note_backdrop.visible = false
