extends Node2D
## 퍼팅 게임의 "껍데기" 예요. 화면, 볼트래커, 매트 맞추기, 설정, 소리를 이어 줘요.
## 게임 규칙은 여기 말고 scripts/game/ 에 있어요. 새 게임은 아래 GAME 한 줄만 바꾸면 돼요.
##   1번 화면 (MatWindow, 프로젝터 → 매트)  2번 화면 (이 창, 모니터)  3번 화면 (터치, 있으면)

## ▼ 새 게임을 만들면 이 줄을 바꿔요
const GAME := preload("res://scripts/game/pocketball_game.gd")

const KEYS_HELP := "R: 다시 하기  C: 매트 맞추기  K: 모서리 표시  S: 소리  V: 음성  F9: 연출 보기  F11: 시험  F2: 설정"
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
var backdrop := PoolBackdrop.new()  ## 어두운 당구장 배경
var live_table := LiveTable.new()  ## 작은 당구대 (공 따라가기)
var pool_view := PoolView.new()  ## 모니터 진행 화면: 로고·배지·캐릭터·사람 카드·공 줄

var title_label := Label.new()
var info_label := Label.new()
var tracker_label := Label.new()
var help_label := Label.new()
var touch_layer := CanvasLayer.new()
var status_label := RichTextLabel.new()  ## 사람 칸·스코어카드 (게임에 status_bbcode() 가 있을 때만)
var quit_button := Button.new()
var button_sounds := PocketButtonSounds.new()  ## 모든 버튼에 누름 소리
## golf_traker 가 "공이 굴러가기 시작했어요(TRACK START)" 하고 알린 뒤인가? 게임이 칠 준비가 된 때(처음 메뉴·시작 연출이 아닐 때)
## 시작한 굴림만 true. 이게 true 일 때 온 RESULT 만 "친 공"으로 받아요.
const ROTATE_DEFAULT_SECTION := "pocketball"
const ROTATE_DEFAULT_KEY := "rotate_default_v2"
var _track_live := false
var _welcomed := false  ## 환영 소리는 켤 때 한 번만
var pocket_audio := PocketAudio.new()  ## 포켓볼 효과음·캐릭터 멘트 (줄 서서)
var effects := PoolEffects.new()  ## 하네스 연출 묶음 (큰 글자·폭죽·스코어카드·우승 화면)
var show_demo := ShowDemo.new()  ## 연출 한눈에 보기 (F9, --show-demo)
var monitor_fx := MonitorFx.new()  ## 모니터 연출: 큰 글씨·표정·폭죽·날아가는 공
var setup := SetupScreen.new()  ## 처음 메뉴: 인원과 바다 친구 고르기
var game_settings_button := Button.new()
var game_settings_panel := GameSettingsPanel.new()
var settings_label := Label.new()  ## 모니터 위쪽 작은 글자: 지금 설정
var _f2_rows := {}  ## F2 설정 화면에 끼운 게임 설정 칸들 (key -> OptionButton)
var balls_label := RichTextLabel.new()  ## 남은 공 줄 (게임에 balls_bbcode() 가 있을 때만)
var restart_button := Button.new()
var settings_button := Button.new()
## 🏠 다른 게임 고르기 버튼은 처음 메뉴(setup)에 붙어요 (런처에서 켜졌을 때만)
var home_button: Button  ## (쓰지 않아요. 항상 null)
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
	PoolTheme.apply()  # 당구장 테마 (배경·조명·선수 색)
	# 하네스 연출(결과 카드 등)이 바다 친구 그림을 쓰게 끼워요
	ShowFace.drawer = func(canvas: CanvasItem, id: String, center: Vector2, r: float, pose: String, time: float, base: Transform2D, _tint: Color) -> void:
		SeaFriends.draw(canvas, id if SeaFriends.IDS.has(id) else "penguin", center, r, "head" if pose == "sad" else pose, time, base)
	_apply_default_mat_rotation()  # 매트 맞춤을 불러오기 전에 해요 (공용 파일에 옛 돌림 값이 적히지 않게)
	_build_mat()
	_build_monitor()
	display.load_saved()
	_sync_shared_mat()
	settings_menu.setup(display)
	settings_menu.voice_bank = voice_bank
	settings_menu.applied.connect(_on_display_settings_applied)
	settings_menu.calibrate_requested.connect(_toggle_calibration)
	settings_menu.corner_marks_requested.connect(_toggle_corner_marks)
	settings_menu.reset_requested.connect(_reset_display_settings)
	settings_menu.show_demo_requested.connect(func(): _start_show_demo(false))
	settings_menu.settings_restored.connect(func(): get_tree().reload_current_scene.call_deferred())
	_connect_signals()
	tracker_client.shot_log.status_changed.connect(_show_log_status)
	_show_log_status()
	title_label.text = game.title()
	_setup_launcher()
	_update_balls_label()
	button_sounds.watch(self)  # 모든 버튼(나중에 생기는 것도)에 누름 소리
	_open_setup()
	_apply_window_mode.call_deferred()
	# godot --path . -- --show-demo : 연출을 차례대로 보여 주고 PNG 로 저장한 뒤 저절로 꺼져요
	if "--show-demo" in OS.get_cmdline_user_args():
		_start_show_demo.call_deferred(true)


