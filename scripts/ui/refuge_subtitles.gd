extends CanvasLayer

# Cue times follow the recordings, including breaths before the first words.
const CUES := {
	1: [[1.14, "Last ride up… and I barely made it."]],
	2: [[1.38, "Look at those lights coming up through the snow."],
		[4.64, "Almost makes you forget how far up this wire goes."]],
	3: [[0., "Wind’s picking up early."],
		[1.64, "Forecast said the storm wouldn’t hit till eleven."]],
	4: [[1.86, "God… I hate that sound."]],
	5: [[.82, "All right. Just grab the keys, check the refuge,"],
		[4.53, "and catch the twenty-two forty back down."], [7.03, "Simple."]],
	6: [[0., "Hello? Anybody here?"]],
	7: [[0., "I’ll bring it back. I promise."]],
	8: [[0., "Five fifteen… and it’s already buried under all that snow."]],
	9: [[0., "He wrote, “Don’t wait for him.”"], [3.66, "Then who’s up there ringing it?"]],
}

var label := Label.new()
var speaker: AudioStreamPlayer
var cues: Array
var next := 0

func _init() -> void:
	name = "RefugeLine"
	layer = 101
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_color_override("font_color",Color(.94,.9,.8))
	add_child(label)
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 180
	label.offset_right = -180
	label.offset_top = -184
	label.offset_bottom = -124

func _ready() -> void:
	# The persistent tower and gate lines use their own completion timers.
	set_process(speaker != null)

func follow(source: AudioStreamPlayer, number: int) -> void:
	# Local voices are cancelled when their scene exits. Keep their captions local too.
	speaker = source
	cues = CUES[number]
	speaker.add_child(self)
	speaker.finished.connect(_end, CONNECT_ONE_SHOT)
	_process(0.)

func _process(_delta: float) -> void:
	var position := speaker.get_playback_position()
	while next < cues.size() and position >= cues[next][0]:
		label.text = cues[next][1]
		next += 1
	if next == cues.size():
		set_process(false)

func _end() -> void:
	hide()
	queue_free()

