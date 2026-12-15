class_name PocketballGame
extends MatGame
## 포켓볼 퍼팅: 매트에 당구대와 세모 랙 15개를 그리고, 공이 멈춘 자리가 어느 당구공인지 판정해요.
## 단계 2: 공이 움직이는 모습(브레이크로 흩어짐, 포켓으로 쏙)까지. 차례·종류·승패 규칙은 단계 3에서 붙여요.

## 진짜 당구공 색 (1~7, 8). 9~15 는 1~7 과 같은 색 + 흰 띠.
const BALL_COLORS := {
	1: Color(1.0, 0.85, 0.1), 2: Color(0.1, 0.3, 0.85), 3: Color(0.9, 0.1, 0.1),
	4: Color(0.5, 0.15, 0.7), 5: Color(1.0, 0.5, 0.05), 6: Color(0.05, 0.6, 0.25),
	7: Color(0.5, 0.15, 0.1), 8: Color(0.04, 0.04, 0.04)}
const FELT_COLOR := Color(0.03, 0.27, 0.12)
const LINE_COLOR := Color.WHITE
const CIRCLE_POINTS := 40
const SCATTER_SECONDS := 1.0
const SINK_SECONDS := 0.6
const MAX_BREAK_POCKETED := 3
## 가짜 볼트래커(tools/mock_golf_tracker.py)가 읽는 공 자리 파일 이름
const MOCK_FILE := "mock_balls.json"

var table := PoolTable.new()
## 지금 당구대 위 공들 (번호 -> mm 자리). 이미 들어간 공은 없어요. 판정은 이걸로 해요.
var balls: Dictionary = {}
## 들어간 공 번호들
var pocketed: Array[int] = []
## 브레이크로 랙이 흩어졌는지
var broken := false
## 마지막으로 멈춘 자리 (mm). 다음 공까지 흰 점으로 남겨요.
var last_stop := Vector2.INF
## 시험용: 0보다 크면 브레이크 때 이 씨앗을 써요 (아니면 무작위)
var forced_seed := 0
## 시험용: 브레이크 때 들어갈 공 수를 정해요 (-1 = 무작위 0~3)
var forced_pocket_count := -1
## 공이 움직이는 연출 (아래는 그림용이고 판정에는 안 써요)
var _scatter_from: Dictionary = {}
var _scatter_t := 1.0
var _ghosts: Dictionary = {}    ## 흩어지는 동안 보이다가 곧 포켓으로 들어갈 공 (번호 -> 자리)
var _sinking: Dictionary = {}   ## 포켓으로 굴러가는 공 (번호 -> {from, to, k})
var _tweens: Array[Tween] = []
var _mat_seen := Vector2.ZERO


func title() -> String:
	return "포켓볼 퍼팅"


func reset() -> void:
	last_stop = Vector2.INF
	_new_rack()
	queue_redraw()


func relayout() -> void:
	var mat := mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	if mat != _mat_seen:
		_new_rack()  # 매트 크기가 바뀔 때만 다시 놓아요 (C 맞추기로는 공 자리가 안 바뀌어요)
	queue_redraw()


func _new_rack() -> void:
	_stop_animations()
	_mat_seen = mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	table = PoolTable.new(_mat_seen, table.ball_radius)
	balls = table.rack_positions()
	pocketed.clear()
	broken = false
	_save_balls()


func _stop_animations() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_scatter_from.clear()
	_scatter_t = 1.0
	_ghosts.clear()
	_sinking.clear()


## "3번 공 맞힘 (단색)" 같은 글
static func ball_text(n: int) -> String:
	match PoolTable.group_of(n):
		"EIGHT":
			return "8번 공!"
		"SOLID":
			return "%d번 공 맞힘 (단색)" % n
		"STRIPE":
			return "%d번 공 맞힘 (줄무늬)" % n
	return ""


## 멈춘 자리가 볼트래커 홀컵 자리인지 (HOLE_IN 은 main 까지 "그 자리에 멈춤" 으로만 넘어와요)
func _in_hole(mm: Vector2) -> bool:
	if mapping == null:
		return false
	for hole in mapping.holes:
		if mm.distance_to(Vector2(float(hole["x_mm"]), float(hole["y_mm"]))) <= MatMapping.HOLE_RADIUS_MM:
			return true
	return false


