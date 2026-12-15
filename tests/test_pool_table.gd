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
				if a < b and s[a].distance_to(s[b]) < table.ball_radius * 2.0 + 4.0:
					gap_ok = false
	check(gap_ok, "흩어진 공끼리 안 겹쳐요 (공 지름 + 4mm 이상)")
	check(pocket_ok, "포켓에서 250mm 이상")
	check(edge_ok, "당구대 안, 출발 쪽 가장자리에서 400mm 이상")

	# 포켓
	check(table.pockets().size() == 6, "포켓 6개")
	check(table.nearest_pocket(rect.position + Vector2(50, 40)) == rect.position, "왼쪽 위 구석 근처 → 왼쪽 위 포켓")
	check(table.nearest_pocket(rect.end - Vector2(60, 30)) == rect.end, "오른쪽 아래 구석 근처 → 오른쪽 아래 포켓")

	# 매트 크기에 비례
	var small := PoolTable.new(Vector2(2210, 960))
	check(small.table_rect().is_equal_approx(Rect2(450, 100, 1660, 760)), "작은 매트: 왼쪽은 비례, 위·아래·오른쪽은 포켓 여백(100mm)")

	# 난이도별 맞힘 거리 141 / 106 / 81, 흩어지기 간격이 달라져요
	var expected := [201.0, 148.5, 111.0]
	var gaps := []
	for i in 3:
		var t := PoolTable.new(PoolTable.REF_MAT, PocketSettings.DIFFICULTIES[i]["radius"])
		check(is_equal_approx(t.hit_distance(), expected[i]), "난이도 %d 맞힘 거리 %.0f" % [i, t.hit_distance()])
		var sc := t.scatter_positions(5, range(1, 16))
		var closest := INF
		for a in sc:
			for b in sc:
				if a < b:
					closest = minf(closest, sc[a].distance_to(sc[b]))
		check(closest >= t.hit_distance() * 2.0 + PoolTable.SCATTER_EXTRA_GAP, "난이도 %d 흩어지기 간격" % i)
		gaps.append(t.hit_distance() * 2.0 + PoolTable.SCATTER_EXTRA_GAP)
		var rk := t.rack_positions()
		# 공 둘레: 중심에서 (반지름+21-1) 은 맞고 +1 은 안 맞음 (출발 쪽으로 재요)
		check(t.hit_test(rk[1] + Vector2(-(t.hit_distance() - 1.0), 0), rk) == 1, "난이도 %d 경계 안" % i)
		check(t.hit_test(rk[1] + Vector2(-(t.hit_distance() + 1.0), 0), rk) == 0, "난이도 %d 경계 밖" % i)
	check(gaps[0] > gaps[1] and gaps[1] > gaps[2], "난이도가 어려울수록 간격이 작아요")

	# 8번 다시 놓기: 빈 자리 찾기
	var spot := table.free_spot(rect.get_center(), {1: rect.get_center() + Vector2(50, 0)})
	check(rect.has_point(spot) and spot.distance_to(rect.get_center() + Vector2(50, 0)) >= table.hit_distance() * 2.0, "free_spot: 다른 공과 안 겹치는 자리")
	check(table.free_spot(rect.get_center(), {}) == rect.get_center(), "free_spot: 비어 있으면 가운데")

	# 공 크기 1.5배 (지름 360 / 255 / 180)
	check(is_equal_approx(PoolTable.RADIUS_AMATEUR * 2.0, 360.0), "아마추어 지름 360mm")
	check(PoolTable.RADIUS_AMATEUR > PoolTable.RADIUS_PRO and PoolTable.RADIUS_PRO > PoolTable.RADIUS_TOUR, "아마 > 프로 > 투어프로")
	var big := PoolTable.new(Vector2(4420, 1920), PoolTable.RADIUS_AMATEUR, Vector3(300, 960, 150))
	check(is_equal_approx(big.ball_radius, 180.0), "기준 매트에서 아마추어는 줄지 않아요")
	check(is_equal_approx(big.hit_distance(), 180.0 + PoolTable.GOLF_BALL_RADIUS), "맞힘 거리가 공 크기를 따라가요")
	var small_mat := PoolTable.new(Vector2(3000, 1000), PoolTable.RADIUS_AMATEUR, Vector3(300, 500, 150))
	check(small_mat.ball_radius > 61.5 * 1.3, "작은 매트 아마추어가 예전(61.5)보다 확실히 커요 (%.1f)" % small_mat.ball_radius)
	# 7-1: 작은 매트(시뮬레이터 3000x1000, 2000x1000)에서도 랙·포켓·흩어지기가 다 들어가요
	for mat in [Vector2(4420, 1920), Vector2(3000, 1000), Vector2(2000, 1000)]:
		var radii := []
		for wanted in [PoolTable.RADIUS_AMATEUR, PoolTable.RADIUS_PRO, PoolTable.RADIUS_TOUR]:
			var start := Vector3(300.0, mat.y / 2.0, 150.0)
			var tb := PoolTable.new(mat, wanted, start)
			var label := "매트 %dx%d 공 %.0f" % [int(mat.x), int(mat.y), wanted]
			var trect := tb.table_rect()
			radii.append(tb.ball_radius)
			var m := PoolTable.edge_margin()
			var pockets_ok := true
			for pk in tb.pockets():
				if pk.x - 80.0 < 0.0 or pk.y - 80.0 < 0.0 or pk.x + 80.0 > mat.x or pk.y + 80.0 > mat.y:
					pockets_ok = false
			check(pockets_ok, label + ": 포켓 원이 매트 안에 다 들어와요")
			check(trect.position.y >= m - 0.01 and mat.y - trect.end.y >= m - 0.01 and mat.x - trect.end.x >= m - 0.01, label + ": 바깥 여백 >= 포켓 반지름+20")
			check(tb.ball_radius <= wanted + 0.01 and tb.ball_radius * 2.0 <= (mat.y - 2.0 * m) * PoolTable.RACK_OVERHANG / 5.0 + 0.01, label + ": 공 지름이 안쪽 세로에 세모 랙 5줄이 들어가는 크기 이하")
			var rk := tb.rack_positions()
			var rk_ok := rk.size() == 15
			var rack_free := true
			for n in rk:
				if not trect.grow(-0.5).has_point(rk[n]):  # 5% 걸침은 봐줘요 (RACK_OVERHANG)
					rk_ok = false
				for pk in tb.pockets():
					if rk[n].distance_to(pk) < 80.0 + tb.ball_radius:
						rack_free = false
			check(rk_ok, label + ": 랙 15개 중심이 당구대 안에 있어요")
			check(rack_free, label + ": 랙이 포켓과 안 겹쳐요")
			var sc := tb.scatter_positions(7, range(1, 16))
			var sc_ok := sc.size() == 15
			for n in sc:
				if not trect.has_point(sc[n]):
					sc_ok = false
				for other in sc:
					if other != n and sc[n].distance_to(sc[other]) < tb.ball_radius * 2.0:
						sc_ok = false
			check(sc_ok, label + ": 흩어지기 15개 성공 (안 겹침)")
			check(absf(tb.hit_distance() - (tb.ball_radius + 21.0)) < 0.01, label + ": hit_distance 는 공 크기를 따라가요")
			# 출발 원이 왼쪽 포켓과 안 겹쳐요
			for y in [trect.position.y, trect.end.y]:
				check(Vector2(trect.position.x, y).distance_to(Vector2(start.x, start.y)) >= 80.0 + start.z, label + ": 출발 원과 왼쪽 포켓 안 겹침")
		check(radii[0] > radii[1] and radii[1] > radii[2], "매트 %dx%d: 난이도 차이가 남아요 (%s)" % [int(mat.x), int(mat.y), str(radii)])
	check(PoolTable.new(Vector2(4420, 1920), 120.0).ball_radius == 120.0, "기준 매트에서는 공 크기가 그대로예요")
	check(PoolTable.new(Vector2(4420, 1920)).table_rect() == Rect2(900, 100, 3420, 1720), "기준 매트 당구대 자리는 그대로")
	# 구석에 있는 출발 원이면 당구대를 오른쪽으로 밀어요
	var pushed := PoolTable.new(Vector2(3000, 1000), 60.0, Vector3(600.0, 100.0, 150.0))
	check(pushed.table_rect().position.x > 611.0, "출발 원이 포켓을 가리면 당구대를 오른쪽으로 밀어요")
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
