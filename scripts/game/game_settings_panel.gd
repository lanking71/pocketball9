class_name GameSettingsPanel
extends PanelContainer
## 터치 모니터용 "게임 설정" 칸. 손가락으로 누르기 쉬운 큰 버튼 4개 (누를 때마다 다음 값으로).
## 지금 값이 버튼 글자에 보여요 (예: "난이도: 아마추어").

## 버튼을 눌렀어요 (key = PocketSettings.KEYS 중 하나)
signal cycle_pressed(key: String)

var _buttons := {}
var _note := Label.new()


func _init() -> void:
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.16, 0.1, 0.97)
	style.border_color = Color(1, 0.85, 0.4)
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var title := Label.new()
	title.text = "게임 설정 (누르면 바뀌어요)"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for key in PocketSettings.KEYS:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 120)
		button.add_theme_font_size_override("font_size", 44)
		button.pressed.connect(func(): cycle_pressed.emit(key))
		box.add_child(button)
		_buttons[key] = button
	_note.add_theme_font_size_override("font_size", 26)
	_note.add_theme_color_override("font_color", Color(0.8, 0.9, 0.8))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.text = "난이도는 홀 도중에 바꾸면 다음 홀부터 적용돼요"
	box.add_child(_note)
	var close := Button.new()
	close.text = "닫기"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(0, 100)
	close.add_theme_font_size_override("font_size", 44)
	close.pressed.connect(func(): visible = false)
	box.add_child(close)


## 버튼 글자를 지금 설정으로 고쳐요
func refresh(settings: PocketSettings) -> void:
	for key in _buttons:
		(_buttons[key] as Button).text = settings.button_text(key)
