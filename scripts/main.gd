extends Node2D
## 퍼팅 게임의 "껍데기" 예요. 화면, 볼트래커, 매트 맞추기, 설정, 소리를 이어 줘요.
## 게임 규칙은 여기 말고 scripts/game/ 에 있어요. 새 게임은 아래 GAME 한 줄만 바꾸면 돼요.
##   1번 화면 (MatWindow, 프로젝터 → 매트)  2번 화면 (이 창, 모니터)  3번 화면 (터치, 있으면)

## ▼ 새 게임을 만들면 이 줄을 바꿔요
const GAME := preload("res://scripts/game/pocketball_game.gd")

const KEYS_HELP := "R: 다시 하기  C: 매트 맞추기  K: 모서리 표시  S: 소리  V: 음성  F11: 시험  F2: 설정"
const MISS_INFO_SECONDS := 6.0

var display := DisplaySettings.new()
var mat_window := MatWindow.new()
var mat_view := MatView.new()
var game: MatGame = GAME.new()
var ball_trail := BallTrail.new()
var ball_marker := BallMarker.new()
var input_source := InputSource.new()
var mouse_simulator := MouseSimulator.new()
var tracker_client := GolfTrackerClient.new()
var calibration := MatCalibration.new()
var sounds := SoundBoard.new()
var voice_bank := VoiceBank.new()
var announcer := Announcer.new()
var control_window := ControlWindow.new()
var settings_menu := SettingsMenu.new()
var backdrop := MonitorBackdrop.new()

var title_label := Label.new()
var info_label := Label.new()
var tracker_label := Label.new()
var help_label := Label.new()
var touch_layer := CanvasLayer.new()
var status_label := RichTextLabel.new()  ## 사람 칸·스코어카드 (게임에 status_bbcode() 가 있을 때만)
var player_buttons: Array[Button] = []
var quit_button := Button.new()
var game_settings_button := Button.new()
var game_settings_panel := GameSettingsPanel.new()
var settings_label := Label.new()  ## 모니터 위쪽 작은 글자: 지금 설정
var _f2_rows := {}  ## F2 설정 화면에 끼운 게임 설정 칸들 (key -> OptionButton)
var balls_label := RichTextLabel.new()  ## 남은 공 줄 (게임에 balls_bbcode() 가 있을 때만)
var restart_button := Button.new()
var settings_button := Button.new()
## 🏠 다른 게임 고르기 버튼 (런처에서 켜졌을 때만 있어요. 아니면 null)
var home_button: Button
## 처음 메뉴에서 3분 동안 안 만지면 끄는 감시자 (런처에서 켜졌을 때만. 아니면 null)
var launcher_idle: LauncherIdle
var _notice_layer := CanvasLayer.new()
var _log_warning := Label.new()
var _miss_info := Label.new()
var _miss_tween: Tween

var _control_on := false
var _tracker_text := ""
var _stop_line := ""
var _full_window_applied := -1


func _ready() -> void:
	_build_mat()
	_build_monitor()
	display.load_saved()
	settings_menu.setup(display)
	settings_menu.voice_bank = voice_bank
	settings_menu.applied.connect(_on_display_settings_applied)
	settings_menu.calibrate_requested.connect(_toggle_calibration)
	settings_menu.corner_marks_requested.connect(_toggle_corner_marks)
	settings_menu.reset_requested.connect(_reset_display_settings)
	settings_menu.settings_restored.connect(func(): get_tree().reload_current_scene.call_deferred())
	_connect_signals()
	tracker_client.shot_log.status_changed.connect(_show_log_status)
	_show_log_status()
	title_label.text = game.title()
	info_label.text = "공을 쳐 주세요 (매트 창을 클릭해도 돼요)"
	_setup_launcher()
	_update_balls_label()
	_apply_window_mode.call_deferred()


func _exit_tree() -> void:
	# 런처 도구가 이 창의 함수를 붙잡고 있으면 끝날 때 문제가 생겨요. 놓아 줘요.
	LauncherLink.clear_before_quit()
	LauncherLink.press_sound = Callable()


