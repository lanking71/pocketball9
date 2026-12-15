extends SceneTree
## 바다 친구 시험: 8마리 id·그림 파일, 중복 금지, "지난번 그대로"는 같은 인원일 때만, 결과 글자에 이름.
## 실행: godot --headless -s res://tests/test_characters.gd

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
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_chars_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))

	# 8마리: id, 이름, 그림 3장 (보통·기쁨·아쉬움)
	var expected := ["penguin", "seal", "turtle", "octopus", "dolphin", "crab", "seahorse", "whale"]
	check(SeaFriends.IDS == expected, "id 8개")
	for id in expected:
		check(SeaFriends.NAMES.has(id) and SeaFriends.NAMES[id] != "", "%s 이름" % id)
		for suffix in ["", "_happy", "_sad"]:
			check(ResourceLoader.exists("res://assets/characters/%s%s.png" % [id, suffix]), "%s%s.png 있음" % [id, suffix])
		check(SeaFriends.face_path(id, "happy").ends_with("_happy.png") and SeaFriends.face_path(id, "head").ends_with("_sad.png"), "%s 표정 그림 이름" % id)
	check(SeaFriends.NAMES["penguin"] == "펭귄" and SeaFriends.NAMES["seal"] == "물개", "이름: 펭귄·물개")
	# 목소리 표에 8마리 모두 있어요
	var csv := FileAccess.get_file_as_string("res://tools/voice_config.csv")
	for id in expected:
		check(csv.contains("," + id + ","), "voice_config.csv 에 %s" % id)

	# 처음 메뉴: 중복 금지, 인원보다 많이 못 고름, 시작 조건
	var setup := SetupScreen.new()
	root.add_child(setup)
	await process_frame
	setup.open()
	setup.set_count(3)
	setup.toggle("penguin")
	setup.toggle("penguin")
	check(setup.picked.is_empty(), "같은 캐릭터를 다시 누르면 빠짐 (두 번 못 골라요)")
	setup.toggle("penguin")
	setup.toggle("seal")
	check(setup.picked == ["penguin", "seal"] and setup.start_button.disabled, "2명만 골랐으면 시작 못 해요")
	setup.toggle("turtle")
	setup.toggle("whale")
	check(setup.picked == ["penguin", "seal", "turtle"], "인원보다 많이 못 골라요")
	check(not setup.start_button.disabled, "다 고르면 시작할 수 있어요")
	setup.set_count(2)
	check(setup.picked == ["penguin", "seal"], "인원을 줄이면 뒤에서부터 빠져요")
	# 지난번 그대로: 같은 인원일 때만
	var started := []
	setup.start_requested.connect(func(count, friends): started.append([count, friends]))
	setup.set_count(3)
	setup.toggle("turtle")
	setup.start()
	check(started.size() == 1 and started[0][0] == 3 and started[0][1] == ["penguin", "seal", "turtle"], "시작 신호: 인원·친구")
	check(SettingsStore.get_value("pocketball", "friends", []) == ["penguin", "seal", "turtle"], "지난번 고른 친구 저장")
	setup.open()
	check(setup.count == 3 and setup.picked.is_empty(), "다시 열면 인원은 지난번, 친구는 새로")
	check(setup.last_button.visible, "같은 인원이면 지난번 그대로 보여요")
	setup.set_count(2)
	check(not setup.last_button.visible, "인원이 다르면 지난번 그대로 안 보여요")
	setup.set_count(3)
	setup.use_last()
	check(setup.picked == ["penguin", "seal", "turtle"] and not setup.start_button.disabled, "지난번 그대로 누르면 채워져요")
	setup.set_count(1)
	check(setup.record_label.text.contains("최고 기록"), "혼자는 최고 기록 줄: " + setup.record_label.text)
	SettingsStore.set_values("pocketball", {"friends": ["penguin", "not_a_friend"]})
	check(setup.saved_friends() == ["penguin"], "이상한 id 는 걸러요")
	setup.queue_free()

	# 게임: 결과 글자에 캐릭터 이름
	var game := PocketballGame.new()
	game.mapping = MatMapping.new(Vector2(1920, 1080))
	root.add_child(game)
	await process_frame
	game.start_game(["octopus", "dolphin"])
	check(game.name_of(0) == "문어" and game.name_of(1) == "돌고래" and game.name_of(5) == "P6", "이름 (친구가 없는 자리는 P번호)")
	game.forced_break = [9]
	var rack: Dictionary = game.balls.duplicate()
	var text: String = game.ball_stopped(Vector2.ZERO, Vector2(rack[1].x - 100.0, rack[1].y))["text"]
	check(text.contains("문어 띠공!"), "종류 정해짐 글자: " + text)
	var foul_target := 3
	game._snap_animations()
	text = game.ball_stopped(Vector2.ZERO, game.balls[foul_target])["text"]
	check(text.contains("파울 (다른 종류 공)") and text.contains("→ 돌고래 프리볼"), "파울 글자: " + text)
	var bb := game.status_bbcode()
	check(bb.contains("돌고래") and bb.contains("res://assets/characters/dolphin") and bb.contains("octopus"), "모니터 칸에 이름과 그림")
	game._end_hole(1)
	check(game.status_bbcode().contains("돌고래 승리") and game.status_bbcode().contains("dolphin_happy"), "스코어카드에 이름과 기쁜 그림")
	game.free()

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
