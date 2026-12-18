extends SceneTree
## 게임 장면 전체 시험: 공 멈춤 → 규칙 → 모니터 글자, 첫 공(흩어지기 없음), 홀 끝·스코어카드·9홀·혼자 연습.
## (연출을 기다려서 규칙 시험(test_eight_ball_rules.gd)보다 조금 느려요)
## 실행: godot --headless -s res://tests/test_pocketball_game.gd

var passed := 0
var failed := 0
var main: Node
var game: PocketballGame
var map: MatMapping


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func stop_at(mm: Vector2) -> String:
	main.input_source.report_ball_stop(map.mm_to_pixel(mm), "시험")
	return main.info_label.text


func hit(n: int) -> String:
	return stop_at(game.balls[n])


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_game_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	await process_frame
	await process_frame
	map = main.tracker_client.mapping
	game = main.game
	game.scorecard_seconds = 0.2
	# 처음엔 처음 메뉴가 떠 있고, 고르는 동안에는 공이 멈춰도 게임에 안 들어가요
	check(main.setup.visible and main.input_source.blocked, "처음 메뉴가 먼저 떠요")
	check(stop_at(Vector2(2000, 900)).contains("골라 주세요") and game.rules.shots[0] == 0, "메뉴 중에는 공이 안 들어가요")
	main.setup.set_count(2)
	main.setup.toggle("penguin")
	main.setup.toggle("seal")
	main.setup.start()
	check(not main.setup.visible and not main.input_source.blocked and game.friends == ["penguin", "seal"], "친구 고르고 시작")
	var rack: Dictionary = game.balls.duplicate()

	# 공 자리 파일 모양
	var path := SettingsStore.location().path_join(PocketballGame.MOCK_FILE)
	check(FileAccess.file_exists(path), "mock_balls.json 이 저장돼요")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data["balls"].size() == 15 and data["hit_distance"] == game.table.hit_distance(), "처음엔 공 15개 (세모 그대로)")
	check(not data.has("rack") and not data.has("broken"), "저장 파일에 흩어짐·랙 영역 자리는 없어요")
	check(game.player_count == 2 and game.rules.current == 0 and main.status_label.text.contains("펭귄") and main.status_label.text.contains("물개"), "처음 2명, 펭귄 차례")

	# 첫 공도 보통 공: 2번(단색) 위에 멈춤 → 2번 들어감, P1 SOLID, 나머지 공은 제자리
	var text := hit(2)
	check(text.contains("2번 들어감") and text.contains("펭귄 색깔공!"), "첫 공 글: " + text)
	check(game.rules.groups[0] == "SOLID" and game.rules.current == 0 and game._sinking.has(2), "P1 SOLID, 계속, 2번이 포켓으로")
	var stayed := true
	for n in game.balls:
		stayed = stayed and game.balls[n] == rack[n]
	check(game.balls.size() == 14 and not game.balls.has(2) and game.balls.has(8) and stayed, "14개 남고 모두 제자리 (안 흩어져요)")
	check(not text.contains("브레이크") and not text.contains("흩어"), "글에 브레이크 말이 없어요")
	await create_timer(0.8).timeout
	data = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data["balls"].size() == 14 and not data["balls"].has("2"), "저장 파일에서 2번만 빠져요")
	check(main.balls_label.text.contains("#444444"), "모니터 남은 공 줄에 흐린 공")
	# 빈자리(2번이 있던 곳)에 멈추면 미스: 공을 다시 안 채워요
	var gone: String = stop_at(rack[2])
	check(gone.contains("미스") and not game.balls.has(2) and game.balls.size() == 14, "빈자리 = 미스, 다시 안 채움: " + gone)
	check(game.rules.current == 1, "미스 → 물개 차례")
	stop_at(_empty_spot())  # 물개도 미스 → 다시 펭귄

	# 내 종류 → 계속
	var solid := 3
	text = hit(solid)
	check(text == "3번 들어감! 계속" and game.rules.current == 0 and game._sinking.has(3), "내 종류 → 계속, 포켓으로: " + text)
	await create_timer(0.8).timeout
	check(game._sinking.is_empty() and game.pocketed.has(3), "굴러가기가 끝나요")
	# 다른 종류 → 파울, 공 그대로, P2 프리볼
	text = hit(9)
	check(text.contains("파울 (다른 종류 공)") and text.contains("물개 프리볼") and game.balls.has(9), "다른 종류 파울: " + text)
	check(game.rules.current == 1 and game.rules.free_ball and main.status_label.text.contains("프리볼"), "P2 프리볼 표시")
	# 프리볼 첫 미스는 한 번 더
	var empty := _empty_spot()
	text = stop_at(empty)
	check(text.contains("미스") and text.contains("프리볼! 한 번 더") and game.rules.current == 1, "프리볼 첫 미스: " + text)
	text = stop_at(empty)
	check(text.contains("미스") and text.contains("→ 펭귄 차례") and game.rules.current == 0 and not game.rules.free_ball, "또 미스 → 차례 넘김: " + text)
	# 밖·매트 밖·홀컵 = 파울 + 프리볼
	text = stop_at(Vector2(300, 900))
	check(text.contains("파울 (당구대 밖)") and game.rules.free_ball and game.rules.current == 1, "당구대 밖: " + text)
	main.input_source.report_ball_lost("시험")
	check(main.info_label.text.contains("파울 (매트 밖)"), "매트 밖: " + main.info_label.text)
	map.holes = [{"id": 1, "x_mm": 4257.0, "y_mm": 996.0}]
	text = stop_at(Vector2(4257, 996))
	check(text.contains("파울 (홀컵)"), "홀컵: " + text)
	map.holes = []
	var half_note := game.rules.playable_balls()
	check(half_note.size() > 0 and not half_note.has(8), "노릴 수 있는 공 목록")

	# 한 홀 끝까지: 항상 지금 차례 사람의 첫 번째 노릴 공을 맞혀요
	var guard := 0
	while game.rules.winner < 0 and guard < 60:
		guard += 1
		var list := game.rules.playable_balls()
		hit(list[0])
	var win_player := game.rules.winner
	check(win_player >= 0 and game.phase == "SCORECARD", "홀 승리 후 스코어카드: %d / %s" % [win_player, game.phase])
	check(game.game_match.scores[win_player] == 1, "승자 +1점")
	check(main.status_label.text.contains("1홀 끝"), "스코어카드 글자")
	await create_timer(0.5).timeout
	check(game.phase == "PLAY" and game.game_match.hole == 2 and game.balls.size() == 15, "다음 홀: 새 랙")
	check(game.rules.current == win_player, "다음 홀은 지난 승자가 먼저")

	# 9홀 끝 → 공동/우승 화면
	for h in range(2, 10):
		game._end_hole(game.rules.current if h % 2 == 0 else 1 - game.rules.current)
		await create_timer(0.4).timeout
	check(game.game_match.finished and game.phase == "DONE", "9홀 끝")
	check(main.status_label.text.contains("우승"), "우승 글자")
	text = stop_at(Vector2(2000, 900))
	check(text == "" or game.phase == "DONE", "끝난 뒤에는 공이 멈춰도 변화 없음")

	# 그만두기 → 처음 메뉴, 인원·친구 새로
	main._on_quit_pressed()
	check(main.setup.visible and main.input_source.blocked and game.balls.size() == 15, "그만두기: 처음 메뉴로")
	main._on_setup_start(3, ["turtle", "octopus", "crab"])
	check(game.player_count == 3 and game.game_match.hole == 1 and game.name_of(2) == "꽃게", "3명으로 새로 시작")
	stop_at(_empty_spot())
	check(game.rules.current == 1 and game.rules.shots[0] == 1, "첫 공이 빈 곳이면 미스, 다음 사람")
	check(main.status_label.text.contains("문어"), "모니터에 지금 차례 캐릭터 이름")
	main._on_quit_pressed()
	check(game.rules.shots[0] == 0 and game.rules.current == 0, "그만두기: 처음부터")
	# 첫 공이 8번 → 8번 일찍 탈락 (2명이면 홀 끝), 8번은 그대로
	main._on_setup_start(2, ["dolphin", "whale"])
	text = hit(8)
	check(text.contains("8번 일찍") and text.contains("돌고래 탈락") and game.phase == "SCORECARD", "첫 공이 8번: 탈락, 2명이면 홀 끝: " + text)
	check(game.balls.has(8) and game.rules.on_table.has(8), "8번은 당구대에 남음")
	await create_timer(0.5).timeout
	# 미스 연타는 문제 없어요
	main._restart()
	check(game.game_match.hole == 1 and game.rules.shots[0] == 0, "R: 처음부터")

	# 혼자 연습: 타수, 9홀 총 타수 최고 기록
	main._on_setup_start(1, ["seahorse"])
	hit(5)
	stop_at(_empty_spot())
	check(game.rules.shots[0] == 2 and game.rules.current == 0, "혼자: 미스도 1타")
	check(main.status_label.text.contains("타수"), "혼자: 타수 글자")
	for h in range(1, 10):
		game._end_hole(0)
		await create_timer(0.3).timeout
	check(game.game_match.finished and game.best_solo == 2, "혼자: 9홀 총 타수·최고 기록 %d" % game.best_solo)
	check(int(SettingsStore.get_value("pocketball", "best_solo", 0)) == 2, "최고 기록 저장")
	# 혼자 8번 일찍 → 같은 홀 다시
	main._restart()
	hit(5)
	text = hit(8)
	check(text.contains("다시 해 보세요") and game.rules.shots[0] == 2 and game.balls.size() == 15, "혼자: 8번 일찍 → 같은 홀 다시, 타수 이어서: " + text)

	main.queue_free()
	await process_frame
	await process_frame
	_remove_all(tmp)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 당구대 안에서 어느 공과도 먼 빈 자리
func _empty_spot() -> Vector2:
	var rect := game.table.table_rect()
	for dx in range(500, 2500, 100):
		var p := Vector2(rect.position.x + dx, rect.get_center().y)
		if game.table.hit_test(p, game.balls) == 0:
			return p
	return rect.get_center()


func _remove_all(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_all(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