## 런처에서 켜졌을 때(--from-launcher)만 🏠 버튼과 자동 종료가 생겨요. 쪽지가 없으면 아무것도 안 해요.
## 끄는 순서: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기 (LauncherLink.quit_to_launcher 가 이 순서대로 해요)
func _setup_launcher() -> void:
	LauncherLink.clear_before_quit()  # 장면을 다시 불러와도 예전 등록이 남지 않게
	LauncherLink.on_before_quit(display.save)
	LauncherLink.on_before_quit(tracker_client.close)
	LauncherLink.press_sound = func(): sounds.play("select")
	home_button = LauncherLink.add_home_button(touch_layer, Rect2(0, 0, 100, 100))
	# 예시 게임은 처음 메뉴가 없어서 "항상 true" 자리표시를 써요.
	# 새 게임에서는 "처음 메뉴가 보일 때만 true" 를 돌려주게 바꿔요. 게임을 하는 중에는 false 여야 세지 않아요.
	launcher_idle = LauncherLink.watch_idle(self, func() -> bool: return true)


func _build_mat() -> void:
	add_child(mat_window)
	mat_window.add_child(mat_view)
	mat_window.add_child(game)
	mat_window.add_child(ball_trail)
	ball_marker.z_index = 10
	mat_window.add_child(ball_marker)
	# 매트 mm → 화면 픽셀 번역기. 저장해 둔 모서리가 있으면 불러와요.
	var mapping := MatMapping.new(Vector2(mat_window.mat_size))
	mapping.load_saved()
	tracker_client.mapping = mapping
	game.mapping = mapping
	mapping.changed.connect(game.relayout)
	if game.has_signal("monitor_changed"):
		game.connect("monitor_changed", _on_game_monitor_changed)
	mat_view.set_mapping(mapping)
	game.relayout()
	input_source.add_child(mouse_simulator)
	input_source.add_child(tracker_client)
	mat_window.add_child(input_source)
	mat_window.add_child(calibration)
	mat_window.window_input.connect(_on_window_input)


func _build_monitor() -> void:
	add_child(backdrop)
	for label in [title_label, info_label, tracker_label, help_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = true  # 안 그러면 글씨 칸이 아래로 늘어나요
		add_child(label)
	status_label.bbcode_enabled = true
	status_label.scroll_active = false
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.add_theme_font_size_override("normal_font_size", 30)
	add_child(status_label)
	balls_label.bbcode_enabled = true
	balls_label.scroll_active = false
	balls_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balls_label.add_theme_font_size_override("normal_font_size", 40)
	add_child(balls_label)
	title_label.add_theme_font_size_override("font_size", 64)
	title_label.add_theme_color_override("font_color", Color(1, 0.86, 0.42))
	info_label.add_theme_font_size_override("font_size", 56)
	tracker_label.add_theme_font_size_override("font_size", 22)
	help_label.add_theme_font_size_override("font_size", 22)
	help_label.text = KEYS_HELP
	add_child(sounds)
	add_child(voice_bank)
	add_child(announcer)
	# 터치 모니터에는 키보드가 없으니 큰 버튼을 둬요
	touch_layer.layer = 9
	add_child(touch_layer)
	for pair in [[restart_button, "↻  다시 하기", _restart], [settings_button, "⚙  설정", settings_menu.open]]:
		var button: Button = pair[0]
		button.text = pair[1]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 46)
		button.pressed.connect(pair[2])
		touch_layer.add_child(button)
	# 사람 수 1~4명 버튼, 그만두기 (임시: 캐릭터 고르기는 단계 5)
	for count in range(1, 5):
		var button := Button.new()
		button.text = "%d명" % count
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 40)
		button.pressed.connect(_on_player_count_pressed.bind(count))
		touch_layer.add_child(button)
		player_buttons.append(button)
	quit_button.text = "✕ 그만두기"
	quit_button.focus_mode = Control.FOCUS_NONE
	quit_button.add_theme_font_size_override("font_size", 40)
	quit_button.pressed.connect(_on_quit_pressed)
	touch_layer.add_child(quit_button)
	game_settings_button.text = "🎱 게임 설정"
	game_settings_button.focus_mode = Control.FOCUS_NONE
	game_settings_button.add_theme_font_size_override("font_size", 40)
	game_settings_button.pressed.connect(func(): game_settings_panel.visible = not game_settings_panel.visible)
	touch_layer.add_child(game_settings_button)
	game_settings_panel.cycle_pressed.connect(func(key: String):
		sounds.play("select")
		game.call("cycle_setting", key))
	touch_layer.add_child(game_settings_panel)
	settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_label.add_theme_font_size_override("font_size", 24)
	settings_label.add_theme_color_override("font_color", Color(0.8, 0.95, 0.8))
	add_child(settings_label)
	add_child(settings_menu)
	_extend_settings_menu()
	control_window.visible = false
	add_child(control_window)
	control_window.window_input.connect(_on_window_input)
	# 안내 글씨 층 (로그 실패 경고, 빗나감 확인)
	_notice_layer.layer = 100
	_notice_layer.follow_viewport_enabled = true  # 세로 모니터용 90° 돌리기를 같이 따라가요
	add_child(_notice_layer)
	for label in [_log_warning, _miss_info]:
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		_notice_layer.add_child(label)
	_log_warning.add_theme_color_override("font_color", Color(1, 0.75, 0.3))
	_log_warning.position = Vector2(12, 4)
	_miss_info.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_miss_info.visible = false