func ball_stopped(_point: Vector2, mm: Vector2) -> Dictionary:
	if balls.is_empty() and pocketed.is_empty():
		_new_rack()
	_snap_animations()
	last_stop = mm
	queue_redraw()
	if _in_hole(mm):
		return {"text": "파울 (홀컵)", "hit": false}
	var n := table.hit_test(mm, balls)
	if n == -1:
		return {"text": "파울 (당구대 밖)", "hit": false}
	if not broken:
		var area := table.rack_area()
		if n > 0 or mm.distance_to(area["center"]) <= area["radius"]:
			return {"text": _break(), "hit": true}
	if n == 0:
		return {"text": "미스 (아무 공도 안 맞음)", "hit": false}
	_pocket(n)
	return {"text": ball_text(n), "hit": true}


func ball_lost() -> Dictionary:
	return {"text": "파울 (매트 밖)", "hit": false}


## 브레이크: 15개가 흩어지고, 8번 빼고 0~3개가 포켓으로 들어가요. 알릴 글을 돌려줘요.
func _break() -> String:
	broken = true
	var seed_value := forced_seed if forced_seed > 0 else randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var numbers: Array = balls.keys()
	numbers.sort()
	var target := table.scatter_positions(seed_value, numbers)
	_scatter_from = balls.duplicate()
	var candidates: Array = numbers.filter(func(n): return n != 8)
	var count := forced_pocket_count if forced_pocket_count >= 0 else rng.randi_range(0, MAX_BREAK_POCKETED)
	var going: Array = []
	for i in mini(count, candidates.size()):
		going.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
	going.sort()
	balls = target.duplicate()
	for n in going:
		_ghosts[n] = balls[n]
		balls.erase(n)
		pocketed.append(n)
	_save_balls()
	_scatter_t = 0.0
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_method(func(t: float): _scatter_t = t; queue_redraw(), 0.0, 1.0, SCATTER_SECONDS)
	tween.tween_callback(func():
		_scatter_from.clear()
		for n in going:
			_start_sink(n, _ghosts[n])
		_ghosts.clear())
	if going.is_empty():
		return "브레이크! 공이 흩어졌어요 (들어간 공 없음)"
	return "브레이크! 공이 흩어졌어요 (포켓에 %d개)" % going.size()


## 맞힌 공을 당구대에서 빼고, 가장 가까운 포켓으로 굴려요
func _pocket(n: int) -> void:
	var from: Vector2 = balls[n]
	balls.erase(n)
	pocketed.append(n)
	_save_balls()
	_start_sink(n, from)


func _start_sink(n: int, from: Vector2) -> void:
	_sinking[n] = {"from": from, "to": table.nearest_pocket(from), "k": 0.0}
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_method(func(k: float):
		if _sinking.has(n):
			_sinking[n]["k"] = k
		queue_redraw(), 0.0, 1.0, SINK_SECONDS)
	tween.tween_callback(func():
		_sinking.erase(n)
		queue_redraw())
	queue_redraw()


## 움직이던 연출을 바로 끝난 모습으로 (다음 공이 멈췄을 때)
func _snap_animations() -> void:
	_stop_animations()
	queue_redraw()


## 모니터에 보여 줄 "남은 공 줄" (BBCode). 들어간 공은 흐리게.
func balls_bbcode() -> String:
	var parts: PackedStringArray = []
	for n in range(1, 16):
		var color := "#444444" if pocketed.has(n) else ("#ffffff" if n != 8 else "#ffd24a")
		parts.append("[color=%s]%d[/color]" % [color, n])
	return "[center]" + "  ".join(parts) + "[/center]"


