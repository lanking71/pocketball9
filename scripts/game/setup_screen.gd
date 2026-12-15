class_name SetupScreen
extends CanvasLayer
## 시작 화면: 인원(1~4명)과 바다 친구를 골라요. 터치와 마우스로 눌러요.
## (포켓볼 퍼팅은 9홀 고정이라 홀 수는 안 골라요. 난이도 등은 "게임 설정" 에서 바꿔요.)
## 세로 화면은 위아래로, 가로 화면(터치 모니터)은 왼쪽 인원·오른쪽 친구로 놓아요.

signal start_requested(count: int, friends: Array)
signal friend_picked(id: String)  ## 친구를 새로 골랐어요 (인사 멘트는 단계 7)
signal difficulty_picked(index: int)  ## 난이도 버튼을 눌렀어요 (main 이 게임 설정에 저장해요)

const SECTION := "pocketball"
const PANEL := Vector2(1000, 1200)
const WIDE_PANEL := Vector2(1840, 800)
const PICKED := Color(1.0, 0.85, 0.3)

var count := 2
var picked: Array[String] = []  ## 고른 친구 (1번 선수부터)
var panel := Control.new()
var count_buttons: Array[Button] = []
var friend_buttons: Array[Button] = []
var difficulty := 0  ## 지금 고른 난이도 (PocketSettings 와 같은 값)
var difficulty_buttons: Array[Button] = []
var last_button: Button
var start_button: Button
var record_label: Label
var _title: Label
var _count_question: Label
var _difficulty_question: Label
var _hint: Label
var _dim := PoolBackdrop.new()  ## 처음 메뉴 배경도 진행 화면과 같은 당구장 느낌
var home_button: Button  ## "🏠 다른 게임 고르기" (런처에서 켜졌을 때만. 아니면 null)
var _screen := Vector2(1080, 1920)
## 방금 고른 친구가 통통 튀는 시간 (친구 id -> 남은 초)
var _bounce: Dictionary = {}
const BOUNCE_SECONDS := 0.5


func _init() -> void:
	layer = 8  # 설정 버튼(9)과 설정 메뉴(10)는 이 위에 보여요
	visible = false
	_dim.show_stage = false
	_dim.show_wall = false  # 아래 금색 줄·나무 벽이 버튼을 가리지 않게
	add_child(_dim)
	panel.size = PANEL
	add_child(panel)
	_title = _label("포켓볼 퍼팅", 80, PICKED)
	_count_question = _label("몇 명이 할까요?", 36, Color.WHITE)
	for i in 4:
		count_buttons.append(_button("%d명" % (i + 1), set_count.bind(i + 1)))
	_difficulty_question = _label("공 크기(난이도)", 36, Color.WHITE)
	for i in PocketSettings.DIFFICULTIES.size():
		var d: Dictionary = PocketSettings.DIFFICULTIES[i]
		var level := _button("%s\n공 %dmm" % [d["name"], d["diameter"]], pick_difficulty.bind(i))
		level.add_theme_font_size_override("font_size", 42)
		difficulty_buttons.append(level)
	_hint = _label("", 32, Color(0.75, 0.9, 1.0))
	for id in SeaFriends.IDS:
		var button := _button("", toggle.bind(id))
		button.draw.connect(_draw_friend.bind(button, id))
		button.set_meta("sfx", "bubble")  # 친구를 고를 때는 "퐁"
		friend_buttons.append(button)
	record_label = _label("", 34, Color(0.75, 0.9, 1.0))
	last_button = _button("지난번 그대로", use_last)
	start_button = _button("▶  게임 시작", start)
	_arrange(false)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 52)
	button.pressed.connect(action)
	panel.add_child(button)
	return button


