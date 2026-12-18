class_name LiveTable
extends LiveViewBase
## 모니터의 작은 당구대 (다트 live_view 처럼). 매트와 같은 mm 자리로 남은 공을 그려요.
## 나무 테두리 + 초록 천 + 포켓 6개. 공이 굴러가는 동안 흰 골프공과 꼬리(궤적)를 따라 그리고,
## 공을 넣으면 그 공이 포켓으로 굴러 들어가요. 그림 계산은 하네스 부품(LiveViewBase)의 자리·크기를 써요.

const WOOD := Color(0.36, 0.18, 0.07)
const WOOD_LIGHT := Color(0.55, 0.3, 0.12)
const FELT := Color(0.05, 0.36, 0.18)
const SINK_SECONDS := 0.55
const FRAME_MM := 100.0  ## 포켓 바깥 나무 테두리 두께 (mm, 포켓 반지름 + 여유)

var game: PocketballGame
## 굴러가는 골프공 꼬리 (mm)
var trail: PackedVector2Array = PackedVector2Array()
var rolling := false
## 항상 보여요 (시안처럼). false 로 하면 LiveViewBase 처럼 굴러가는 동안만 떠요.
var always_on := true
## 매트를 180도 돌려 놓았으면 작은 당구대도 같이 돌려요 (F2 "매트 180도 돌리기")
var rotated := false:
	set(value):
		rotated = value
		queue_redraw()

var _sinking: Array[Dictionary] = []
var _snapshot: Dictionary = {}
var _time := 0.0


func _init() -> void:
	super()
	visible = true


func attach(new_game: PocketballGame) -> void:
	game = new_game
	game.effect.connect(_on_effect)


## 볼트래커가 공을 굴리기 시작했어요
func start_track() -> void:
	trail = PackedVector2Array()
	rolling = true
	if not always_on:
		start()
	queue_redraw()


func add_point_mm(mm: Vector2) -> void:
	trail.append(mm)
	if trail.size() > 400:
		trail = trail.slice(trail.size() - 400)


func finish_track() -> void:
	rolling = false
	if not always_on:
		finish()


func clear_track() -> void:
	trail = PackedVector2Array()
	rolling = false
	_sinking.clear()


func finish() -> void:
	if always_on:
		return
	super()


func cancel() -> void:
	if always_on:
		clear_track()
		return
	super()


func _on_effect(kind: String, data: Dictionary) -> void:
	match kind:
		"CLEAR":
			clear_track()
		"POCKET":
			var n: int = int(data.get("ball", 0))
			if _snapshot.has(n):
				var from: Vector2 = _snapshot[n]
				_sinking.append({"n": n, "from": from, "to": game.table.nearest_pocket(from), "t": 0.0})


func _process(delta: float) -> void:
	if not visible or game == null:
		return
	_time += delta
	for s in _sinking:
		s["t"] += delta
	_sinking = _sinking.filter(func(s): return s["t"] < SINK_SECONDS)
	_snapshot = game.balls.duplicate()
	queue_redraw()


## 당구대 그림 범위 (mm): 포켓 바깥 나무 테두리까지
func _mm_rect() -> Rect2:
	return game.table.table_rect().grow(FRAME_MM)


func _scale_and_origin() -> Array:
	var area := _mm_rect()
	var s := minf(size.x / area.size.x, size.y / area.size.y)
	var origin := (size - area.size * s) / 2.0 - area.position * s
	return [s, origin]