func _connect_signals() -> void:
	tracker_client.connection_changed.connect(_on_tracker_connection_changed)
	calibration.finished.connect(_on_calibration_finished)
	calibration.mode_changed.connect(_show_calibration_help)
	calibration.align_pressed.connect(_toggle_align)
	input_source.ball_stopped.connect(_on_ball_stopped)
	input_source.ball_lost.connect(_on_ball_lost)
	input_source.stop_seen.connect(_on_stop_seen)
	input_source.notice.connect(func(text):
		if not calibration.active:
			info_label.text = text)
	input_source.ball_track_started.connect(func(_s): ball_trail.start(); mat_view.clear_stop())
	input_source.ball_moved.connect(func(point, _s): ball_trail.add_point(point))
	input_source.ball_path.connect(func(path, _s): ball_trail.finish(path))
	input_source.ball_track_cancelled.connect(func(_s): ball_trail.clear())


# ---------- 게임 흐름 ----------

func _on_ball_stopped(point: Vector2, source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()
	if source == "마우스":
		ball_marker.show_at(point)  # 진짜 공은 매트 위에 있으니 마우스일 때만 그려요
	var mm := tracker_client.mapping.pixel_to_mm(point)
	_show_result(game.ball_stopped(point, mm), mm)


func _on_ball_lost(_source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()
	_show_result(game.ball_lost(), tracker_client.last_seen_mm)


func _show_result(result: Dictionary, mm: Vector2) -> void:
	var hit: bool = result.get("hit", false)
	info_label.text = result.get("text", "")
	_update_balls_label()
	sounds.play("win" if hit else "miss")
	_stop_line += " → " + ("맞음" if hit else "빗나감")
	_update_tracker_label()
	if not hit:
		_show_miss_info(mm, result.get("nearest", ""))


## 빗나감 확인용: 로그에는 항상 남기고, F2 에서 켜 두면 화면에도 잠깐 보여 줘요
func _show_miss_info(mm: Vector2, nearest: String) -> void:
	var text := "빗나감 확인"
	if mm.x >= 0:
		text += " · 멈춘(마지막으로 본) 자리 (%.0f, %.0f)mm" % [mm.x, mm.y]
	if nearest != "":
		text += "\n" + nearest
	tracker_client.note(text.replace("\n", " · "))
	if not bool(SettingsStore.get_value("tracker", "miss_info", true)):
		return
	_miss_info.text = text
	_miss_info.visible = true
	if _miss_tween:
		_miss_tween.kill()
	_miss_tween = create_tween()
	_miss_tween.tween_interval(MISS_INFO_SECONDS)
	_miss_tween.tween_callback(_miss_info.hide)


## 남은 공 줄 (들어간 공은 흐리게)
func _update_balls_label() -> void:
	balls_label.visible = game.has_method("balls_bbcode")
	if balls_label.visible:
		balls_label.text = game.call("balls_bbcode")
	status_label.visible = game.has_method("status_bbcode")
	if status_label.visible:
		status_label.text = game.call("status_bbcode")
	var has_players := game.has_method("set_player_count")
	for i in player_buttons.size():
		player_buttons[i].visible = has_players
		var on: bool = has_players and game.get("player_count") == i + 1
		player_buttons[i].text = ("●%d명" if on else "%d명") % (i + 1)
	quit_button.visible = game.has_method("quit_match")
	game_settings_button.visible = game.has_method("set_setting")
	_sync_game_settings_ui()


## F2 설정 화면에 게임 설정 4칸을 끼워요. (scripts/core 는 안 고치고, 만들어진 메뉴 안에 칸만 더해요)
func _extend_settings_menu() -> void:
	if not game.has_method("set_setting") or settings_menu._info_check == null:
		return
	var box: Container = settings_menu._info_check.get_parent()
	var at: int = settings_menu._info_check.get_index() + 1
	var head := settings_menu._label("게임 설정 (포켓볼)", 32, Color(1, 0.85, 0.4))
	box.add_child(head)
	box.move_child(head, at)
	at += 1
	var rows := {
		"difficulty": ["난이도 (공 크기)", PocketSettings.DIFFICULTIES.map(func(d): return "%s (공 지름 %d mm)" % [d["name"], d["diameter"]])],
		"beginner": ["초보 모드 (8번 일찍 = 파울만)", ["끔", "켬"]],
		"streak": ["한 차례 최대 연속", PocketSettings.STREAKS.map(func(n): return "제한 없음" if n == 0 else "%d번" % n)],
		"free_mode": ["프리볼 방식", PocketSettings.FREE_MODES]}
	for key in PocketSettings.KEYS:
		var choice := OptionButton.new()
		for item in rows[key][1]:
			choice.add_item(item)
		choice.item_selected.connect(func(index: int): game.call("set_setting", key, index))
		var row: Control = settings_menu._row(rows[key][0], choice)
		box.add_child(row)
		box.move_child(row, at)
		at += 1
		_f2_rows[key] = choice
	settings_menu.visibility_changed.connect(_sync_game_settings_ui)


## 게임 설정 값을 F2 칸·터치 버튼·모니터 글자에 맞춰요
func _sync_game_settings_ui() -> void:
	if not game.has_method("set_setting"):
		return
	var settings: PocketSettings = game.get("settings")
	for key in _f2_rows:
		(_f2_rows[key] as OptionButton).select(settings.value_of(key))
	game_settings_panel.refresh(settings)
	settings_label.text = game.call("settings_text")
	settings_label.visible = true


func _on_player_count_pressed(count: int) -> void:
	sounds.play("select")
	ball_trail.clear()
	ball_marker.visible = false
	mat_view.clear_stop()
	game.call("set_player_count", count)
	_update_balls_label()


func _on_quit_pressed() -> void:
	sounds.play("turn")
	ball_trail.clear()
	ball_marker.visible = false
	mat_view.clear_stop()
	game.call("quit_match")
	_update_balls_label()


## 게임이 "모니터를 바꿔 주세요" 하고 알릴 때 (스코어카드가 끝나 다음 홀로 갈 때 등)
func _on_game_monitor_changed(text: String) -> void:
	if text != "":
		info_label.text = text
	_update_balls_label()


func _restart() -> void:
	sounds.play("turn")
	ball_trail.clear()
	ball_marker.visible = false
	mat_view.clear_stop()
	game.reset()
	info_label.text = "새로 시작해요. 공을 쳐 주세요"
	_update_balls_label()


# ---------- 키보드 ----------

func _unhandled_input(event: InputEvent) -> void:
	_handle_key(event)


func _on_window_input(event: InputEvent) -> void:
	if launcher_idle and LauncherIdle.is_touch_event(event):
		launcher_idle.touch()  # 매트 창·터치 창을 만져도 "안 만졌다" 시간이 0 부터 다시 세요
	if event is InputEventKey:
		_handle_key(event)


func _handle_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F2 or (settings_menu.visible and event.keycode == KEY_ESCAPE):
		settings_menu.toggle()
		return
	if settings_menu.visible:
		return
	match event.keycode:
		KEY_F11:
			_toggle_test_mode()
		KEY_C:
			_toggle_calibration()
		KEY_K:
			_toggle_corner_marks()
		KEY_V:
			var on := announcer.toggle()
			voice_bank.set_enabled(on)
			info_label.text = "음성 안내를 켰어요" if on else "음성 안내를 껐어요"
		KEY_S:
			info_label.text = "소리 켰어요" if sounds.toggle() else "소리 껐어요"
		_:
			if calibration.active:
				_handle_calibration_key(event.keycode)
			elif event.keycode == KEY_R:
				_restart()


func _handle_calibration_key(key: Key) -> void:
	match key:
		KEY_TAB:
			if calibration.has_holes():
				calibration.toggle_mode()
			else:
				info_label.text = "볼트래커가 홀컵 자리를 안 보내서 홀컵 맞추기는 못 써요"
		KEY_BACKSPACE:
			calibration.remove_last()
		KEY_A:
			_toggle_align()
		KEY_Z:
			calibration.undo_align()


func _toggle_corner_marks() -> void:
	info_label.text = "매트에 모서리 표시를 켰어요 (K: 끄기)" if mat_view.toggle_corner_marks() else "모서리 표시를 껐어요"


# ---------- 매트 맞추기 ----------

func _toggle_calibration() -> void:
	if calibration.active:
		calibration.end()
		return
	calibration.begin(tracker_client.mapping)
	mouse_simulator.enabled = false
	input_source.accepting = false
	game.visible = false
	_show_calibration_help()


func _toggle_align() -> void:
	if calibration.can_align():
		calibration.toggle_align(display.align_trapezoid)
	else:
		info_label.text = "자동 정렬은 빨간 점이 있을 때 해요 (Tab 으로 바꿔 주세요)"


func _show_calibration_help() -> void:
	var align := "Z: 정렬 되돌리기" if calibration.can_undo_align() else "A: 자동 정렬"
	info_label.text = "매트 맞추기: 빨간 점을 매트 모서리에 맞추고 C 로 저장\n%s · Tab 바꾸기" % align


func _on_calibration_finished() -> void:
	mouse_simulator.enabled = true
	input_source.accepting = true
	game.visible = true
	info_label.text = "매트 좌표를 저장했어요"


# ---------- 상태 글씨 ----------

func _on_tracker_connection_changed(connected: bool, text: String) -> void:
	_tracker_text = text
	control_window.set_link(connected, text)
	_update_tracker_label()


func _on_stop_seen(point: Vector2, mm: Vector2, accepted: bool) -> void:
	if calibration.active:
		calibration.add_ball_stop(mm)
	var mm_text := "" if mm.x < 0 else "%d, %d mm" % [roundi(mm.x), roundi(mm.y)]
	mat_view.show_stop(point, mm_text)
	_stop_line = "마지막 멈춤: " + (mm_text if mm_text != "" else "마우스")
	if not accepted:
		_stop_line += " → 지금은 공을 받지 않아요"
	_update_tracker_label()


func _update_tracker_label() -> void:
	tracker_label.text = _tracker_text + ("" if _stop_line == "" else "\n" + _stop_line)
	# 아래 글씨를 숨겨도 설정 메뉴에서 볼 수 있어요
	settings_menu.set_status("%s\n%s\n게임 버전 %s" % [tracker_label.text, tracker_client.shot_log.status_text(), GameVersion.text()])


func _show_log_status() -> void:
	_log_warning.visible = not tracker_client.shot_log.ok
	_log_warning.text = "⚠ 궤적 기록 실패 (F2 에서 파일 경로를 확인해 주세요)"
	_update_tracker_label()


# ---------- 화면 배치 ----------

func _toggle_test_mode() -> void:
	display.test_mode = not display.test_mode
	display.save()
	_apply_window_mode()
	info_label.text = "시험 모드 (F11: 실전 모드)" if display.test_mode else "실전 모드 (F11: 시험 모드)"


func _reset_display_settings() -> void:
	display.reset_screens()
	display.save()
	_apply_window_mode()


func _on_display_settings_applied() -> void:
	display.save()
	_apply_window_mode()
	info_label.text = "화면 설정을 저장했어요 (F2: 화면 설정)"


## 저장된 화면 설정대로 창을 놓아요.
func _apply_window_mode() -> void:
	var count := DisplayServer.get_screen_count()
	var fixed := display.fixed_for(count)
	var two_screens := display.uses_two_screens(count)
	mat_window.apply_mode(display.test_mode, fixed.mat_screen, two_screens)
	mat_window.set_rotated(display.mat_rotate_180)
	var full_changed: bool = _full_window_applied != -1 and _full_window_applied != int(display.mat_full_window)
	tracker_client.mapping.set_full_window(display.mat_full_window, full_changed)
	_full_window_applied = int(display.mat_full_window)
	var portrait := display.main_is_portrait(count)
	_apply_layout(portrait, display.main_rotation(count))
	_apply_control_window(count)
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if two_screens:
		window.mode = Window.MODE_WINDOWED
		window.current_screen = fixed.main_screen
		window.mode = Window.MODE_FULLSCREEN
		return
	var screen := DisplayServer.screen_get_usable_rect(0)
	window.mode = Window.MODE_WINDOWED
	window.unresizable = false
	var size := Vector2i(540, 960) if portrait else Vector2i(960, 540)
	if not display.test_mode:
		size = Vector2i(720, 1280) if portrait else Vector2i(1280, 720)
	var max_h := screen.size.y - 80
	if size.y > max_h:
		size = Vector2i(int(size.x * float(max_h) / size.y), max_h)
	window.size = size
	window.position = screen.position + Vector2i(10, 40)


## 2번 화면 배치: 세로(1080×1920, 기본) 또는 가로(1920×1080). rotation 이 0 이 아니면 90° 돌려요.
func _apply_layout(portrait: bool, rotation: int) -> void:
	var screen := Vector2(1080, 1920) if portrait else Vector2(1920, 1080)
	var turn := Transform2D.IDENTITY
	if rotation == 0:
		get_window().content_scale_size = Vector2i(screen)
	else:
		get_window().content_scale_size = Vector2i(int(screen.y), int(screen.x))
		turn = Transform2D(PI / 2, Vector2(screen.y, 0)) if rotation > 0 else Transform2D(-PI / 2, Vector2(0, screen.x))
	get_window().canvas_transform = turn
	for layer in [settings_menu, touch_layer]:
		layer.transform = turn
	var stage: Rect2
	if portrait:
		stage = Rect2(40, 600, 1000, 480)
		_place(title_label, Rect2(40, 40, 1000, 160))
		_place(info_label, stage)
		_place(balls_label, Rect2(20, 1100, 1040, 60))
		_place(settings_label, Rect2(20, 205, 1040, 40))
		_place(status_label, Rect2(20, 1165, 1040, 240))
		_place(tracker_label, Rect2(40, 1408, 1000, 36))
		_place(help_label, Rect2(40, 1446, 1000, 36))
		_miss_info.position = Vector2(40, 1680)
	else:
		stage = Rect2(360, 280, 1200, 440)
		_place(title_label, Rect2(40, 30, 1840, 120))
		_place(info_label, stage)
		_place(balls_label, Rect2(260, 725, 1400, 52))
		_place(settings_label, Rect2(40, 150, 1840, 36))
		_place(status_label, Rect2(360, 190, 1200, 90))
		_place(tracker_label, Rect2(40, 780, 1840, 70))
		_place(help_label, Rect2(40, 860, 1840, 40))
		_miss_info.position = Vector2(60, 920)
	tracker_label.visible = display.show_info
	help_label.visible = display.show_info
	backdrop.set_layout(screen, stage)
	settings_menu.fit_screen(screen)
	_place_buttons(screen, portrait)


## 터치 창이 있으면 버튼과 설정 메뉴를 그 창으로 옮겨요.
func _apply_control_window(count: int) -> void:
	var on := display.uses_control_window(count)
	if on:
		control_window.apply_mode(display.test_mode, display.fixed_for(count).control_screen)
	else:
		control_window.visible = false
	if on != _control_on:
		for layer in [settings_menu, touch_layer]:
			layer.reparent(control_window if on else self)
		_control_on = on
	if on:
		var screen := Vector2(ControlWindow.DESIGN_SIZE)
		for layer in [settings_menu, touch_layer]:
			layer.transform = Transform2D.IDENTITY
		settings_menu.fit_screen(screen)
		_place_buttons(screen, false)


func _place_buttons(screen: Vector2, portrait: bool) -> void:
	_place_player_buttons(portrait)
	if _control_on:
		_place(restart_button, Rect2(510, 400, 900, 260))
		_place(settings_button, Rect2(660, 720, 600, 130))
		if home_button:
			_place(home_button, Rect2(560, 880, 800, 130))
	elif portrait:
		_place(restart_button, Rect2(60, 1765, 470, 130))
		_place(settings_button, Rect2(550, 1765, 470, 130))
		if home_button:
			_place(home_button, Rect2(550, 1610, 470, 100))
	elif home_button:
		# 가로 화면: 버튼 3개를 나란히
		_place(restart_button, Rect2(screen.x / 2.0 - 720, 950, 460, 100))
		_place(settings_button, Rect2(screen.x / 2.0 - 230, 950, 460, 100))
		_place(home_button, Rect2(screen.x / 2.0 + 260, 950, 460, 100))
	else:
		_place(restart_button, Rect2(screen.x / 2.0 - 480, 950, 470, 100))
		_place(settings_button, Rect2(screen.x / 2.0 + 10, 950, 470, 100))


func _place_player_buttons(portrait: bool) -> void:
	if _control_on:
		# 결과 글자(2줄)가 인원 버튼과 안 겹치게 터치 창 글자 칸을 위로 올려요 (scripts/core 는 그대로)
		control_window.status_label.position = Vector2(60, 10)
		control_window.status_label.size = Vector2(1800, 230)
	for i in player_buttons.size():
		if _control_on:
			_place(player_buttons[i], Rect2(510 + i * 230, 265, 210, 105))
		elif portrait:
			_place(player_buttons[i], Rect2(40 + i * 180, 1495, 170, 100))
		else:
			_place(player_buttons[i], Rect2(40, 300 + i * 110, 250, 100))
	if _control_on:
		_place(quit_button, Rect2(1450, 400, 360, 260))
		_place(game_settings_button, Rect2(1300, 720, 420, 130))
		_place(game_settings_panel, Rect2(360, 100, 1200, 820))
	elif portrait:
		_place(quit_button, Rect2(770, 1495, 270, 100))
		_place(game_settings_button, Rect2(60, 1610, 470, 100))
		_place(game_settings_panel, Rect2(40, 480, 1000, 820))
	else:
		_place(quit_button, Rect2(40, 750, 250, 100))
		_place(game_settings_button, Rect2(40, 860, 250, 100))
		_place(game_settings_panel, Rect2(360, 60, 1200, 820))


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func _process(_delta: float) -> void:
	if _control_on:
		control_window.status_label.text = info_label.text
