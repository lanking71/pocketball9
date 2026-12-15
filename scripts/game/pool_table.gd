class_name PoolTable
extends RefCounted
## 당구대 계산 담당 (그림 없이 계산만 해요). 매트 mm 로 계산해요.
## 그리는 곳(PocketballGame)과 판정하는 곳이 같은 이 클래스를 써요.

## 골프공 반지름 (mm)
const GOLF_BALL_RADIUS := 21.0
## 난이도별 당구공 그림 반지름 (mm): 아마추어, 프로, 투어프로
const RADIUS_AMATEUR := 180.0  # 지름 360mm (예전보다 1.5배)
const RADIUS_PRO := 127.5     # 지름 255mm
const RADIUS_TOUR := 90.0     # 지름 180mm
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

## 포켓이 매트 끝에서 떨어질 여백 = 포켓 반지름 + 이만큼 (mm)
const EDGE_MARGIN_EXTRA := 20.0
## 출발 원과 왼쪽 포켓 사이에 남길 틈 (mm)
const START_GAP := 20.0

## 매트 크기 (mm)
var mat_mm := REF_MAT
## 난이도가 원하는 공 반지름 (mm)
var wanted_radius := RADIUS_AMATEUR
## 실제로 쓰는 공 반지름 (mm): 작은 매트에서는 세모 랙이 당구대 안에 들어가게 자동으로 줄어요
var ball_radius := RADIUS_AMATEUR
## 출발 원 (x, y, 반지름). 반지름이 0 이면 없는 걸로 봐요. 왼쪽 포켓과 안 겹치게 당구대를 오른쪽으로 밀어요.
var start_circle := Vector3.ZERO


func _init(mat: Vector2 = REF_MAT, radius: float = RADIUS_AMATEUR, start := Vector3.ZERO) -> void:
	mat_mm = mat
	wanted_radius = radius
	start_circle = start
	ball_radius = fit_radius()


## 바깥 여백: 포켓 원이 매트 안에 다 들어오게 (포켓 반지름 + 20mm)
static func edge_margin() -> float:
	return POCKET_DIAMETER / 2.0 + EDGE_MARGIN_EXTRA


## 당구대 사각형 (mm). 위·아래·오른쪽은 매트 끝에서 edge_margin 만큼 안쪽이에요.
## 왼쪽은 기준 매트 비율 자리이고, 출발 원이 왼쪽 포켓과 겹치면 오른쪽으로 밀어요.
## 기준 매트(4420x1920)에서는 기준 자리(900,100 ~ 4320,1820)와 똑같아요.
func table_rect() -> Rect2:
	var margin := edge_margin()
	var left := REF_TABLE.position.x * mat_mm.x / REF_MAT.x
	var top := margin
	var bottom := mat_mm.y - margin
	var right := mat_mm.x - margin
	if start_circle.z > 0.0:
		var need := POCKET_DIAMETER / 2.0 + start_circle.z + START_GAP
		for _i in 400:
			var hit := false
			for y in [top, bottom]:
				if Vector2(left, y).distance_to(Vector2(start_circle.x, start_circle.y)) < need:
					hit = true
			if not hit or left > right - 600.0:
				break
			left += 10.0
	return Rect2(left, top, right - left, bottom - top)


## 당구대 세로(포켓 줄 사이, mm)에 세모 랙 5줄(공 10개 높이)이 들어가는 공 반지름 한계.
## 5% 정도는 가장자리에 살짝 걸쳐도 봐줘요 (그래서 4420x1920 매트에서 지름 360mm 가 딱 들어가요).
## 그 크기에서도 랙 맨 뒷줄 모서리 공이 포켓과 안 겹치는지 확인하고, 겹치면 조금 더 줄여요.
const RACK_OVERHANG := 1.05

func max_fit_radius() -> float:
	var inner := mat_mm.y - 2.0 * edge_margin()
	var r := inner * RACK_OVERHANG / 10.0
	while r > 20.0 and not _rack_clear_of_pockets(r, inner):
		r -= 2.0
	return r


## 랙 맨 뒷줄 모서리 공이 오른쪽 포켓과 안 겹치는지 (공 가장자리 ~ 포켓 가장자리 5mm 이상)
func _rack_clear_of_pockets(r: float, inner: float) -> bool:
	var dx := RACK_BACK_GAP + r
	var dy := inner / 2.0 - 4.0 * r
	return Vector2(dx, dy).length() >= r + POCKET_DIAMETER / 2.0 + 5.0


## 난이도 크기를 줄여야 하면 세 난이도를 같은 비율로 줄여요 (난이도 차이는 남겨요). 기준 매트에서는 그대로예요.
func fit_radius() -> float:
	var factor := minf(1.0, max_fit_radius() / RADIUS_AMATEUR)
	return wanted_radius * factor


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
	var start_edge := minf(SCATTER_START_EDGE_DISTANCE, t.size.x * 0.15)
	var area := Rect2(t.position.x + start_edge, t.position.y + edge,
		t.size.x - start_edge - edge, t.size.y - 2.0 * edge)
	var full_gap := hit_distance() * 2.0 + SCATTER_EXTRA_GAP
	var pocket_list := pockets()
	var result := {}
	for n in numbers:
		var placed := false
		# 자리가 모자라면 간격을 조금씩 줄여요 (100% → 85% → 70% → 공이 안 겹칠 만큼까지)
		for shrink in [1.0, 0.85, 0.7, 0.55]:
			var gap: float = maxf(full_gap * shrink, ball_radius * 2.0 + 4.0)
			var pocket_gap: float = maxf(SCATTER_POCKET_DISTANCE, ball_radius + POCKET_DIAMETER / 2.0 + 60.0) * shrink
			for _try in 1500:
				var p := Vector2(rng.randf_range(area.position.x, area.end.x),
					rng.randf_range(area.position.y, area.end.y))
				if _scatter_ok(p, result, gap, pocket_list, pocket_gap):
					result[n] = p
					placed = true
					break
			if placed:
				break
		if not placed:
			result[n] = _grid_spot(area, result)  # 마지막 수단: 빈 칸을 하나씩 훑어요 (절대 실패하지 않게)
	return result


## 그물눈으로 가장 먼저 비는 자리 (다른 공과 안 겹치는 곳)
func _grid_spot(area: Rect2, placed: Dictionary) -> Vector2:
	var step := ball_radius * 2.0 + 4.0
	var best := area.get_center()
	var best_clear := -1.0
	var y := area.position.y
	while y <= area.end.y:
		var x := area.position.x
		while x <= area.end.x:
			var clear := INF
			for other in placed.values():
				clear = minf(clear, Vector2(x, y).distance_to(other))
			if clear >= step:
				return Vector2(x, y)
			if clear > best_clear:
				best_clear = clear
				best = Vector2(x, y)
			x += step / 2.0
		y += step / 2.0
	return best


func _scatter_ok(p: Vector2, placed: Dictionary, min_gap: float, pocket_list: Array[Vector2], pocket_gap := SCATTER_POCKET_DISTANCE) -> bool:
	for pocket in pocket_list:
		if p.distance_to(pocket) < pocket_gap:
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