## 포켓볼은 매트 그림을 180도 돌린 것이 기본이에요 (런처처럼).
## 예전에 저장된 방향(mat_rotate_180)이 새 기본을 덮지 않게, 새 저장 키(rotate_default_v2)가 아직 없으면 한 번만 "돌림"으로 바꿔요.
## 그 뒤로는 F2 "매트 180도 돌리기"로 끄고 켠 값이 그대로 저장돼요.
func _apply_default_mat_rotation() -> void:
	if bool(SettingsStore.get_value(ROTATE_DEFAULT_SECTION, ROTATE_DEFAULT_KEY, false)):
		return
	SettingsStore.set_values("display", {"mat_rotate_180": true})
	SettingsStore.set_values(ROTATE_DEFAULT_SECTION, {ROTATE_DEFAULT_KEY: true})


## 공용 매트 파일에서 값을 읽어 왔으면, "180° 돌림" 과 "그림 전체" 도 그 값에 맞춰요. (모서리와 짝이라서요)
## 이 게임 settings 에도 똑같이 저장해 둬요.
func _sync_shared_mat() -> void:
	var mapping := tracker_client.mapping
	if mapping.shared_applied:
		display.mat_rotate_180 = mapping.rotate_180
		display.mat_full_window = mapping.full_window
		display.save()
	else:
		mapping.rotate_180 = display.mat_rotate_180


func _exit_tree() -> void:
	# 런처 도구가 이 창의 함수를 붙잡고 있으면 끝날 때 문제가 생겨요. 놓아 줘요.
	LauncherLink.clear_before_quit()
	LauncherLink.press_sound = Callable()
	ShowFace.drawer = Callable()  # 이 창의 함수를 붙잡고 있으면 끝날 때 문제가 생겨요


## 런처에서 켜졌을 때(--from-launcher)만 🏠 버튼과 자동 종료가 생겨요. 쪽지가 없으면 아무것도 안 해요.
## 끄는 순서: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기 (LauncherLink.quit_to_launcher 가 이 순서대로 해요)
func _setup_launcher() -> void:
	LauncherLink.clear_before_quit()  # 장면을 다시 불러와도 예전 등록이 남지 않게
	LauncherLink.on_before_quit(display.save)
	LauncherLink.on_before_quit(tracker_client.close)
	LauncherLink.press_sound = func(): pass  # 버튼 소리는 ButtonSounds 가 내요
	setup.add_home_button()  # 처음 메뉴 왼쪽 위의 🏠 버튼 (쪽지가 없으면 안 생겨요)
	# 처음 메뉴가 보이는 동안만 3분을 세요. 게임을 하는 중에는 세지 않아요.
	launcher_idle = LauncherLink.watch_idle(self, func() -> bool: return setup.visible)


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
	if game.has_signal("sfx_requested"):
		pocket_audio.game = game
		pocket_audio.voice_bank = voice_bank
		game.connect("sfx_requested", pocket_audio.play_sfx)
		setup.friend_picked.connect(func(id): pocket_audio.say_char("hello", id))  # 퐁 다음에 그 친구의 인사
		game.connect("voice_requested", pocket_audio.say)
	if game is PocketballGame:
		pool_view.attach(game)
		live_table.attach(game)
		pool_view.layout_changed.connect(func():
			monitor_fx.set_layout(pool_view.screen, pool_view.stage, pool_view.card_target)
			monitor_fx.card_spots = pool_view.card_spots())
	if game.has_signal("effect"):
		monitor_fx.game = game
		game.connect("effect", monitor_fx.play)
		game.effect.connect(func(kind: String, _d): if kind in ["CLEAR", "NEXT_HOLE"]: _clear_pending_signals())
	mat_view.set_mapping(mapping)
	game.relayout()
	input_source.add_child(mouse_simulator)
	input_source.add_child(tracker_client)
	mat_window.add_child(input_source)
	mat_window.add_child(calibration)
	mat_window.window_input.connect(_on_window_input)


