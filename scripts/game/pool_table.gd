class_name PoolTable
extends RefCounted
## 당구대 계산 담당 (그림 없이 계산만 해요). 매트 mm 로 계산해요.
## 그리는 곳(PocketballGame)과 판정하는 곳이 같은 이 클래스를 써요.

## 골프공 반지름 (mm)
const GOLF_BALL_RADIUS := 21.0
## 난이도별 당구공 그림 반지름 (mm): 아마추어, 프로, 투어프로
const RADIUS_AMATEUR := 120.0
const RADIUS_PRO := 85.0
const RADIUS_TOUR := 60.0
## 포켓 그림 지름 (mm)
const POCKET_DIAMETER := 160.0
## 기준 매트 (4420 x 1920) 에서 당구대 자리. 다른 크기 매트에서는 비례해서 바꿔요.
const REF_MAT := Vector2(4420, 1920)
const REF_TABLE := Rect2(900, 100, 3420, 1720)  # x 900~4320, y 100~1820
## 랙 맨 뒷줄이 당구대 오른쪽 끝에서 이만큼 안쪽 (mm)
const RACK_BACK_GAP := 100.0
## 흩어질 때 지킬 거리들 (mm)
const SCATTER_EXTRA_GAP := 20.0
const SCATTER_POCKET_DISTANCE := 250.0
const SCATTER_START_EDGE_DISTANCE := 400.0

## 매트 크기 (mm)
var mat_mm := REF_MAT
## 지금 난이도의 당구공 그림 반지름 (mm)
var ball_radius := RADIUS_AMATEUR


func _init(mat: Vector2 = REF_MAT, radius: float = RADIUS_AMATEUR) -> void:
	mat_mm = mat
	ball_radius = radius


## 당구대 사각형 (mm): 출발 원 오른쪽 ~ 매트 끝
func table_rect() -> Rect2:
	var scale := mat_mm / REF_MAT
	return Rect2(REF_TABLE.position * scale, REF_TABLE.size * scale)


## 포켓 6개 자리: 네 구석 + 위·아래 긴 쪽 가운데 (왼쪽 위, 위 가운데, 오른쪽 위, 왼쪽 아래, 아래 가운데, 오른쪽 아래)
func pockets() -> Array[Vector2]:
	var t := table_rect()
	var mid_x := t.position.x + t.size.x / 2.0
	return [
		t.position, Vector2(mid_x, t.position.y), Vector2(t.end.x, t.position.y),
		Vector2(t.position.x, t.end.y), Vector2(mid_x, t.end.y), t.end]


## 맞힘 거리: 공 중심 ~ 골프공 중심 (mm)
func hit_distance() -> float:
	return ball_radius + GOLF_BALL_RADIUS


static func group_of(n: int) -> String:
	if n == 8:
		return "EIGHT"
	if n >= 1 and n <= 7:
		return "SOLID"
	if n >= 9 and n <= 15:
		return "STRIPE"
	return ""


## 처음 세모 랙: 번호 -> 공 중심 (mm).
## 5줄(1-2-3-4-5개), 꼭짓점이 출발 쪽(-x), 공끼리 딱 붙게.
## 꼭짓점 = 1번, 셋째 줄 가운데 = 8번, 맨 뒷줄 두 구석 = 단색 하나 + 줄무늬 하나, 나머지는 섞어요.
## seed 가 같으면 언제나 같은 모양이에요.
func rack_positions(seed_value: int = 9) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t := table_rect()
	var row_step := ball_radius * sqrt(3.0)
	var back_x := t.end.x - RACK_BACK_GAP - ball_radius
	var apex_x := back_x - 4.0 * row_step
	var center_y := t.position.y + t.size.y / 2.0

	# 번호 배정: 자리 이름 (줄, 칸)
	var solid_corner := rng.randi_range(2, 7)
	var stripe_corner := rng.randi_range(9, 15)
	var rest: Array = []
	for n in range(2, 16):
		if n != 8 and n != solid_corner and n != stripe_corner:
			rest.append(n)
	_shuffle(rest, rng)
	var corners_swap := rng.randi() % 2 == 0
	var assign := {Vector2i(0, 0): 1, Vector2i(2, 1): 8,
		Vector2i(4, 0): solid_corner if corners_swap else stripe_corner,
		Vector2i(4, 4): stripe_corner if corners_swap else solid_corner}
	var result := {}
	for row in 5:
		for col in row + 1:
			var slot := Vector2i(row, col)
			var n: int = assign[slot] if assign.has(slot) else rest.pop_back()
			result[n] = Vector2(apex_x + row * row_step,
				center_y + (col - row / 2.0) * 2.0 * ball_radius)
	return result


