class_name PocketballGame
extends MatGame
## 포켓볼 퍼팅: 매트에 당구대와 세모 랙 15개를 그리고, 공이 멈춘 자리가 어느 당구공인지 판정해요.
## (단계 1: 그리기와 맞힘 판정만. 8볼 규칙은 단계 3에서)

## 진짜 당구공 색 (1~7, 8). 9~15 는 1~7 과 같은 색 + 흰 띠.
const BALL_COLORS := {
	1: Color(1.0, 0.85, 0.1), 2: Color(0.1, 0.3, 0.85), 3: Color(0.9, 0.1, 0.1),
	4: Color(0.5, 0.15, 0.7), 5: Color(1.0, 0.5, 0.05), 6: Color(0.05, 0.6, 0.25),
	7: Color(0.5, 0.15, 0.1), 8: Color(0.04, 0.04, 0.04)}
const FELT_COLOR := Color(0.03, 0.27, 0.12)
const LINE_COLOR := Color.WHITE
const CIRCLE_POINTS := 40

var table := PoolTable.new()
## 지금 당구대 위 공들 (번호 -> mm 자리)
var balls: Dictionary = {}
## 마지막으로 멈춘 자리 (mm). 다음 공까지 흰 점으로 남겨요.
var last_stop := Vector2.INF


func title() -> String:
	return "포켓볼 퍼팅"


func reset() -> void:
	last_stop = Vector2.INF
	_new_rack()
	queue_redraw()


func relayout() -> void:
	_new_rack()
	queue_redraw()


func _new_rack() -> void:
	var mat := mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	table = PoolTable.new(mat, table.ball_radius)
	balls = table.rack_positions()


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


func ball_stopped(_point: Vector2, mm: Vector2) -> Dictionary:
	if balls.is_empty():
		_new_rack()
	last_stop = mm
	queue_redraw()
	var n := table.hit_test(mm, balls)
	if n == -1:
		return {"text": "당구대 밖 (파울)", "hit": false}
	if n == 0:
		return {"text": "미스 (아무 공도 안 맞음)", "hit": false}
	return {"text": ball_text(n), "hit": true}


func ball_lost() -> Dictionary:
	return {"text": "당구대 밖", "hit": false}


# ---------- 그리기 ----------

func _draw() -> void:
	if mapping == null:
		return
	if balls.is_empty():
		_new_rack()
	_draw_table()
	for n in balls:
		_draw_ball(n, balls[n])
	if last_stop != Vector2.INF:
		_draw_polygon_mm(_circle_mm(last_stop, 16.0), Color.WHITE)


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


func _draw_ball(n: int, center: Vector2) -> void:
	var r := table.ball_radius
	var base: Color = BALL_COLORS[n if n <= 8 else n - 8]
	# 흰 테두리 (8번은 두껍게), 그 안에 공 색
	var rim := r * (0.16 if n == 8 else 0.08)
	_draw_polygon_mm(_circle_mm(center, r), LINE_COLOR)
	_draw_polygon_mm(_circle_mm(center, r - rim), base)
	if n > 8:
		_draw_stripe(center, r - rim)
		_draw_polygon_mm(_circle_mm(center, r * 0.5), base)
	# 가운데 큰 흰 숫자
	var size := mapping.mm_size_to_pixel(center, Vector2(r, r))
	var font := ThemeDB.fallback_font
	var font_size := int(maxf(12.0, size.y * 0.9))
	var text := str(n)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := _px(center) + Vector2(-text_size.x / 2.0, font.get_ascent(font_size) - text_size.y / 2.0)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LINE_COLOR)


## 줄무늬 공의 가운데 흰 띠
func _draw_stripe(center: Vector2, r: float) -> void:
	var alpha := asin(0.5)
	var band := PackedVector2Array()
	for i in range(0, 11):
		var a := -alpha + 2.0 * alpha * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	for i in range(0, 11):
		var a := PI - alpha + 2.0 * alpha * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	_draw_polygon_mm(band, LINE_COLOR)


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
