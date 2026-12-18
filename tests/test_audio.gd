extends SceneTree
## 소리 시험: 효과음 8개와 멘트 파일이 모두 있는지, 멘트가 줄 서는지(겹치지 않는지).
## 실행: godot --headless -s res://tests/test_audio.gd

var passed := 0
var failed := 0

const WHEN := {"브레이크": "break", "색깔공": "group_solid", "띠공": "group_stripe", "넣음": "pocket", "연속": "combo",
	"파울": "foul", "프리볼": "free_ball", "미스": "miss", "8번준비": "eight_ready", "8번일찍": "early8",
	"홀승리": "hole_win", "런아웃": "run_out", "우승": "champion", "내차례": "turn"}
const CHARS := {"펭귄": "penguin", "물개": "seal", "거북이": "turtle", "문어": "octopus", "돌고래": "dolphin",
	"꽃게": "crab", "해마": "seahorse", "아기고래": "whale"}


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1) 효과음 8개 파일
	for sfx_name in PocketAudio.SFX_NAMES:
		check(ResourceLoader.exists("res://assets/sounds/%s.mp3" % sfx_name), "효과음 파일 %s.mp3" % sfx_name)
	check(PocketAudio.SFX_NAMES.size() == 8, "효과음 이름 8개")
	var gains := AudioBalance.load_data()
	for sfx_name in PocketAudio.SFX_NAMES:
		check(gains.get("sfx", {}).has(sfx_name), "소리 크기 맞춤값(sfx_gain.json) %s" % sfx_name)

	# 2) voice_lines.csv 의 모든 (사건 × 캐릭터) 파일
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voices/manifest.json"))
	check(typeof(manifest) == TYPE_DICTIONARY, "voices/manifest.json 이 있어요")
	var index := {}
	for entry in manifest.get("lines", []):
		index["%s|%s" % [entry["when"], entry["char"]]] = entry["files"]
	var csv := FileAccess.get_file_as_string("res://tools/voice_lines.csv").replace("\ufeff", "")
	var pairs := {}
	for line in csv.split("\n"):
		line = line.strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with("언제,"):
			continue
		var cells := line.split(",", true, 2)
		if not WHEN.has(cells[0]):
			continue  # 처음 메뉴·게임 시작 멘트(7-3)는 아래에서 따로 봐요
		pairs["%s|%s" % [WHEN[cells[0]], CHARS[cells[1]]]] = true
	check(pairs.size() == 14 * 8, "사건 14개 × 캐릭터 8마리 = 112칸 (지금 %d)" % pairs.size())
	var missing := 0
	for key in pairs:
		var files: Array = index.get(key, [])
		if files.size() < 2:
			missing += 1
			print("    멘트 모자람: ", key)
			continue
		for item in files:
			if not FileAccess.file_exists("res://assets/voices/" + str(item["file"])):
				missing += 1
				print("    파일 없음: ", item["file"])
	check(missing == 0, "모든 (사건 × 캐릭터) 멘트 파일(2개씩)이 있어요")
	# 7-3: 처음 메뉴·게임 시작 소리와 멘트
	for sfx_name in PocketAudio.MENU_NAMES + ["roll", "bgm"]:
		check(ResourceLoader.exists("res://assets/sounds/%s.mp3" % sfx_name), "7-3 소리 파일 %s.mp3" % sfx_name)
	check(index.has("welcome|dolphin"), "환영 멘트(돌고래)")
	for friend_id in CHARS.values():
		check(index.get("hello|" + friend_id, []).size() >= 2, "친구 인사 멘트 2개: " + friend_id)
		check(index.has("first_%s|all" % friend_id), "게임 시작 멘트 first_" + friend_id)
	for n in range(2, 10):
		check(index.has("hole_%d|all" % n), "홀 알림 멘트 hole_%d" % n)
	check(FileAccess.file_exists("res://launcher/voice_start.mp3"), "런처 소리 launcher/voice_start.mp3")

	# 3) 멘트 줄 서기: 한 멘트가 끝나야 다음이 나와요
	var audio := PocketAudio.new()
	root.add_child(audio)
	var speaking := {"on": false}
	var order: Array = []
	var overlap := {"bad": false}
	audio.speaker = func(when: String, _char: String) -> bool:
		if speaking["on"]:
			overlap["bad"] = true
		speaking["on"] = true
		order.append(when)
		return true
	audio.is_speaking = func() -> bool: return speaking["on"]
	audio.play_sfx("pocket")
	check(audio.log_lines.has("[SFX] pocket"), "소리 로그에 [SFX] pocket 한 줄이 찍혀요")
	check(audio.log_lines.any(func(l): return l.begins_with("[SOUND] 효과음 15/15")), "시작 로그: 효과음 15/15 불러옴")
	audio.queue.append({"when": "pocket", "char": "penguin"})
	audio.queue.append({"when": "foul", "char": "seal"})
	audio.queue.append({"when": "free_ball", "char": "turtle"})
	await create_timer(0.1).timeout
	check(order.is_empty(), "효과음이 먼저 나고 멘트는 조금 뒤에 시작해요")
	await create_timer(0.5).timeout
	check(order == ["pocket"], "첫 멘트가 시작했어요 (%s)" % str(order))
	await create_timer(0.3).timeout
	check(order == ["pocket"], "첫 멘트가 끝나기 전에는 다음이 안 나와요")
	speaking["on"] = false
	await create_timer(0.2).timeout
	check(order == ["pocket", "foul"], "첫 멘트가 끝나면 둘째가 나와요")
	speaking["on"] = false
	await create_timer(0.2).timeout
	speaking["on"] = false
	check(order == ["pocket", "foul", "free_ball"] and not overlap["bad"], "세 멘트가 순서대로, 겹치지 않아요")
	# 줄이 너무 길면 오래된 것부터 버려요
	for i in 8:
		audio.say("pocket", -1)
	check(audio.queue.size() <= PocketAudio.MAX_QUEUE, "줄이 길어지면 오래된 멘트를 버려요")
	audio.clear()
	check(audio.queue.is_empty(), "clear 는 줄을 비워요")

	# 4) 게임 사건 -> 소리·멘트 신호
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 10:
		await process_frame
	main._on_setup_start(2, ["penguin", "seal"])
	var game: PocketballGame = main.game
	game.set_setting("difficulty", 0)
	var voices: Array = []
	var sfxs: Array = []
	game.voice_requested.connect(func(when, player): voices.append([when, player]))
	game.sfx_requested.connect(func(sfx_name): sfxs.append(sfx_name))
	var map: MatMapping = main.tracker_client.mapping
	main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[3]), "시험")  # 첫 공도 보통 공
	await create_timer(0.1).timeout
	var whens: Array = voices.map(func(v): return v[0])
	check(whens.has("group_solid") and not whens.has("break"), "첫 공 → group_solid 멘트, 브레이크 멘트는 안 나요 (%s)" % str(whens))
	check(voices.has(["group_solid", 0]), "종류 멘트는 친 사람(0번)이 해요")
	check(sfxs.has("pocket") and sfxs.has("group") and not sfxs.has("break"), "효과음 pocket·group (break 는 안 나요)")
	voices.clear()
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(100, 100)), "시험")  # 밖 = 파울
	await create_timer(0.1).timeout
	whens = voices.map(func(v): return v[0])
	check(whens.has("foul") and whens.has("free_ball"), "파울 → foul·free_ball 멘트 (%s)" % str(whens))
	check(main.pocket_audio.played_sfx.has("foul"), "pocket_audio 가 foul 효과음을 받았어요")
	# 7-3: 효과음을 말하는 동안 줄이기 (duck), 굴러가는 소리, 배경 음악
	var a2 := PocketAudio.new()
	root.add_child(a2)
	await process_frame
	var talk := {"on": false}
	a2.is_speaking = func() -> bool: return talk["on"]
	talk["on"] = true
	await process_frame
	await process_frame
	check(a2.ducked, "캐릭터가 말하면 효과음을 줄여요 (duck)")
	talk["on"] = false
	await process_frame
	await process_frame
	check(not a2.ducked, "말이 끝나면 되돌려요")
	a2.start_roll()
	check(a2.rolling_sound(), "공이 굴러가면 굴러가는 소리가 나요")
	a2.stop_roll()
	check(not a2.rolling_sound(), "멈추면 굴러가는 소리를 꺼요")
	a2.set_bgm("menu")
	check(a2.is_bgm_playing() and a2.log_lines.any(func(l): return l.begins_with("[BGM] 시작")), "처음 메뉴 배경 음악이 켜져요 ([BGM] 로그)")
	a2.set_bgm("game")
	check(a2.log_lines.any(func(l): return l.contains("작게 (게임 중)")), "게임 중에는 배경 음악이 작아져요")
	a2.set_enabled(false)
	check(not a2.is_bgm_playing(), "소리를 끄면(S) 배경 음악도 꺼요")
	check(PocketButtonSounds.sound_for(Button.new()) == "select", "버튼 기본 소리는 select")
	var cancel_button := Button.new()
	cancel_button.text = "그만두기"
	check(PocketButtonSounds.sound_for(cancel_button) == "cancel", "그만두기 버튼은 cancel 소리")
	var friend_button := Button.new()
	friend_button.set_meta("sfx", "bubble")
	check(PocketButtonSounds.sound_for(friend_button) == "bubble", "친구 버튼은 bubble 소리")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