## 고른 친구는 노란 테두리와 "몇 번" 인지 보여 줘요.
func _draw_friend(button: Button, id: String) -> void:
	var number := picked.find(id)
	if number >= 0:
		button.draw_rect(Rect2(Vector2.ZERO, button.size), Color(PICKED, 0.25))
		button.draw_rect(Rect2(Vector2.ZERO, button.size), PICKED, false, 6.0)
	var r := minf(button.size.x * 0.27, button.size.y * 0.24)
	var hop := 0.0
	if _bounce.has(id):  # 방금 골랐으면 통통 튀어요
		var k: float = 1.0 - float(_bounce[id]) / BOUNCE_SECONDS
		hop = absf(sin(k * PI * 2.0)) * (1.0 - k) * button.size.y * 0.16
	SeaFriends.draw(button, id, Vector2(button.size.x / 2.0, button.size.y * 0.45 - hop), r, "happy" if number >= 0 else "idle")
	var title: String = SeaFriends.NAMES[id] + ("" if number < 0 else " %d번" % (number + 1))
	button.draw_string_outline(ThemeDB.fallback_font, Vector2(0, button.size.y - 16.0), title, HORIZONTAL_ALIGNMENT_CENTER, button.size.x, 32, 8, Color.BLACK)
	button.draw_string(ThemeDB.fallback_font, Vector2(0, button.size.y - 16.0), title, HORIZONTAL_ALIGNMENT_CENTER, button.size.x, 32, Color.WHITE)


## 지난번에 고른 인원·홀 수로 열어요. 친구는 새로 골라요 (또는 "지난번 그대로").
func open() -> void:
	count = clampi(int(SettingsStore.get_value(SECTION, "players", 2)), 1, 4)
	picked.clear()
	visible = true
	_refresh()


func saved_friends() -> Array:
	var value = SettingsStore.get_value(SECTION, "friends", [])
	if not (value is Array):
		return []
	return value.filter(func(id): return id in SeaFriends.IDS)


## 친구를 누르면 고르고, 다시 누르면 빼요. 1명일 때는 바로 바꿔 골라요.
func toggle(id: String) -> void:
	var had := id in picked
	if had:
		picked.erase(id)
	elif picked.size() < count:
		picked.append(id)
	elif count == 1:
		picked.assign([id])
	_refresh()
	if not had and id in picked:
		_bounce[id] = BOUNCE_SECONDS
		friend_picked.emit(id)


## 지난번 친구 그대로 (같은 인원일 때만 버튼이 보여요)
func use_last() -> void:
	var last := saved_friends()
	if last.size() == count:
		picked.assign(last)
		_refresh()


## 난이도 버튼: 눌러서 고르면 게임 설정(F2 와 같은 값)에 저장돼요
func pick_difficulty(index: int) -> void:
	difficulty = index
	_refresh()
	difficulty_picked.emit(index)


## 게임 설정(F2 등)에서 난이도가 바뀌었을 때 버튼 색만 맞춰요
func set_difficulty(index: int) -> void:
	difficulty = index
	_refresh()


func set_count(value: int) -> void:
	count = value
	if picked.size() > count:
		picked.resize(count)
	_refresh()


func start() -> void:
	if picked.size() != count:
		return
	SettingsStore.set_values(SECTION, {"players": count, "friends": Array(picked)})
	visible = false
	start_requested.emit(count, Array(picked))


func _refresh() -> void:
	for i in 4:
		count_buttons[i].modulate = PICKED if count == i + 1 else Color.WHITE
	for button in friend_buttons:
		button.queue_redraw()
	for i in difficulty_buttons.size():
		difficulty_buttons[i].modulate = PICKED if difficulty == i else Color.WHITE
	last_button.visible = saved_friends().size() == count
	start_button.disabled = picked.size() != count
	_hint.text = "치는 순서대로 바다 친구를 골라 주세요 (%d / %d)" % [picked.size(), count]
	var best := int(SettingsStore.get_value(SECTION, "best_solo", 0))
	record_label.text = "" if count != 1 else ("혼자 연습 최고 기록: 아직 없어요" if best == 0 else "혼자 연습 9홀 최고 기록: %d타" % best)