## 랙을 둘러싼 원 (중심, 반지름) mm. 브레이크가 여기 닿으면 랙을 맞힌 걸로 쳐요 (단계 2 이후).
func rack_area() -> Dictionary:
	var positions := rack_positions()
	var sum := Vector2.ZERO
	for p in positions.values():
		sum += p
	var center: Vector2 = sum / positions.size()
	var far := 0.0
	for p in positions.values():
		far = maxf(far, center.distance_to(p))
	return {"center": center, "radius": far + ball_radius}


## 브레이크 뒤 흩어진 자리: numbers 의 공마다 당구대 안 무작위 자리. 같은 seed 면 언제나 같아요.
## 공끼리 (맞힘 거리 x 2 + 20) 이상, 포켓에서 250 이상, 출발 쪽 가장자리에서 400 이상 떨어져요.
func scatter_positions(seed_value: int, numbers: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t := table_rect()
	var edge := ball_radius + 10.0
	var area := Rect2(t.position.x + SCATTER_START_EDGE_DISTANCE, t.position.y + edge,
		t.size.x - SCATTER_START_EDGE_DISTANCE - edge, t.size.y - 2.0 * edge)
	var min_gap := hit_distance() * 2.0 + SCATTER_EXTRA_GAP
	var pocket_list := pockets()
	var result := {}
	for n in numbers:
		var placed := false
		for _try in 5000:
			var p := Vector2(rng.randf_range(area.position.x, area.end.x),
				rng.randf_range(area.position.y, area.end.y))
			if _scatter_ok(p, result, min_gap, pocket_list):
				result[n] = p
				placed = true
				break
		if not placed:
			push_error("PoolTable: 공 %s 번을 놓을 자리가 없어요" % str(n))
	return result


func _scatter_ok(p: Vector2, placed: Dictionary, min_gap: float, pocket_list: Array[Vector2]) -> bool:
	for pocket in pocket_list:
		if p.distance_to(pocket) < SCATTER_POCKET_DISTANCE:
			return false
	for other in placed.values():
		if p.distance_to(other) < min_gap:
			return false
	return true


## 멈춘 자리 -> 맞힌 공 번호. 아무것도 없으면 0, 당구대 밖이면 -1.
## 맞힘 = 거리 <= 공 반지름 + 21. 두 개면 중심이 더 가까운 공.
func hit_test(stop_mm: Vector2, balls: Dictionary) -> int:
	if not table_rect().has_point(stop_mm):
		return -1
	var best := 0
	var best_distance := INF
	for n in balls:
		var d := stop_mm.distance_to(balls[n])
		if d <= hit_distance() and d < best_distance:
			best = n
			best_distance = d
	return best


## center 에서 가장 가까운 "다른 공과 안 겹치는" 빈 자리 (8번을 다시 놓을 때 써요)
func free_spot(center: Vector2, balls: Dictionary) -> Vector2:
	var gap := hit_distance() * 2.0 + SCATTER_EXTRA_GAP
	var rect := table_rect()
	var best := center
	var best_distance := INF
	var step := ball_radius
	for ix in range(-30, 31):
		for iy in range(-12, 13):
			var p := center + Vector2(ix, iy) * step
			if not rect.grow(-ball_radius - 10.0).has_point(p):
				continue
			var ok := true
			for other in balls.values():
				if p.distance_to(other) < gap:
					ok = false
					break
			if ok and center.distance_to(p) < best_distance:
				best = p
				best_distance = center.distance_to(p)
	return best


## 이 자리에서 가장 가까운 포켓 자리 (mm)
func nearest_pocket(mm: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_distance := INF
	for pocket in pockets():
		var d := mm.distance_to(pocket)
		if d < best_distance:
			best = pocket
			best_distance = d
	return best


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = list[i]
		list[i] = list[j]
		list[j] = tmp