## 가짜 볼트래커가 읽는 공 자리 파일 (판정에는 안 써요)
func _save_balls() -> void:
	if table == null:
		return
	var positions := {}
	for n in balls:
		positions[str(n)] = [snappedf(balls[n].x, 0.1), snappedf(balls[n].y, 0.1)]
	var area := table.rack_area()
	var rect := table.table_rect()
	var data := {
		"balls": positions, "broken": broken, "pocketed": pocketed,
		"mat": [table.mat_mm.x, table.mat_mm.y],
		"table": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"hit_distance": table.hit_distance(),
		"rack": {"center": [area["center"].x, area["center"].y], "radius": area["radius"]}}
	var file := FileAccess.open(SettingsStore.location().path_join(MOCK_FILE), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()


# ---------- 그리기 ----------

func _draw() -> void:
	if mapping == null:
		return
	if balls.is_empty():
		_new_rack()
	_draw_table()
	for n in balls:
		_draw_ball(n, _shown_pos(n, balls[n]))
	for n in _ghosts:
		_draw_ball(n, _shown_pos(n, _ghosts[n]))
	for n in _sinking:
		var sink: Dictionary = _sinking[n]
		var k: float = sink["k"]
		var eased := 1.0 - (1.0 - k) * (1.0 - k)
		_draw_ball(n, sink["from"].lerp(sink["to"], eased), 1.0 - 0.7 * k, 1.0 - k)
	if last_stop != Vector2.INF:
		_draw_polygon_mm(_circle_mm(last_stop, 16.0), Color.WHITE)


## 흩어지는 동안에는 처음 자리에서 새 자리로 움직이는 중간 자리
func _shown_pos(n: int, target: Vector2) -> Vector2:
	if _scatter_from.has(n):
		var eased := 1.0 - (1.0 - _scatter_t) * (1.0 - _scatter_t)
		return _scatter_from[n].lerp(target, eased)
	return target


func _px(mm: Vector2) -> Vector2:
	return mapping.mm_to_pixel(mm)


func _draw_table() -> void:
	var t := table.table_rect()
	var corners := PackedVector2Array([
		_px(t.position), _px(Vector2(t.end.x, t.position.y)), _px(t.end), _px(Vector2(t.position.x, t.end.y))])
	draw_colored_polygon(corners, FELT_COLOR)
	var outline := corners.duplicate()
	outline.append(corners[0])
	draw_polyline(outline, LINE_COLOR, 6.0)
	for pocket in table.pockets():
		var ring := _circle_mm(pocket, PoolTable.POCKET_DIAMETER / 2.0)
		_draw_polygon_mm(ring, Color(0, 0, 0))
		var line := PackedVector2Array()
		for p in ring:
			line.append(_px(p))
		line.append(line[0])
		draw_polyline(line, LINE_COLOR, 5.0)


func _draw_ball(n: int, center: Vector2, grow := 1.0, alpha := 1.0) -> void:
	var r := table.ball_radius * grow
	var base: Color = BALL_COLORS[n if n <= 8 else n - 8]
	# 흰 테두리 (8번은 두껍게), 그 안에 공 색
	var rim := r * (0.16 if n == 8 else 0.08)
	_draw_polygon_mm(_circle_mm(center, r), _fade(LINE_COLOR, alpha))
	_draw_polygon_mm(_circle_mm(center, r - rim), _fade(base, alpha))
	if n > 8:
		_draw_stripe(center, r - rim, alpha)
		_draw_polygon_mm(_circle_mm(center, r * 0.5), _fade(base, alpha))
	# 가운데 큰 흰 숫자
	var size := mapping.mm_size_to_pixel(center, Vector2(r, r))
	var font := ThemeDB.fallback_font
	var font_size := int(maxf(12.0, size.y * 0.9))
	var text := str(n)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := _px(center) + Vector2(-text_size.x / 2.0, font.get_ascent(font_size) - text_size.y / 2.0)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _fade(LINE_COLOR, alpha))


## 줄무늬 공의 가운데 흰 띠
func _draw_stripe(center: Vector2, r: float, alpha := 1.0) -> void:
	var half := asin(0.5)
	var band := PackedVector2Array()
	for i in range(0, 11):
		var a := -half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	for i in range(0, 11):
		var a := PI - half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	_draw_polygon_mm(band, _fade(LINE_COLOR, alpha))


func _circle_mm(center: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		var a := TAU * i / CIRCLE_POINTS
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


func _draw_polygon_mm(points_mm: PackedVector2Array, color: Color) -> void:
	var points := PackedVector2Array()
	for p in points_mm:
		points.append(_px(p))
	draw_colored_polygon(points, color)


static func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)
