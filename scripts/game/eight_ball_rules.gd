class_name EightBallRules
extends RefCounted
## 8볼 규칙 계산 (그림 없이 계산만 해요). 한 홀(랙) 안에서 누가 무엇을 넣었는지, 다음 차례가 누군지, 누가 이겼는지를 알아내요.
##
## 사용자 규칙: ① 1~7 색깔공 / 8 까만 공 / 9~15 띠공 ② 1~4명 각자 ③ 처음 넣은 공 종류가 내 종류
## ④ 같은 종류 여럿이면 7개를 나눠 넣음 ⑤ 8번을 넣는 사람이 홀 승자 (내 종류 7개가 누가 넣었든 다 들어간 뒤에만)
##
## 사람 번호는 0부터 (0 = P1). 결과는 이벤트 목록으로 돌려줘요. 이벤트는 {"type": ..., "player": ...} 모양:
##   POCKET(ball, player)  GROUP_SET(player, group_set)  FOUL(player, kind)  MISS(player)
##   FREE_BALL(player = 프리볼 받는 사람)  FREE_RETRY(player = 한 번 더 치는 사람)
##   ELIMINATED(player, reason)  HOLE_WIN(player)  HOLE_FAIL(player, 혼자 칠 때 8번 일찍)
##   RUN_OUT(player = 한 차례에 내 종류 남은 공과 8번을 모두 넣고 이김)  BREAK_AND_RUN(player = 브레이크부터 8번까지 한 차례에 끝냄)
##   STREAK_LIMIT(player, count = 연속 제한에 걸려 차례 넘김)  TURN(player = 다음 차례)  RESPOT_EIGHT(브레이크에 들어간 8번을 다시 놓아야 해요)

const NONE := "NONE"
const SOLID := "SOLID"
const STRIPE := "STRIPE"
const EIGHT_CHANCE_DEFAULT := 0.02
const BREAK_MAX_POCKETED := 3

## 사람 수 (1~4)
var player_count := 2
## 사람마다 종류 ("NONE" / "SOLID" / "STRIPE")
var groups: Array[String] = []
## 이번 홀에서 탈락한 사람
var eliminated: Array[bool] = []
## 당구대에 남은 공 번호들
var on_table: Array[int] = []
## 지금 차례 (0부터)
var current := 0
## 지금 차례 사람이 프리볼을 받았는지 (첫 실수는 한 번 봐줘요)
var free_ball := false
## 홀 승자 (-1 = 아직)
var winner := -1
## 혼자 칠 때 8번 일찍 → 이 홀 실패
var failed := false
## 사람마다 이번 홀에서 친 횟수 (혼자일 때 타수)
var shots: Array[int] = []
## 브레이크가 끝났는지
var broken := false
## 초보 모드: 8번 일찍이어도 탈락 대신 파울만
var beginner_mode := false
## 브레이크에 8번이 들어갈 확률
var eight_chance := EIGHT_CHANCE_DEFAULT
## 한 차례 최대 연속 (0 = 제한 없음). 이만큼 연속으로 넣으면 공을 넣어도 차례가 넘어가요.
var max_streak := 0
## 프리볼 방식: false = 첫 실수 봐주기, true = 공 아무 데나 놓기 (이때는 "한 번 더" 없음)
var free_anywhere := false
## 이번 차례에 연속으로 넣은 공 수 (브레이크는 안 세요)
var streak := 0
## 이번 차례에 넣은 공 수 (브레이크로 들어간 공도 세요). 차례가 끝나거나 실수하면 0
var turn_pockets := 0
## 이번 차례가 브레이크에서 이어진 차례인지 (BREAK_AND_RUN 판정용)
var turn_is_break := false


func _init(count: int = 2) -> void:
	start_hole(0, count)


