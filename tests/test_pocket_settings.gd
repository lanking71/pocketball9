extends SceneTree
## 게임 설정 시험: 저장·불러오기, 값 돌리기, 글자, 그리고 게임에 연결(난이도, 초보 모드, 연속 제한, 프리볼 방식).
## 실행: godot --headless -s res://tests/test_pocket_settings.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_settings_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))

	# 기본값과 글자
	var s := PocketSettings.new()
	s.load_saved()
	check(s.difficulty == 0 and not s.beginner and s.max_streak() == 0 and s.free_mode == 0, "기본값")
	check(s.summary() == "아마추어 · 초보 모드 끔 · 연속 제한 없음", "요약: " + s.summary())
	check(s.button_text("difficulty") == "난이도: 아마추어", "버튼 글자: " + s.button_text("difficulty"))
	check(s.radius() == 180.0, "아마추어 반지름 180")
	# 돌리기
	s.cycle("difficulty")
	check(s.difficulty == 1 and s.radius() == 127.5 and s.button_text("difficulty") == "난이도: 프로", "난이도 → 프로")
	s.cycle("difficulty")
	s.cycle("difficulty")
	check(s.difficulty == 0, "난이도는 한 바퀴 돌아와요")
	s.cycle("beginner")
	s.cycle("streak")
	s.cycle("streak")
	s.cycle("free_mode")
	check(s.beginner and s.max_streak() == 5 and s.free_anywhere(), "초보 켬, 연속 5번, 아무 데나")
	check(s.summary().contains("초보 모드") and s.summary().contains("연속 제한 5번") and s.summary().contains("프리볼 아무 데나"), "요약: " + s.summary())
	check(not s.set_value("difficulty", 9) and not s.set_value("nope", 1), "이상한 값은 무시")
	# 저장 → 다시 불러오기
	var loaded := PocketSettings.new()
	loaded.load_saved()
	check(loaded.beginner and loaded.max_streak() == 5 and loaded.free_anywhere() and loaded.difficulty == 0, "저장·불러오기")
	SettingsStore.set_values("pocketball", {"difficulty": 99, "streak_index": -4})
	loaded.load_saved()
	check(loaded.difficulty == 2 and loaded.streak_index == 0, "망가진 값은 범위 안으로")
	SettingsStore.set_values("pocketball", {"difficulty": 0, "streak_index": 0, "beginner": false, "free_mode": 0})

	# 게임에 연결
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	await process_frame
	await process_frame
	var game: PocketballGame = main.game
	var map: MatMapping = main.tracker_client.mapping
	game.scorecard_seconds = 0.2
	main._on_setup_start(2, ["penguin", "seal"])
	check(main.settings_label.text == "아마추어 · 초보 모드 끔 · 연속 제한 없음", "모니터 위 글자: " + main.settings_label.text)
	check(main.game_settings_panel.get_child(0) != null and main.game_settings_button.visible, "터치 설정 버튼")
	check(main._f2_rows.size() == 4, "F2 설정 화면에 게임 설정 4칸")

	# 난이도: 브레이크 전이면 바로 바뀌고 그리기·판정·저장 파일이 같은 값
	main.game_settings_panel.cycle_pressed.emit("difficulty")  # 프로
	check(game.table.ball_radius == 127.5 and game.table.hit_distance() == 148.5, "프로: 맞힘 거리 148.5")
	check(main.game_settings_panel.get_child(0).get_child(0).get_child(1).text == "난이도: 프로", "터치 버튼 글자가 바뀜")
	check(main.settings_label.text.begins_with("프로"), "모니터 글자도 바뀜")
	var path := SettingsStore.location().path_join(PocketballGame.MOCK_FILE)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data["hit_distance"] == 148.5, "mock_balls.json 도 같은 값")
	var r1: Vector2 = game.balls[1]
	var inside := Vector2(r1.x - 147.5, r1.y)
	var outside := Vector2(r1.x - 149.5, r1.y)
	check(game.table.hit_test(inside, game.balls) == 1 and game.table.hit_test(outside, game.balls) == 0, "프로 경계 판정")
	# 홀 도중에 바꾸면 다음 홀부터
	game.forced_seed = 11
	game.forced_break = [2]
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(r1.x - 100.0, r1.y)), "시험")
	await create_timer(1.3).timeout
	var before := game.table.ball_radius
	game.cycle_setting("difficulty")  # 투어프로
	check(game.table.ball_radius == before and game.settings.difficulty == 2, "홀 도중: 지금 공 크기는 그대로")
	game._end_hole(0)
	await create_timer(0.5).timeout
	check(game.table.ball_radius == 90.0 and game.table.hit_distance() == 111.0, "다음 홀부터 투어프로 (111)")
	# 칼럼: 초보 모드·연속·프리볼 방식이 규칙에 들어가요
	game.set_setting("difficulty", 0)
	game.set_setting("beginner", 1)
	game.set_setting("streak", 2)
	game.set_setting("free_mode", 1)
	check(game.rules.beginner_mode and game.rules.max_streak == 5 and game.rules.free_anywhere, "규칙에 연결")
	game.reset()
	check(game.rules.beginner_mode and game.rules.max_streak == 5 and game.rules.free_anywhere, "처음부터 해도 유지")
	# 초보 모드: 8번 일찍 = 파울 (게임 장면에서)
	game.forced_break = [2]
	var t1: Vector2 = game.balls[1]
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(t1.x - 100.0, t1.y)), "시험")
	await create_timer(1.3).timeout
	main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[8]), "시험")
	check(main.info_label.text.contains("파울 (8번 일찍)") and not game.rules.eliminated[0], "초보 모드 8번 일찍: " + main.info_label.text)
	check(main.info_label.text.contains("어디서든 OK"), "아무 데나 프리볼 안내 글: " + main.info_label.text)
	check(main.status_label.text.contains("아무 데나"), "모니터에 프리볼 아무 데나")
	# 연속 제한 5번
	game.reset()
	game.forced_break = [9]
	var t2: Vector2 = game.balls[1]
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(t2.x - 100.0, t2.y)), "시험")
	await create_timer(1.3).timeout
	for i in 5:
		var list := game.rules.playable_balls()
		main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[list[0]]), "시험")
	check(game.rules.current == 1 and main.info_label.text.contains("연속 5번! 다음 사람"), "연속 5번 → 다음 사람: " + main.info_label.text)
	# 설정 저장 확인
	check(int(SettingsStore.get_value("pocketball", "streak_index", 0)) == 2 and bool(SettingsStore.get_value("pocketball", "beginner", false)), "게임에서 바꾼 값 저장")

	main.queue_free()
	await process_frame
	await process_frame
	_remove_all(tmp)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _remove_all(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_all(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