## 매트 맞추기를 하는 동안은 잠깐 비켜서, 모니터의 안내 글이 보이게 해요.
func set_peek(peek: bool) -> void:
	_dim.visible = not peek
	if home_button:
		home_button.visible = not peek
	panel.visible = not peek


## 화면 가운데에 맞춰 놓아요. 가로가 넓은 화면(터치 모니터)은 넓은 배치를 써요.
## 런처에서 켜졌을 때만 왼쪽 위에 큰 🏠 버튼을 붙여요. 쪽지가 없으면 아무것도 안 해요.
func add_home_button() -> void:
	if home_button:
		return
	home_button = LauncherLink.add_home_button(self, Rect2(30, 20, 520, 100))
	if home_button:
		home_button.add_theme_font_size_override("font_size", 38)
		_place_home()


func _place_home() -> void:
	if home_button:
		# 설정 버튼(가로 화면은 오른쪽 위)과 겹치지 않게 왼쪽 위에 둬요
		home_button.position = Vector2(30, 20)
		home_button.size = Vector2(minf(520.0, _screen.x - 60.0), 100)


func fit(screen: Vector2) -> void:
	_screen = screen
	_dim.set_layout(screen, Rect2(0, 0, 1, 1))
	_place_home()
	var wide := screen.x > screen.y
	_arrange(wide)
	var size := WIDE_PANEL if wide else PANEL
	var factor := minf(screen.x / size.x, (screen.y - 260.0) / size.y)  # 위(🏠)와 아래(설정 버튼) 자리를 남겨요
	panel.scale = Vector2(factor, factor)
	panel.position = Vector2((screen.x - size.x * factor) / 2.0, 110.0 if wide else maxf(120.0, (screen.y - size.y * factor) / 2.0 - 60.0))


func _arrange(wide: bool) -> void:
	panel.size = WIDE_PANEL if wide else PANEL
	var column := 880.0 if wide else 1000.0  # 인원·난이도를 놓는 칸의 너비
	_place(_title, Rect2(0, 0, panel.size.x, 110))
	_place(_count_question, Rect2(0, 110, column, 50))
	for i in 4:
		_place(count_buttons[i], Rect2(10 + i * column / 4.0, 165, column / 4.0 - 20, 100))
	# 인원 줄 아래: 난이도 버튼 3개 (크게)
	_place(_difficulty_question, Rect2(0, 285, column, 50))
	var level_w := (column - 20.0) / 3.0
	for i in difficulty_buttons.size():
		_place(difficulty_buttons[i], Rect2(10 + i * level_w, 340, level_w - 12.0, 130))
	if wide:
		_place(_hint, Rect2(920, 110, 920, 50))
		_place(record_label, Rect2(0, 500, column, 50))
	else:
		_place(_hint, Rect2(0, 495, 1000, 50))
		_place(record_label, Rect2(0, 1010, 1000, 50))
	for i in friend_buttons.size():
		var at := Vector2(i % 4, floorf(i / 4.0))
		_place(friend_buttons[i], Rect2(Vector2(920, 165) + at * Vector2(232, 235), Vector2(222, 225)) if wide
			else Rect2(Vector2(15, 550) + at * Vector2(245, 225), Vector2(235, 215)))
	# 지난번 그대로 / 게임 시작: 맨 아래에 크게 (가로는 친구 줄 아래, 세로는 친구 줄 아래)
	_place(last_button, Rect2(920, 650, 380, 130) if wide else Rect2(10, 1060, 470, 130))
	_place(start_button, Rect2(1320, 650, 520, 130) if wide else Rect2(500, 1060, 490, 130))


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func _process(delta: float) -> void:
	if _bounce.is_empty():
		return
	for id in _bounce.keys():
		_bounce[id] -= delta
		if _bounce[id] <= 0.0:
			_bounce.erase(id)
	for button in friend_buttons:
		button.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		start()
