extends SceneTree
## 처음 메뉴 → 친구 고르기 → 게임 시작 소리·연출 시험 (7-3, 볼링처럼)
## 실행: godot --headless -s res://tests/test_start_flow.gd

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
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 12:
		await process_frame
	var audio: PocketAudio = main.pocket_audio
	var lines: Array[String] = audio.log_lines
	check(lines.any(func(l): return l.begins_with("[SOUND] 효과음 15/15")), "시작 로그: 효과음 15/15 불러옴")
	check(lines.has("[SFX] welcome"), "처음 메뉴가 뜨면 환영 소리")
	check(audio.queue.any(func(q): return q["when"] == "welcome") or audio.spoken.has("welcome") or lines.any(func(l): return l.begins_with("[VOICE] welcome")), "환영 멘트가 줄에 있거나 말했어요")
	check(audio.is_bgm_playing() and audio.bgm_mode == "menu", "처음 메뉴 배경 음악")
	# 난이도 버튼 3개 (F2 와 같은 값)
	check(main.setup.difficulty_buttons.size() == 3, "난이도 버튼 3개")
	main.setup.pick_difficulty(2)
	check(main.game.settings.difficulty == 2, "난이도 버튼이 게임 설정(F2 와 같은 값)을 바꿔요")
	main.game.set_setting("difficulty", 0)
	main._sync_game_settings_ui()
	check(main.setup.difficulty == 0, "F2 에서 바꾸면 처음 메뉴 버튼도 따라가요")
	for b in main.setup.difficulty_buttons + [main.setup.start_button, main.setup.last_button]:
		check(b.size.y >= 100, "큰 버튼 (높이 100 이상)")
	# 친구 고르기: 퐁 + 통통 + 인사
	main.setup.set_count(2)
	var before := audio.played_sfx.size()
	main.setup.friend_buttons[0].pressed.emit()
	check(audio.played_sfx.slice(before).has("bubble"), "친구를 고르면 퐁(bubble)")
	check(main.setup._bounce.has("penguin"), "고른 친구가 통통 튀어요")
	check(audio.queue.any(func(q): return q["when"] == "hello" and q["char"] == "penguin"), "그 친구의 인사 멘트가 줄에 서요")
	await create_timer(0.7).timeout
	check(not main.setup._bounce.has("penguin"), "통통은 0.5초 뒤에 끝나요")
	main.setup.friend_buttons[1].pressed.emit()
	# 게임 시작
	audio.played_sfx.clear()
	main.setup.start_button.pressed.emit()
	var game: PocketballGame = main.game
	var effects: Array = []
	game.effect.connect(func(kind, _d): effects.append(kind))
	check(audio.played_sfx.has("start"), "게임 시작 소리")
	check(game.is_intro_running(), "랙 놓기 연출 시작")
	check(audio.bgm_mode == "game", "게임 중에는 배경 음악이 작아져요")
	await create_timer(0.3).timeout
	var look_first: Dictionary = game._intro_look(game._intro_order[0])
	var look_last: Dictionary = game._intro_look(game._intro_order[14])
	check(look_first["show"] and not look_last["show"], "공이 하나씩 나타나요 (첫 공은 보이고 마지막 공은 아직)")
	await create_timer(2.6).timeout
	var racks: int = audio.played_sfx.count("rack")
	check(racks == 15, "공 15개가 놓일 때마다 딱 소리 15번 (지금 %d번)" % racks)
	check(not game.is_intro_running(), "연출이 끝나요")
	check(audio.queue.any(func(q): return q["when"] == "first_penguin" and q["char"] == "all") or lines.any(func(l): return l.begins_with("[VOICE] first_penguin")), "게임 시작 멘트 (첫 브레이크는 펭귄)")
	check(effects.has("START"), "연출이 끝나면 모니터 큰 글씨 GAME START!")
	# 연출 도중에 공이 멈추면 바로 끝나요
	main._on_setup_start(2, ["penguin", "seal"])
	check(game.is_intro_running(), "다시 시작하면 연출도 다시")
	var map: MatMapping = main.tracker_client.mapping
	game.forced_break = [3]
	main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[1]), "시험")
	check(not game.is_intro_running(), "연출 도중 공이 멈추면 연출을 바로 끝내요")
	# 다음 홀: 알림 소리 + 멘트 + 랙 연출
	audio.played_sfx.clear()
	game.scorecard_seconds = 0.05
	game._end_hole(1)
	await create_timer(0.3).timeout
	check(audio.played_sfx.has("hole_next"), "홀이 바뀌면 알림 소리")
	check(audio.queue.any(func(q): return q["when"] == "hole_2") or lines.any(func(l): return l.contains("hole_2")), "홀 알림 멘트 (2번째 홀)")
	# 공 굴러가기
	main.input_source.ball_track_started.emit("시험")
	check(audio.rolling_sound(), "공이 굴러가면 roll 소리")
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(100, 100)), "시험")
	check(not audio.rolling_sound(), "멈추면 roll 이 꺼져요")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
