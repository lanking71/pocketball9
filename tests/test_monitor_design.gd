extends SceneTree
## 모니터 디자인 시험 (7-2): 테마, 배경, 작은 당구대, 사건 등급, 결과 카드 자료, 소리 겹침 막기, 자리.
## 실행: godot --headless -s res://tests/test_monitor_design.gd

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
	var theme := PoolTheme.make()
	check(theme.pattern == "pool" and theme.players.size() == 4 and theme.lights.size() == 4, "당구장 테마: 무늬 pool, 선수 4색, 조명 4색")
	check(PoolBackdrop.new() is ThemedBackdrop, "PoolBackdrop 은 하네스 ThemedBackdrop 을 이어받아요")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 12:
		await process_frame
	check(ShowTheme.current.pattern == "pool", "시작하면 당구장 테마가 적용돼요")
	check(ShowFace.drawer.is_valid(), "결과 카드가 바다 친구 그림을 쓰도록 끼워졌어요")
	check(main.effects is PoolEffects and main.monitor_fx.effects == main.effects, "하네스 연출 묶음이 모니터 연출에 이어졌어요")
	main.game.set_setting("difficulty", 0)
	main._on_setup_start(3, ["penguin", "seal", "turtle"])
	await create_timer(3.0).timeout
	var game: PocketballGame = main.game
	# 자리: 작은 당구대·카드·공 줄이 화면 안에 있고 서로 안 겹쳐요
	var view: PoolView = main.pool_view
	var screen_rect := Rect2(Vector2.ZERO, view.screen)
	check(screen_rect.encloses(view.live_rect) and main.live_table.size == view.live_rect.size, "작은 당구대 자리가 화면 안이에요")
	# 작은 당구대 숫자: 당구대가 180도 같이 돌아도 숫자만은 바로 서요 (판 변환을 되돌리는 각도 PI)
	main.live_table.rotated = false
	check(is_zero_approx(main.live_table._number_fix()) and main.live_table._base() == Transform2D.IDENTITY, "안 돌 때: 숫자 보정 없음")
	main.live_table.rotated = true
	check(is_equal_approx(main.live_table._number_fix(), PI) and main.live_table._base() == Transform2D(PI, main.live_table.size), "180도 돌 때: 숫자만 PI 더 돌려 바로 세워요")
	main.live_table.rotated = false
	var spots: Array = view.card_spots()
	check(spots.size() == 3, "사람 카드 3장")
	check(view._rect_cards[0].end.x <= view._rect_cards[1].position.x, "카드끼리 안 겹쳐요")
	check(view._rect_cards[0].end.y <= view._rect_strip.position.y, "카드와 공 줄이 안 겹쳐요")
	check(view.live_rect.end.y <= view._rect_turn.position.y, "작은 당구대와 차례 칸이 안 겹쳐요")
	# 사건 → 등급이 하네스 tier_played 신호로 나와요
	var tiers: Array[String] = []
	main.effects.tier_played.connect(func(t): tiers.append(t))
	var heard: Array[String] = []
	main.sounds.played.connect(func(n): heard.append(n))
	main.monitor_fx.clear()  # 시작 때 줄 선 GAME START 는 비워요
	main.monitor_fx.play("FOUL", {"player": 0, "next": 1})
	await create_timer(0.3).timeout
	check(tiers.has("miss"), "파울 = miss 등급")
	main.monitor_fx.clear()
	tiers.clear()
	main.monitor_fx.play("POCKET", {"player": 0, "ball": 3, "streak": 2})
	await create_timer(0.3).timeout
	check(tiers.has("great"), "2연속 = great 등급")
	check(heard.has("cheer"), "great 는 환호(cheer)를 하네스 소리판으로 내요")
	check(not heard.has("hit_great") and not heard.has("miss"), "포켓볼 소리와 겹치는 하네스 소리는 건너뛰어요")
	main.monitor_fx.clear()
	# 결과 카드 자료
	game.game_match.finish_hole(1)
	game.last_hole_winner = 1
	var card: Dictionary = game.scorecard_data()
	check(card["players"].size() == 3 and card["holes"] == 9, "스코어카드: 3명 9홀")
	check(card["players"][1]["wins"].has(0) and card["players"][1]["winner"], "이긴 사람 칸이 금색 동그라미 + 줄 반짝")
	check(card["players"][1]["face"] == "seal", "스코어카드에 바다 친구 이름표")
	var champ: Dictionary = game.champion_data()
	check(champ["winners"].size() >= 1 and champ["lines"].size() == 3, "우승 화면: 우승자와 점수 줄")
	# 작은 당구대: 공을 넣으면 포켓으로 굴러 들어가요
	var table: LiveTable = main.live_table
	await process_frame
	game.effect.emit("POCKET", {"player": 0, "ball": 1, "streak": 1})
	check(table._sinking.size() == 1, "넣은 공이 작은 당구대에서 포켓으로 굴러가요")
	table.start_track()
	table.add_point_mm(Vector2(500, 500))
	table.add_point_mm(Vector2(900, 700))
	check(table.rolling and table.trail.size() == 2, "굴러가는 동안 골프공 꼬리가 쌓여요")
	table.finish_track()
	check(not table.rolling and table.visible, "멈춰도 작은 당구대는 그대로 보여요")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