## 새 홀(랙) 시작. breaker = 브레이크할 사람. count > 0 이면 사람 수도 바꿔요. keep_shots = 같은 홀 다시 하기 (타수 이어서)
func start_hole(breaker: int, count: int = 0, keep_shots := false) -> void:
	if count > 0:
		player_count = clampi(count, 1, 4)
	var old_shots := shots.duplicate()
	groups.clear()
	eliminated.clear()
	shots.clear()
	for i in player_count:
		groups.append(NONE)
		eliminated.append(false)
		shots.append(old_shots[i] if keep_shots and i < old_shots.size() else 0)
	on_table.clear()
	for n in range(1, 16):
		on_table.append(n)
	current = clampi(breaker, 0, player_count - 1)
	free_ball = false
	winner = -1
	failed = false
	broken = false
	streak = 0
	turn_pockets = 0
	turn_is_break = false


static func group_of(n: int) -> String:
	match PoolTable.group_of(n):
		"SOLID":
			return SOLID
		"STRIPE":
			return STRIPE
	return NONE


func is_over() -> bool:
	return winner >= 0 or failed


## 그 종류 공이 당구대에 몇 개 남았나
func remaining(group: String) -> int:
	var count := 0
	for n in on_table:
		if group_of(n) == group:
			count += 1
	return count


## 지금 사람이 8번을 칠 자격이 있나: 내 종류 7개가 다 들어갔을 때.
## 종류가 없는 사람은 8번 말고 다른 공이 하나도 없을 때만.
func can_hit_eight(player: int) -> bool:
	if not on_table.has(8):
		return false
	if groups[player] == NONE:
		return on_table.size() == 1
	return remaining(groups[player]) == 0


## 지금 차례 사람이 노릴 수 있는 공 번호들 (매트에 흰 고리를 그려 줘요)
func playable_balls(player: int = -1) -> Array[int]:
	var p := current if player < 0 else player
	var result: Array[int] = []
	if not broken:
		return result
	if can_hit_eight(p):
		result.append(8)
		return result
	for n in on_table:
		if n == 8:
			continue
		if groups[p] == NONE or group_of(n) == groups[p]:
			result.append(n)
	return result


## 브레이크로 들어갈 공을 무작위로 정해요 (들어간 순서대로). 일리걸이면 아무것도 안 들어가요.
## 테스트에서는 eight_chance 를 0 이나 1 로 고정해요.
func roll_break(rng: RandomNumberGenerator, numbers: Array, legal := true) -> Array:
	var result: Array = []
	if not legal:
		return result
	var candidates: Array = numbers.filter(func(n): return n != 8)
	var count := rng.randi_range(0, BREAK_MAX_POCKETED)
	for i in mini(count, candidates.size()):
		result.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
	if numbers.has(8) and rng.randf() < eight_chance:
		result.insert(rng.randi_range(0, result.size()), 8)
	return result


## 브레이크 한 번. legal = 랙 영역에 닿았나, pocketed = 들어간 공 (들어간 순서).
func break_shot(legal: bool, pocketed: Array) -> Array:
	var events: Array = []
	var p := current
	shots[p] += 1
	broken = true
	var list: Array = pocketed if legal else []
	var any_in := false
	var first_group := NONE
	var eight_in := false
	for n in list:
		if n == 8:
			eight_in = true
			continue
		if not on_table.has(n):
			continue
		on_table.erase(n)
		any_in = true
		turn_pockets += 1
		events.append({"type": "POCKET", "ball": n, "player": p, "streak": 0})
		if first_group == NONE:
			first_group = group_of(n)
	if first_group != NONE and groups[p] == NONE:
		groups[p] = first_group
		events.append({"type": "GROUP_SET", "player": p, "group_set": first_group})
	if eight_in:
		events.append({"type": "RESPOT_EIGHT", "player": p})
		if player_count == 1:
			failed = true
			events.append({"type": "HOLE_FAIL", "player": p})
			return events
		_eliminate(p, "BREAK_EIGHT", events)
		return events
	free_ball = false
	if not any_in:
		_pass_turn(false, events)
	else:
		turn_is_break = true  # 브레이크에서 이어진 차례
	return events


