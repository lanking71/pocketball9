extends SceneTree
## 당구대 시험: 랙 모양, 맞힘 판정, 가까운 포켓, 공 크기 자동 맞추기 (랙이 선 안 30mm).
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

	# 흩어지기는 없어졌어요 (함수가 더 없어요)
	check(not table.has_method("scatter_positions") and not table.has_method("free_spot") and not table.has_method("rack_area"), "흩어짐·free_spot·랙 영역 함수는 없어요")

	# 포켓
	check(table.pockets().size() == 6, "포켓 6개")
	check(table.nearest_pocket(rect.position + Vector2(50, 40)) == rect.position, "왼쪽 위 구석 근처 → 왼쪽 위 포켓")
	check(table.nearest_pocket(rect.end - Vector2(60, 30)) == rect.end, "오른쪽 아래 구석 근처 → 오른쪽 아래 포켓")

	# 매트 크기에 비례
	var small := PoolTable.new(Vector2(2210, 960))
	check(small.table_rect().is_equal_approx(Rect2(450, 100, 1660, 760)), "작은 매트: 왼쪽은 비례, 위·아래·오른쪽은 포켓 여백(100mm)")

	# 난이도별 맞힘 거리 (기준 매트 4420x1920 은 이제 아마추어가 줄어요)
	var amateur_r := PoolTable.new().ball_radius
	var wanted := [PoolTable.RADIUS_AMATEUR, PoolTable.RADIUS_PRO, PoolTable.RADIUS_TOUR]
	for i in 3:
		var t := PoolTable.new(PoolTable.REF_MAT, PocketSettings.DIFFICULTIES[i]["radius"])
		check(is_equal_approx(t.ball_radius, amateur_r * wanted[i] / PoolTable.RADIUS_AMATEUR), "난이도 %d 공 크기는 아마추어에 비례 (255/360, 180/360)" % i)
		check(is_equal_approx(t.hit_distance(), t.ball_radius + 21.0), "난이도 %d 맞힘 거리 = 반지름 + 21" % i)
		var rk := t.rack_positions()
		# 공 둘레: 중심에서 (반지름+21-1) 은 맞고 +1 은 안 맞음 (출발 쪽으로 재요)
		check(t.hit_test(rk[1] + Vector2(-(t.hit_distance() - 1.0), 0), rk) == 1, "난이도 %d 경계 안" % i)
		check(t.hit_test(rk[1] + Vector2(-(t.hit_distance() + 1.0), 0), rk) == 0, "난이도 %d 경계 밖" % i)

	# 난이도 설정값 (지름 360 / 255 / 180)
	check(is_equal_approx(PoolTable.RADIUS_AMATEUR * 2.0, 360.0), "아마추어 설정 지름 360mm")
	check(PoolTable.RADIUS_AMATEUR > PoolTable.RADIUS_PRO and PoolTable.RADIUS_PRO > PoolTable.RADIUS_TOUR, "아마 > 프로 > 투어프로")
	# 24번 고치기: 세모 랙 15개가 테두리 흰 선 안쪽 30mm 이상, 포켓과 안 겹치는 가장 큰 크기
	var summary := ""
	for mat in [Vector2(4420, 1920), Vector2(3000, 1000), Vector2(2000, 1000)]:
		var radii := []
		for wanted_r in wanted:
			var start := Vector3(300.0, mat.y / 2.0, 150.0)
			var tb := PoolTable.new(mat, wanted_r, start)
			var label := "매트 %dx%d 공 %.0f" % [int(mat.x), int(mat.y), wanted_r]
			var trect := tb.table_rect()
			radii.append(tb.ball_radius)
			var m := PoolTable.edge_margin()
			var pockets_ok := true
			for pk in tb.pockets():
				if pk.x - 80.0 < 0.0 or pk.y - 80.0 < 0.0 or pk.x + 80.0 > mat.x or pk.y + 80.0 > mat.y:
					pockets_ok = false
			check(pockets_ok, label + ": 포켓 원이 매트 안에 다 들어와요")
			check(trect.position.y >= m - 0.01 and mat.y - trect.end.y >= m - 0.01 and mat.x - trect.end.x >= m - 0.01, label + ": 바깥 여백 >= 포켓 반지름+20")
			check(tb.ball_radius <= wanted_r + 0.01, label + ": 설정 크기보다 커지지 않아요")
			var rk := tb.rack_positions()
			var edge_ok := rk.size() == 15
			var rack_free := true
			var min_edge := INF
			for n in rk:
				var c: Vector2 = rk[n]
				# 공 가장자리 ~ 테두리 선 거리 (왼쪽·위·아래·오른쪽 중 가장 가까운 것)
				var d := minf(minf(c.x - tb.ball_radius - trect.position.x, trect.end.x - c.x - tb.ball_radius),
					minf(c.y - tb.ball_radius - trect.position.y, trect.end.y - c.y - tb.ball_radius))
				min_edge = minf(min_edge, d)
				if d < PoolTable.RACK_EDGE_GAP - 0.01:
					edge_ok = false
				for pk in tb.pockets():
					if c.distance_to(pk) < PoolTable.POCKET_DIAMETER / 2.0 + tb.ball_radius:
						rack_free = false
			check(edge_ok, label + ": 랙 15개가 테두리 선 안쪽 30mm 이상 (가장 가까운 공 %.1fmm)" % min_edge)
			check(rack_free, label + ": 랙이 포켓과 안 겹쳐요")
			check(absf(tb.hit_distance() - (tb.ball_radius + 21.0)) < 0.01, label + ": hit_distance 는 공 크기를 따라가요")
			# 출발 원이 왼쪽 포켓과 안 겹쳐요
			for y in [trect.position.y, trect.end.y]:
				check(Vector2(trect.position.x, y).distance_to(Vector2(start.x, start.y)) >= 80.0 + start.z, label + ": 출발 원과 왼쪽 포켓 안 겹침")
		check(radii[0] > radii[1] and radii[1] > radii[2], "매트 %dx%d: 난이도 차이가 남아요 (%s)" % [int(mat.x), int(mat.y), str(radii)])
		check(is_equal_approx(radii[1] / radii[0], 255.0 / 360.0) and is_equal_approx(radii[2] / radii[0], 180.0 / 360.0), "매트 %dx%d: 프로·투어프로는 255/360, 180/360 비율" % [int(mat.x), int(mat.y)])
		check(radii[0] <= PoolTable.RADIUS_AMATEUR + 0.01, "매트 %dx%d: 아마추어는 360mm 를 못 넘어요" % [int(mat.x), int(mat.y)])
		summary += "  매트 %dx%d: 아마추어 지름 %.1f / 프로 %.1f / 투어프로 %.1f mm\n" % [int(mat.x), int(mat.y), radii[0] * 2.0, radii[1] * 2.0, radii[2] * 2.0]
	print("공 지름 표 (출발 원 반지름 150mm 가정)\n" + summary)
	# 한 칸(0.5mm) 더 키우면 선 안 30mm 가 깨져요 = 정말 가장 큰 크기예요
	for mat in [Vector2(4420, 1920), Vector2(3000, 1000), Vector2(2000, 1000)]:
		var tb2 := PoolTable.new(mat, PoolTable.RADIUS_AMATEUR, Vector3(300.0, mat.y / 2.0, 150.0))
		check(tb2.ball_radius < PoolTable.RADIUS_AMATEUR and not tb2._rack_fits(tb2.ball_radius + 0.5), "매트 %dx%d: 가장 큰 크기 (0.5mm 더 키우면 넘쳐요)" % [int(mat.x), int(mat.y)])
	check(PoolTable.new(Vector2(4420, 1920), 120.0).ball_radius < 120.0, "기준 매트에서도 큰 공은 줄어들어요 (선 안 30mm)")
	check(PoolTable.new(Vector2(6000, 3000), PoolTable.RADIUS_AMATEUR).ball_radius == PoolTable.RADIUS_AMATEUR, "아주 큰 매트에서는 설정 크기 그대로")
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