func _build_monitor() -> void:
	add_child(backdrop)
	add_child(pool_view)
	add_child(live_table)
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
	# 처음 메뉴 (인원 + 바다 친구 고르기). 터치 창이 있으면 그 창으로 옮겨져요.
	add_child(setup)
	add_child(monitor_fx)
	effects.sounds = sounds
	effects.voice_bank = voice_bank
	effects.info_label = info_label
	effects.setup_nodes(self)
	effects.header.visible = false  # 차례 칸은 PoolView 가 그려요
	monitor_fx.effects = effects
	show_demo.main = self
	add_child(show_demo)
	add_child(pocket_audio)
	button_sounds.sounds = pocket_audio
	add_child(button_sounds)
	setup.start_requested.connect(_on_setup_start)
	setup.difficulty_picked.connect(func(i: int):
		game.call("set_setting", "difficulty", i)  # F2 "난이도" 와 같은 값에 저장돼요
		_sync_game_settings_ui())
	setup.start_button.set_meta("sfx", "")
	quit_button.text = "✕ 그만두기"
	quit_button.focus_mode = Control.FOCUS_NONE
	quit_button.add_theme_font_size_override("font_size", 40)
	quit_button.pressed.connect(_on_quit_pressed)
	quit_button.text = "■  그만두기"
	touch_layer.add_child(quit_button)
	game_settings_button.text = "🎱 게임 설정"
	game_settings_button.focus_mode = Control.FOCUS_NONE
	game_settings_button.add_theme_font_size_override("font_size", 40)
	game_settings_button.pressed.connect(func(): game_settings_panel.visible = not game_settings_panel.visible)
	touch_layer.add_child(game_settings_button)
	game_settings_panel.cycle_pressed.connect(func(key: String):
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
	input_source.ball_track_started.connect(func(_s):
		_track_live = _shot_ready()  # 처음 메뉴나 시작 연출 중에 시작한 굴림은 친 공이 아니에요
		ball_trail.start(); mat_view.clear_stop(); live_table.start_track())
	input_source.ball_moved.connect(func(point, _s):
		ball_trail.add_point(point)
		live_table.add_point_mm(tracker_client.mapping.pixel_to_mm(point)))
	input_source.ball_stopped.connect(func(_p, _s): live_table.finish_track())
	input_source.ball_lost.connect(func(_s): live_table.finish_track())
	input_source.ball_path.connect(func(path, _s): ball_trail.finish(path))
	input_source.ball_track_cancelled.connect(func(_s): ball_trail.clear(); _track_live = false)
	# 공이 굴러가는 동안 굴러가는 소리 (볼링 roll 처럼). 멈추거나 놓치면 꺼요.
	input_source.ball_track_started.connect(func(_s): pocket_audio.start_roll())
	input_source.ball_stopped.connect(func(_p, _s): pocket_audio.stop_roll())
	input_source.ball_lost.connect(func(_s): pocket_audio.stop_roll())
	input_source.ball_track_cancelled.connect(func(_s): pocket_audio.stop_roll())


# ---------- 게임 흐름 ----------

## 치기 준비가 됐나: 처음 메뉴도 아니고 시작 연출(공 떨어지기)도 아니고 홀 중간이에요
func _shot_ready() -> bool:
	return not setup.visible and not input_source.blocked and game.phase == "PLAY" and not game.call("is_intro_running")


## 볼트래커가 보낸 결과를 "친 공"으로 받아도 되나? 안 되면 이유 글자를 돌려줘요 ("" = 받아요)
## ① 처음 메뉴·시작 연출 중에 시작한 굴림이거나 굴림(TRACK START) 없이 온 RESULT ② 출발 원 안에서 거의 안 움직이고 멈춘 공
func _reject_reason(source: String, mm: Vector2, check_start_circle: bool) -> String:
	if source != "golf_traker":
		return ""  # 마우스 시험은 굴림 신호가 없어요
	if not _track_live:
		return "치기 전에 온 신호라서 버렸어요 (처음 메뉴·시작 연출 중이거나 굴림 시작 없음)"
	if check_start_circle and mm.x >= 0.0:
		var start := tracker_client.mapping.start_circle()
		if start.z > 0.0 and mm.distance_to(Vector2(start.x, start.y)) <= start.z:
			return "공이 출발 원 안에서 멈췄어요 (거의 안 움직임)"
	return ""


## 남아 있던 신호를 모두 비워요 (처음부터·새 홀·처음 메뉴)
func _clear_pending_signals() -> void:
	_track_live = false
	tracker_client.filter.reset()
	ball_trail.clear()
	live_table.clear_track()
	pocket_audio.stop_roll()


func _on_ball_stopped(point: Vector2, source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()
	var mm := tracker_client.mapping.pixel_to_mm(point)
	var why := _reject_reason(source, mm, true)
	if why != "":
		tracker_client.note(why)
		print("[신호 버림] %s" % why)
		_track_live = false
		pocket_audio.stop_roll()
		return
	_track_live = false
	if source == "마우스":
		ball_marker.show_at(point)  # 진짜 공은 매트 위에 있으니 마우스일 때만 그려요
	_show_result(game.ball_stopped(point, mm), mm)


func _on_ball_lost(source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()
	var why := _reject_reason(source, Vector2(-1, -1), false)
	if why != "":
		tracker_client.note(why)
		print("[신호 버림] %s" % why)
		_track_live = false
		pocket_audio.stop_roll()
		return
	_track_live = false
	_show_result(game.ball_lost(), tracker_client.last_seen_mm)


func _show_result(result: Dictionary, mm: Vector2) -> void:
	var hit: bool = result.get("hit", false)
	info_label.text = result.get("text", "")
	_update_balls_label()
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
	# 글자 줄은 안 보여 줘요: 공 줄·사람 카드는 PoolView 가 그림으로 그려요 (글자는 시험·터치 창용으로만 남겨요)
	if game.has_method("balls_bbcode"):
		balls_label.text = game.call("balls_bbcode")
	if game.has_method("status_bbcode"):
		status_label.text = game.call("status_bbcode")
	balls_label.visible = false
	status_label.visible = false
	game_settings_button.visible = game.has_method("set_setting") and not setup.visible
	_sync_game_settings_ui()


## F2 설정 화면에 게임 설정 5칸을 끼워요. (scripts/core 는 안 고치고, 만들어진 메뉴 안에 칸만 더해요)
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
		"free_mode": ["프리볼 방식", PocketSettings.FREE_MODES],
		"number_dir": ["공 번호 방향 (매트 숫자만. 각도는 시계 방향)", PocketSettings.NUMBER_MODE_NAMES]}
	for key in PocketSettings.F2_KEYS:
		var choice := OptionButton.new()
		for item in rows[key][1]:
			choice.add_item(item)
		choice.item_selected.connect(func(index: int): game.call("set_setting", key, index))
		var row: Control = settings_menu._row(rows[key][0], choice)
		box.add_child(row)
		box.move_child(row, at)
		at += 1
		_f2_rows[key] = choice
	var log_check := CheckBox.new()
	log_check.text = "소리 로그 (소리가 날 때마다 출력 창에 [SFX] [VOICE] 한 줄)"
	log_check.add_theme_font_size_override("font_size", 26)
	log_check.button_pressed = pocket_audio.log_enabled
	log_check.toggled.connect(func(on: bool): pocket_audio.set_log_enabled(on))
	box.add_child(log_check)
	box.move_child(log_check, at)
	at += 1
	var bgm_check := CheckBox.new()
	bgm_check.text = "배경 음악 켜기 (처음 메뉴에서 크게, 게임 중에는 아주 작게)"
	bgm_check.add_theme_font_size_override("font_size", 26)
	bgm_check.button_pressed = pocket_audio.bgm_enabled
	bgm_check.toggled.connect(func(on: bool): pocket_audio.set_bgm_enabled(on))
	box.add_child(bgm_check)
	box.move_child(bgm_check, at)
	settings_menu.visibility_changed.connect(_sync_game_settings_ui)


## 게임 설정 값을 F2 칸·터치 버튼·모니터 글자에 맞춰요
func _sync_game_settings_ui() -> void:
	if not game.has_method("set_setting"):
		return
	var settings: PocketSettings = game.get("settings")
	for key in _f2_rows:
		(_f2_rows[key] as OptionButton).select(settings.value_of(key))
	game_settings_panel.refresh(settings)
	setup.set_difficulty(settings.difficulty)
	settings_label.text = game.call("settings_text")
	settings_label.visible = true


## 처음 메뉴를 열어요 (게임 시작 전, 그만두기)
func _open_setup() -> void:
	_clear_pending_signals()
	pocket_audio.clear()
	pocket_audio.stop_roll()
	pocket_audio.set_bgm("menu")  # 처음 메뉴: 당구장 느낌 배경 음악
	if not _welcomed:  # 켤 때 한 번: 환영 소리 + 멘트
		_welcomed = true
		pocket_audio.play_sfx("welcome")
		pocket_audio.say_char("welcome", "dolphin")
	ball_trail.clear()
	ball_marker.visible = false
	mat_view.clear_stop()
	game_settings_panel.visible = false
	game.reset()
	setup.open()
	setup.set_difficulty(game.settings.difficulty)
	input_source.blocked = true  # 고르는 동안에는 공이 멈춰도 게임에 안 들어가요
	info_label.text = "인원과 바다 친구를 골라 주세요"
	_update_balls_label()


## 처음 메뉴에서 "게임 시작": 고른 친구들로 새 게임
func _on_setup_start(count: int, friends: Array) -> void:
	_clear_pending_signals()
	pocket_audio.clear()  # 친구 인사 멘트가 남아 있으면 끊고 새로 시작
	pocket_audio.set_bgm("game")  # 배경 음악은 게임 중에는 아주 작게
	setup.visible = false
	input_source.blocked = false
	ball_trail.clear()
	ball_marker.visible = false
	mat_view.clear_stop()
	game.call("start_game", friends)
	_update_balls_label()


## 그만두기: 처음 메뉴로. 런처에서 켜졌고 우승 화면이면 "다른 게임 고르기" (끄기)
func _on_quit_pressed() -> void:
	if _launcher_champion():
		LauncherLink.quit_to_launcher(get_tree())
		return
	sounds.play("turn")
	_open_setup()


## 런처에서 켜졌고 9홀이 다 끝난 우승 화면일 때: 버튼이 "같은 게임 또 하기" / "🏠 다른 게임 고르기" 로 바뀌어요
func _launcher_champion() -> bool:
	return LauncherLink.from_launcher() and game.get("phase") == "DONE"


## 게임이 "모니터를 바꿔 주세요" 하고 알릴 때 (스코어카드가 끝나 다음 홀로 갈 때 등)
func _on_game_monitor_changed(text: String) -> void:
	if text != "":
		info_label.text = text
	_update_balls_label()


## 연출 한눈에 보기: 가짜 게임을 시작해 두고 차례대로 보여 줘요
func _start_show_demo(quit_when_done: bool) -> void:
	if show_demo.running:
		return
	await get_tree().create_timer(0.6).timeout  # 창이 자리 잡은 뒤에 시작해요
	if setup.visible:
		_on_setup_start(3, ["penguin", "seal", "turtle"])
		await get_tree().create_timer(3.2).timeout  # 랙 공이 다 떨어진 뒤에
	show_demo.quit_when_done = quit_when_done
	show_demo.run()


func _restart() -> void:
	if setup.visible:
		return
	if _launcher_champion():
		_open_setup()  # 우승 화면에서는 "같은 게임 또 하기" = 처음 메뉴로
		return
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
		KEY_F9:
			_start_show_demo(false)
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
			var sound_on := sounds.toggle()
			pocket_audio.set_enabled(sound_on)
			info_label.text = "소리 켰어요" if sound_on else "소리 껐어요"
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
	if tracker_client.mapping.shared_saved:
		mat_view.show_notice("모든 게임에 같이 저장했어요")
		info_label.text = "매트 좌표를 모든 게임에 같이 저장했어요"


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
	var mapping := tracker_client.mapping
	var options_changed := mapping.rotate_180 != display.mat_rotate_180 or mapping.full_window != display.mat_full_window
	_apply_window_mode()
	if options_changed:
		mapping.save_shared_options()  # 돌림·그림 전체를 바꿨으면 공용 파일에도 같이 써요
	info_label.text = "화면 설정을 저장했어요 (F2: 화면 설정)"


## 저장된 화면 설정대로 창을 놓아요.
func _apply_window_mode() -> void:
	var count := DisplayServer.get_screen_count()
	var fixed := display.fixed_for(count)
	var two_screens := display.uses_two_screens(count)
	mat_window.apply_mode(display.test_mode, fixed.mat_screen, two_screens)
	mat_window.set_rotated(display.mat_rotate_180)
	live_table.rotated = display.mat_rotate_180
	tracker_client.mapping.rotate_180 = display.mat_rotate_180  # 모서리를 저장할 때 같이 써요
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
	for layer in [monitor_fx, setup, settings_menu, touch_layer]:
		layer.transform = turn
	pool_view.set_layout(screen, not portrait)
	var stage: Rect2 = pool_view.stage
	title_label.visible = false  # 로고는 PoolView 가 그려요
	_place(info_label, stage)
	_place(balls_label, Rect2(0, 0, 10, 10))
	_place(status_label, Rect2(0, 0, 10, 10))
	if portrait:
		_place(settings_label, Rect2(20, 230, 1040, 40))
		_place(tracker_label, Rect2(40, 1850, 1000, 30))
		_place(help_label, Rect2(40, 1884, 1000, 30))
		_miss_info.position = Vector2(560, 1700)
	else:
		_place(settings_label, Rect2(700, 62, 820, 36))
		_place(tracker_label, Rect2(40, 1046, 900, 30))
		_place(help_label, Rect2(960, 1046, 920, 30))
		_miss_info.position = Vector2(60, 920)
	monitor_fx.card_step = pool_view.card_step
	monitor_fx.card_spots = pool_view.card_spots()
	live_table.position = pool_view.live_rect.position
	live_table.size = pool_view.live_rect.size
	monitor_fx.fly_from = pool_view.live_rect.get_center()
	effects.apply_layout(screen, turn, stage)
	tracker_label.visible = display.show_info
	help_label.visible = display.show_info
	backdrop.set_layout(screen, stage)
	monitor_fx.set_layout(screen, stage, pool_view.card_target)
	setup.fit(screen)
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
		for layer in [setup, settings_menu, touch_layer]:
			layer.reparent(control_window if on else self)
		_control_on = on
	if on:
		var screen := Vector2(ControlWindow.DESIGN_SIZE)
		for layer in [setup, settings_menu, touch_layer]:
			layer.transform = Transform2D.IDENTITY
		setup.fit(screen)
		settings_menu.fit_screen(screen)
		_place_buttons(screen, false)


func _place_buttons(screen: Vector2, portrait: bool) -> void:
	if _control_on:
		_place(restart_button, Rect2(60, 420, 880, 300))
		_place(quit_button, Rect2(980, 420, 880, 300))
		_place(settings_button, Rect2(500, 870, 420, 130))
		_place(game_settings_button, Rect2(1000, 870, 420, 130))
		_place(game_settings_panel, Rect2(360, 100, 1200, 820))
	elif portrait:
		_place(restart_button, Rect2(60, 1765, 310, 130))
		_place(quit_button, Rect2(385, 1765, 310, 130))
		_place(settings_button, Rect2(710, 1765, 310, 130))
		_place(game_settings_button, Rect2(60, 1688, 470, 70))
		_place(game_settings_panel, Rect2(40, 480, 1000, 820))
	else:
		for i in 3:
			_place([restart_button, quit_button, settings_button][i], Rect2(screen.x / 2.0 - 720 + i * 490, 950, 460, 100))
		_place(game_settings_button, Rect2(40, 840, 250, 90))
		_place(game_settings_panel, Rect2(360, 60, 1200, 820))


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func _process(_delta: float) -> void:
	var setting_up := setup.visible
	setup.set_peek(calibration.active)
	for button in [restart_button, quit_button, game_settings_button]:
		button.visible = not setting_up
	if not setting_up:
		if _launcher_champion():
			restart_button.text = "↻  같은 게임 또 하기"
			quit_button.text = LauncherLink.HOME_TEXT
		else:
			restart_button.text = "↻  처음부터"
			quit_button.text = "■  그만두기"
	if _control_on:
		control_window.status_label.text = info_label.text
