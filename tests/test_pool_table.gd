extends SceneTree
## 당구대 시험: 랙 모양, 맞힘 판정, 흩어짐, 가까운 포켓, 게임 장면 전체.
## 실행: godot --headless -s res://tests/test_pool_table.gd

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
	var table := PoolTable.new()
	var rect := table.table_rect()
	var rack := table.rack_positions()
	var r := table.ball_radius

	# 랙
	check(rack.size() == 15, "공 15개")
	var inside := true
	for n in rack:
		inside = inside and rect.has_point(rack[n])
	check(inside, "15개 모두 당구대 안")
	var min_x := 1
	for n in rack:
		if rack[n].x < rack[min_x].x:
			min_x = n
	check(min_x == 1 and is_equal_approx(rack[1].x, rack.values().map(func(p): return p.x).min()), "1번이 가장 출발 쪽")
	var rows := {}
	for n in rack:
		var key := snappedf(rack[n].x, 0.01)
		rows[key] = rows.get(key, []) + [n]
	var xs := rows.keys()
	xs.sort()
	check(xs.size() == 5, "5줄")
	for i in 5:
		check(rows[xs[i]].size() == i + 1, "%d째 줄에 공 %d개" % [i + 1, i + 1])
	check(rack[8].is_equal_approx(Vector2(xs[2], rect.position.y + rect.size.y / 2.0)), "8번은 셋째 줄 가운데")
	var back: Array = rows[xs[4]]
	back.sort_custom(func(a, b): return rack[a].y < rack[b].y)
	var groups := [PoolTable.group_of(back[0]), PoolTable.group_of(back[4])]
	groups.sort()
	check(groups == ["SOLID", "STRIPE"], "맨 뒷줄 두 구석은 단색·줄무늬 하나씩: " + str(groups))
	check(is_equal_approx(rect.end.x - (xs[4] + r), PoolTable.RACK_BACK_GAP), "맨 뒷줄은 오른쪽 끝에서 100mm 안쪽")
	var apart := true
	for a in rack:
		for b in rack:
			if a < b and rack[a].distance_to(rack[b]) < 2.0 * r - 0.01:
				apart = false
	check(apart, "공끼리 겹치지 않음")
	check(table.rack_positions(9) == rack, "같은 seed 는 같은 랙")

	# group_of
	check(PoolTable.group_of(1) == "SOLID" and PoolTable.group_of(7) == "SOLID", "1·7 단색")
	check(PoolTable.group_of(8) == "EIGHT", "8번")
	check(PoolTable.group_of(9) == "STRIPE" and PoolTable.group_of(15) == "STRIPE", "9·15 줄무늬")

	# 맞힘 판정 (1번에서 출발 쪽(-x)으로 재요. 다른 공이 없는 쪽이에요)
	var reach := r + PoolTable.GOLF_BALL_RADIUS
	check(table.hit_test(rack[1], rack) == 1, "1번 중심 = 1")
	check(table.hit_test(rack[1] + Vector2(-(reach - 1.0), 0), rack) == 1, "반지름+21-1mm = 1")
	check(table.hit_test(rack[1] + Vector2(-(reach + 1.0), 0), rack) == 0, "반지름+21+1mm = 0")
	check(table.hit_test(rack[8], rack) == 8, "8번 중심 = 8")
	var two := {1: Vector2(2000, 900), 2: Vector2(2200, 900)}
	check(table.hit_test(Vector2(2110, 900), two) == 2, "두 공에 걸치면 더 가까운 공")
	check(table.hit_test(rect.position - Vector2(10, 10), rack) == -1, "당구대 밖 = -1")
	check(table.hit_test(Vector2(100, 900), rack) == -1, "출발 쪽 매트 = -1")
	check(table.hit_test(Vector2(1500, 900), rack) == 0, "빈 곳 = 0")

	# 흩어짐
	var all := range(1, 16)
	var s1 := table.scatter_positions(42, all)
	var s2 := table.scatter_positions(42, all)
	check(s1.size() == 15 and s1 == s2, "같은 seed = 같은 결과")
	check(table.scatter_positions(43, all) != s1, "다른 seed = 다른 결과")
	var gap_ok := true
	var pocket_ok := true
	var edge_ok := true
	for seed_value in [1, 2, 3, 42, 777]:
		var s := table.scatter_positions(seed_value, all)
		gap_ok = gap_ok and s.size() == 15
		for a in s:
			edge_ok = edge_ok and rect.has_point(s[a]) and s[a].x - rect.position.x >= PoolTable.SCATTER_START_EDGE_DISTANCE
			for pocket in table.pockets():
				pocket_ok = pocket_ok and s[a].distance_to(pocket) >= PoolTable.SCATTER_POCKET_DISTANCE
			for b in s:
				if a < b and s[a].distance_to(s[b]) < reach * 2.0 + PoolTable.SCATTER_EXTRA_GAP:
					gap_ok = false
	check(gap_ok, "흩어진 공 간격 (맞힘 거리 x2 + 20mm)")
	check(pocket_ok, "포켓에서 250mm 이상")
	check(edge_ok, "당구대 안, 출발 쪽 가장자리에서 400mm 이상")

	# 포켓
	check(table.pockets().size() == 6, "포켓 6개")
	check(table.nearest_pocket(rect.position + Vector2(50, 40)) == rect.position, "왼쪽 위 구석 근처 → 왼쪽 위 포켓")
	check(table.nearest_pocket(rect.end - Vector2(60, 30)) == rect.end, "오른쪽 아래 구석 근처 → 오른쪽 아래 포켓")

	# 매트 크기에 비례
	var small := PoolTable.new(Vector2(2210, 960))
	check(small.table_rect().is_equal_approx(Rect2(450, 50, 1710, 860)), "작은 매트는 비례해서 줄어요")

	await _scene_test()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 장면 전체를 켜서: 공 멈춤 신호 → 모니터 글씨까지
func _scene_test() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_game_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	await process_frame
	await process_frame
	var map: MatMapping = main.tracker_client.mapping
	var rack: Dictionary = main.game.balls
	main.input_source.report_ball_stop(map.mm_to_pixel(rack[3]), "시험")
	check(main.info_label.text == "3번 공 맞힘 (단색)", "장면: 3번 " + main.info_label.text)
	main.input_source.report_ball_stop(map.mm_to_pixel(rack[11]), "시험")
	check(main.info_label.text == "11번 공 맞힘 (줄무늬)", "장면: 11번 " + main.info_label.text)
	main.input_source.report_ball_stop(map.mm_to_pixel(rack[8]), "시험")
	check(main.info_label.text == "8번 공!", "장면: 8번 " + main.info_label.text)
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(2000, 900)), "시험")
	check(main.info_label.text.begins_with("미스"), "장면: 미스 " + main.info_label.text)
	main.input_source.report_ball_stop(map.mm_to_pixel(Vector2(300, 900)), "시험")
	check(main.info_label.text.begins_with("당구대 밖"), "장면: 당구대 밖 " + main.info_label.text)
	main.queue_free()
	await process_frame
	await process_frame
	_remove_all(tmp)
	SettingsStore.reset()


func _remove_all(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_all(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