## 브레이크 뒤 한 번 쳤어요. hit = 맞힌 공 번호, 0 = 빈 곳, -1 = 당구대 밖.
## foul_kind = "" / "OUT" / "LOST" / "HOLE".
func shot(hit: int, foul_kind := "") -> Array:
	var events: Array = []
	var p := current
	shots[p] += 1
	var kind := foul_kind
	if kind == "" and hit == -1:
		kind = "OUT"
	if kind != "":
		_foul(kind, events)
		return events
	if hit == 0:
		_turn_failed()
		events.append({"type": "MISS", "player": p})
		if free_ball and not free_anywhere:
			free_ball = false
			events.append({"type": "FREE_RETRY", "player": p})
		else:
			_pass_turn(false, events)
		return events
	if not on_table.has(hit):
		# 이미 들어간 공 자리 = 빈 곳과 같아요
		return _redo_as_miss(events, p)
	if hit == 8:
		_hit_eight(p, events)
		return events
	var group := group_of(hit)
	if groups[p] != NONE and groups[p] != group:
		_foul("WRONG_GROUP", events)
		return events
	on_table.erase(hit)
	free_ball = false
	streak += 1
	turn_pockets += 1
	events.append({"type": "POCKET", "ball": hit, "player": p, "streak": streak})
	if groups[p] == NONE:
		groups[p] = group
		events.append({"type": "GROUP_SET", "player": p, "group_set": group})
	if max_streak > 0 and player_count > 1 and streak >= max_streak:
		events.append({"type": "STREAK_LIMIT", "player": p, "count": streak})
		_pass_turn(false, events)
	return events


func _redo_as_miss(events: Array, p: int) -> Array:
	_turn_failed()
	events.append({"type": "MISS", "player": p})
	if free_ball and not free_anywhere:
		free_ball = false
		events.append({"type": "FREE_RETRY", "player": p})
	else:
		_pass_turn(false, events)
	return events


## 실수(미스·파울)를 하면 "한 차례" 기록이 끊겨요
func _turn_failed() -> void:
	streak = 0
	turn_pockets = 0
	turn_is_break = false


func _hit_eight(p: int, events: Array) -> void:
	if can_hit_eight(p):
		on_table.erase(8)
		winner = p
		events.append({"type": "POCKET", "ball": 8, "player": p, "streak": 0})
		if turn_is_break:
			events.append({"type": "BREAK_AND_RUN", "player": p})
		elif turn_pockets >= 1:
			events.append({"type": "RUN_OUT", "player": p})
		events.append({"type": "HOLE_WIN", "player": p})
		return
	# 8번 일찍
	if player_count == 1:
		failed = true
		events.append({"type": "HOLE_FAIL", "player": p})
	elif beginner_mode:
		_foul("EARLY_EIGHT", events, true)
	else:
		_eliminate(p, "EARLY_EIGHT", events)


## 파울: 한 번 더 기회(프리볼 받은 사람)가 있으면 그것만 쓰고, 아니면 다음 사람이 프리볼.
## force_pass = true 면 프리볼 기회로도 못 막아요 (초보 모드의 8번 일찍).
func _foul(kind: String, events: Array, force_pass := false) -> void:
	var p := current
	_turn_failed()
	events.append({"type": "FOUL", "player": p, "kind": kind})
	if player_count == 1:
		return
	if free_ball and not force_pass and not free_anywhere:
		free_ball = false
		events.append({"type": "FREE_RETRY", "player": p})
		return
	_pass_turn(true, events)


func _eliminate(p: int, reason: String, events: Array) -> void:
	eliminated[p] = true
	events.append({"type": "ELIMINATED", "player": p, "reason": reason})
	var alive: Array[int] = []
	for i in player_count:
		if not eliminated[i]:
			alive.append(i)
	if alive.size() == 1:
		winner = alive[0]
		events.append({"type": "HOLE_WIN", "player": winner})
		return
	_pass_turn(false, events)


## 차례를 다음 사람(탈락한 사람은 건너뜀)에게. 혼자면 그대로예요.
func _pass_turn(give_free_ball: bool, events: Array) -> void:
	if player_count == 1:
		return
	var next := current
	for _i in player_count:
		next = (next + 1) % player_count
		if not eliminated[next]:
			break
	current = next
	streak = 0
	turn_pockets = 0
	turn_is_break = false
	free_ball = give_free_ball
	if give_free_ball:
		events.append({"type": "FREE_BALL", "player": next})
	events.append({"type": "TURN", "player": next})
