extends SceneTree
## 시뮬레이터 매트(3000x1000)에서도 첫 공이 에러 없이 끝나고 소리 신호가 나가는지, 랙이 선 안 30mm 인지
## 실행: godot --headless -s res://tests/test_small_mat.gd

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
	for i in 10:
		await process_frame
	var map: MatMapping = main.tracker_client.mapping
	map.set_mat_mm(Vector2(3000, 1000))
	main._on_setup_start(2, ["penguin", "seal"])
	var game: PocketballGame = main.game
	for d in 3:
		game.set_setting("difficulty", d)
		main._on_setup_start(2, ["penguin", "seal"])  # 처음부터 (난이도는 새 판부터 적용돼요)
		var rect := game.table.table_rect()
		var inside := true
		for n in game.balls:
			if not rect.has_point(game.balls[n]):
				inside = false
		check(game.balls.size() == 15 and inside, "3000x1000 난이도 %d: 랙 15개가 당구대 안" % d)
		var inner := rect.grow(-PoolTable.RACK_EDGE_GAP)
		var gap_ok := true
		for n in game.balls:
			var c: Vector2 = game.balls[n]
			var r := game.table.ball_radius
			gap_ok = gap_ok and c.x - r >= inner.position.x - 0.01 and c.x + r <= inner.end.x + 0.01 and c.y - r >= inner.position.y - 0.01 and c.y + r <= inner.end.y + 0.01
		check(gap_ok, "3000x1000 난이도 %d: 공 15개가 선 안쪽 30mm (공 지름 %.0fmm)" % [d, game.table.ball_radius * 2.0])
		var sfxs: Array = []
		var cb := func(sfx_name): sfxs.append(sfx_name)
		game.sfx_requested.connect(cb)
		main.input_source.report_ball_stop(map.mm_to_pixel(game.balls[3]), "시험")
		await create_timer(0.2).timeout
		check(sfxs.has("pocket") and not sfxs.has("break"), "3000x1000 난이도 %d: 포켓 소리가 나가요 (에러로 멈추지 않아요)" % d)
		check(game.balls.size() == 14, "3000x1000 난이도 %d: 3번만 빠지고 공 14개" % d)
		game.sfx_requested.disconnect(cb)
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
