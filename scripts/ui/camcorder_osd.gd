extends Control
class_name CamcorderOSD

## Renders authentic late-90s VCR OSD Mono pixel-grid typography at crisp integer scale.

@export var lines: PackedStringArray = PackedStringArray([
	"PLAY",
	"00:27:04",
	"NOV. 19, 1999",
])
@export var text_color: Color = Color(0.42, 1.0, 0.48, 0.96)
@export var shadow_color: Color = Color(0.02, 0.10, 0.03, 0.88)
@export var pixel_scale: int = 4
@export var margin_left: int = 44
@export var margin_bottom: int = 38

const GLYPHS: Dictionary = {
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
	"3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
	":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
	".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
	",": ["00000", "00000", "00000", "00000", "00100", "00100", "01000"],
	" ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}

var _tex_rect: TextureRect = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	rebuild_osd()

func show_station_time(beat: String, day := 23) -> void:
	# Earlier rooms still supply their original January 23 beats on backtracking.
	if day > GameState.station_day or (day == GameState.station_day and beat > GameState.station_time):
		GameState.station_day = day
		GameState.station_time = beat
	lines = PackedStringArray(["PLAY", GameState.station_time, "01.%02d.1999" % GameState.station_day])
	rebuild_osd()

func rebuild_osd() -> void:
	if _tex_rect == null:
		_tex_rect = TextureRect.new()
		_tex_rect.name = "OSDTexture"
		_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tex_rect)

	var max_chars: int = 1
	for line: String in lines:
		if line.length() > max_chars:
			max_chars = line.length()

	var char_w: int = 6
	var line_h: int = 10
	var img_w: int = max_chars * char_w + 4
	var img_h: int = lines.size() * line_h + 4
	var img: Image = Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Draw dark drop shadow (+1,+1) then bright phosphor green glyphs
	for pass_idx: int in range(2):
		var col: Color = shadow_color if pass_idx == 0 else text_color
		var ox: int = 2 if pass_idx == 0 else 1
		var oy: int = 2 if pass_idx == 0 else 1
		for li: int in range(lines.size()):
			var line_str: String = lines[li].to_upper()
			for ci: int in range(line_str.length()):
				var ch: String = line_str.substr(ci, 1)
				var rows_var: Variant = GLYPHS.get(ch, GLYPHS[" "])
				var rows: Array = rows_var
				for ry: int in range(rows.size()):
					var row_str: String = String(rows[ry])
					for rx: int in range(row_str.length()):
						if row_str.substr(rx, 1) == "1":
							var px: int = ox + ci * char_w + rx
							var py: int = oy + li * line_h + ry
							if px >= 0 and px < img_w and py >= 0 and py < img_h:
								img.set_pixel(px, py, col)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_rect.texture = tex
	var disp_w: float = float(img_w * pixel_scale)
	var disp_h: float = float(img_h * pixel_scale)
	_tex_rect.custom_minimum_size = Vector2(disp_w, disp_h)
	_tex_rect.size = Vector2(disp_w, disp_h)
	_tex_rect.position = Vector2(float(margin_left), 960.0 - float(margin_bottom) - disp_h)