func _draw() -> void:
	if game == null:
		return
	if rotated:
		draw_set_transform(size, PI, Vector2.ONE)
	var so := _scale_and_origin()
	var s: float = so[0]
	var origin: Vector2 = so[1]
	var table_mm := game.table.table_rect()
	var wood_rect := Rect2(origin + _mm_rect().position * s, _mm_rect().size * s)
	var felt_rect := Rect2(origin + table_mm.position * s, table_mm.size * s)
	# 나무 테두리 + 안쪽 밝은 선 + 초록 천
	var wood := StyleBoxFlat.new()
	wood.bg_color = WOOD
	wood.border_color = WOOD_LIGHT
	wood.set_border_width_all(4)
	wood.set_corner_radius_all(int(FRAME_MM * s * 0.55))
	wood.shadow_color = Color(0, 0, 0, 0.5)
	wood.shadow_size = 12
	draw_style_box(wood, wood_rect)
	draw_rect(felt_rect.grow(FRAME_MM * s * 0.18), Color(0.02, 0.17, 0.09))
	draw_rect(felt_rect.grow(FRAME_MM * s * 0.15), FELT)
	draw_rect(felt_rect.grow(FRAME_MM * s * 0.15), Color(1, 1, 1, 0.05), false, 2.0)
	for pocket in game.table.pockets():
		var c := origin + pocket * s
		draw_circle(c, PoolTable.POCKET_DIAMETER / 2.0 * s, Color.BLACK)
		draw_arc(c, PoolTable.POCKET_DIAMETER / 2.0 * s, 0.0, TAU, 24, Color(0.1, 0.05, 0.02), 2.0)
	var r_px := game.table.ball_radius * s
	# 공 (매트와 같은 공 그림). 랙 연출 중에는 아직 안 나온 공은 숨겨요.
	for n in game.balls.keys():
		var look: Dictionary = game._intro_look(n)
		if not look["show"]:
			continue
		var ball_mm: Vector2 = game.balls[n]
		var c: Vector2 = origin + ball_mm * s + Vector2(0, -float(look.get("drop", 0.0)) * s)
		draw_circle(c + Vector2(r_px * 0.15, r_px * 0.2), r_px * 1.02, Color(0, 0, 0, 0.3))
		BallArt.draw(self, n, c, r_px * float(look.get("grow", 1.0)), float(look.get("alpha", 1.0)), Callable(), 1.0, _number_fix(), _base())
	# 넣은 공이 포켓으로 굴러 들어가요
	for sink in _sinking:
		var k: float = clampf(sink["t"] / SINK_SECONDS, 0.0, 1.0)
		var at: Vector2 = origin + (sink["from"] as Vector2).lerp(sink["to"], k * k) * s
		BallArt.draw(self, sink["n"], at, r_px * (1.0 - 0.45 * k), 1.0 - 0.5 * k * k, Callable(), 1.0, _number_fix(), _base())
	_draw_golf_ball(origin, s)


## 당구대를 180도 돌려 그릴 때의 판 변환 (draw_set_transform(size, PI) 과 같아요)
func _base() -> Transform2D:
	return Transform2D(PI, size) if rotated else Transform2D.IDENTITY


## 숫자 글자만 거꾸로 안 되게: 판이 180도 돌면 숫자를 180도 더 돌려 화면에서 바로 세워요
func _number_fix() -> float:
	return PI if rotated else 0.0


## 골프공의 꼬리와 흰 공
func _draw_golf_ball(origin: Vector2, s: float) -> void:
	var points := trail
	if points.is_empty() and game.last_stop != Vector2.INF:
		points = PackedVector2Array([game.last_stop])
	if points.is_empty():
		return
	var r := maxf(5.0, PoolTable.GOLF_BALL_RADIUS * s * 1.6)
	for i in range(1, points.size()):
		var a := float(i) / points.size()
		draw_line(origin + points[i - 1] * s, origin + points[i] * s, Color(1, 1, 1, 0.12 + 0.5 * a), maxf(2.0, r * 0.6 * a), true)
	var tip := origin + points[points.size() - 1] * s
	draw_circle(tip, r + 3.0, Color(1, 1, 1, 0.25))
	draw_circle(tip, r, Color.WHITE)
	draw_circle(tip + Vector2(-r * 0.25, -r * 0.25), r * 0.35, Color(0.85, 0.9, 1.0))
