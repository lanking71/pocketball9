extends SceneTree
## 연출 시험: 공 번호 그림 크기, 연출 줄 서기, 게임이 보내는 연출 신호.
## 실행: godot --headless -s res://tests/test_effects.gd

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
	# 1) 공 번호 그림: 난이도별 공 크기(지름 240/170/120mm)에서 숫자가 흰 동그라미 안에 들어가요
	for diameter in [240.0, 170.0, 120.0]:
		for n in range(1, 16):
			var layout := PocketballGame.number_layout(n, diameter / 2.0, 0.4)
			var disc: float = layout["disc_px"]
			var font: int = layout["font_px"]
			var digits := str(n).length()
			check(font >= 10, "공 번호 %d (지름 %d) 글자 크기가 최소 이상" % [n, int(diameter)])
			check(float(font) * digits * 0.6 <= disc * 1.15 or font == 10, "공 번호 %d (지름 %d) 가 동그라미 안에 들어가요" % [n, int(diameter)])

	# 2) 연출 줄 서기
	var fx := MonitorFx.new()
	root.add_child(fx)
	fx.play("FOUL", {"player": 0})
	fx.play("MISS", {"player": 1})
	check(fx.pending_kinds() == ["FOUL", "MISS"], "연출이 들어온 순서대로 줄을 서요")
	for i in 3:
		await process_frame
	check(fx.current.get("kind", "") == "FOUL", "먼저 들어온 것부터 보여 줘요")
	check(fx.pending_kinds() == ["FOUL", "MISS"], "첫 연출 중에 둘째가 기다려요")
	var dur: float = fx.current["dur"]
	check(dur <= 1.5, "FOUL 연출은 1.5초 안")
	await create_timer(dur + 0.3).timeout
	check(fx.current.get("kind", "") == "MISS", "첫 연출이 끝나면 둘째가 나와요")
	await create_timer(1.3).timeout
	check(not fx.busy(), "다 끝나면 비어요")
	fx.play("EIGHT_BALL", {"player": 0})
	await process_frame
	await process_frame
	check(fx.last_tier == "legend", "8 BALL 은 전설(legend) 등급")
	fx.play("CLEAR")
	check(not fx.busy(), "CLEAR 는 모두 지워요")
	# 사건 → 등급 (하네스 ShowEffects 의 5등급)
	var tiers := {"FOUL": "miss", "MISS": "miss", "EARLY8": "miss", "GROUP": "good", "START": "good",
		"LAST": "great", "EIGHT_BALL": "legend", "RUN_OUT": "legend", "PERFECT": "legend"}
	for kind in tiers:
		check(fx.describe({"kind": kind, "data": {"player": 0}})["tier"] == tiers[kind], "%s 는 %s 등급" % [kind, tiers[kind]])
	check(fx.describe({"kind": "POCKET", "data": {"player": 0, "ball": 3, "streak": 1}})["tier"] == "good", "공 1개 넣음 = good")
	check(fx.describe({"kind": "POCKET", "data": {"player": 0, "ball": 3, "streak": 2}})["tier"] == "great", "2연속 = great")
	check(fx.describe({"kind": "PERFECT", "data": {"player": 0}})["text"] == "PERFECT!", "PERFECT 큰 글씨")
	check(not fx.describe({"kind": "START", "data": {"player": 0}})["sub"].contains("브레이크"), "시작 글에 브레이크 말이 없어요")
	check(fx.describe({"kind": "POCKET", "data": {"player": 0, "ball": 3, "streak": 1}})["text"] == "3번 IN!", "3번 IN! 글자")
	check(MonitorFx._has_batchim("펭귄") and not MonitorFx._has_batchim("문어"), "받침: 펭귄은 O, 문어는 X")

	# 3) 게임이 보내는 연출 신호
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 10:
		await process_frame
	main._on_setup_start(2, ["penguin", "seal"])
	var game: PocketballGame = main.game
	game.set_setting("difficulty", 0)  # 저장된 설정이 달라도 같은 조건으로
	var seen: Array = []
	var sounds: Array = []
	game.effect.connect(func(kind, _data): seen.append(kind))
	game.sfx_requested.connect(func(sfx_name): sounds.append(sfx_name))
	var map: MatMapping = main.tracker_client.mapping
	main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[2]), "시험")
	await create_timer(0.2).timeout
	check(seen.has("GROUP") and seen.has("POCKET"), "첫 공이 들어가면 GROUP·POCKET 연출")
	check(sounds.has("pocket") and not sounds.has("break"), "소리 자리(play_sfx)로 pocket 이 나가고 break 는 안 나가요")
	seen.clear()
	# 다른 종류(띠공)를 맞히면 파울
	var stripe := 0
	for n in game.balls:
		if n > 8:
			stripe = n
			break
	main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[stripe]), "시험")
	await create_timer(0.2).timeout
	check(seen.has("FOUL"), "다른 종류 공 → FOUL 연출")
	check(main.monitor_fx.pending_kinds().has("FOUL") or main.monitor_fx.busy(), "모니터 연출에 FOUL 이 줄 섰어요")
	check(sounds.has("foul"), "foul 소리 자리")
	# 공 두 번 연속 멈춤 → 연출이 순서대로 줄 서요
	main.monitor_fx.clear()
	seen.clear()
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(100, 100)), "시험")  # 당구대 밖 = 파울
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(100, 100)), "시험")
	await create_timer(0.1).timeout
	var kinds: Array = main.monitor_fx.pending_kinds()
	check(kinds.size() >= 2, "연출 중 공이 두 번 멈추면 결과가 둘 다 줄 서요")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
