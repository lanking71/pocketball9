class_name PoolBackdrop
extends MonitorBackdrop
## 어두운 당구장 배경: 초록 천, 천천히 흔들리는 조명 빛, 반짝이는 먼지, 금색 테두리.

const LIGHTS := [Color(1.0, 0.92, 0.65), Color(0.7, 1.0, 0.8), Color(1.0, 0.85, 0.5), Color(0.75, 0.9, 1.0)]

var _time := 0.0
## 무대(STAGE) 테두리를 그릴지 (처음 메뉴 배경으로 쓸 때는 끄고 싶을 수 있어요)
var show_stage := true


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	var top := Color(0.045, 0.2, 0.12)
	var bottom := Color(0.012, 0.07, 0.045)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), SCREEN, Vector2(0, h)]),
		PackedColorArray([top, top, bottom, bottom]))
	# 천 무늬: 아주 옅은 사선
	for i in range(-int(h), int(w), 56):
		draw_line(Vector2(i, 0), Vector2(i + h, h), Color(1, 1, 1, 0.012), 2.0)
	# 천장 조명: 좌우로 천천히 흔들리는 빛 기둥
	for i in 4:
		var from := Vector2(w * (0.14 + 0.24 * i), -20)
		var aim := from.x + sin(_time * 0.3 + i * 1.9) * w * 0.14
		var color: Color = LIGHTS[i]
		draw_polygon(PackedVector2Array([from, Vector2(aim - w * 0.15, h * 0.85), Vector2(aim + w * 0.15, h * 0.85)]),
			PackedColorArray([Color(color, 0.14), Color(color, 0.0), Color(color, 0.0)]))
		draw_circle(from + Vector2(0, 30), 15, color)
		draw_circle(from + Vector2(0, 30), 34, Color(color, 0.18))
	# 반짝이는 먼지
	for i in 36:
		var at := Vector2(fposmod(i * 397.3 + _time * (6.0 + i % 4), w), fposmod(i * 211.7 - _time * (4.0 + i % 3), h))
		var bright := 0.5 + 0.5 * sin(_time * (0.7 + (i % 5) * 0.3) + i)
		draw_circle(at, 3.0 + 6.0 * bright, Color(1, 1, 0.85, 0.02 + 0.07 * bright))
	if show_stage:
		var stage := StyleBoxFlat.new()
		stage.bg_color = Color(0, 0, 0, 0.45)
		stage.border_color = Color(GOLD, 0.6)
		stage.set_border_width_all(2)
		stage.set_corner_radius_all(24)
		draw_style_box(stage, STAGE)
	var pulse := 0.8 + 0.2 * sin(_time * 1.6)
	var frame := Rect2(Vector2(14, 14), SCREEN - Vector2(28, 28))
	draw_rect(frame, Color(GOLD, 0.12 * pulse), false, 12.0)
	draw_rect(frame, Color(GOLD, 0.65 * pulse), false, 3.0)
