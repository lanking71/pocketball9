class_name PoolMatch
extends RefCounted
## 한 게임 = 9홀(랙) 고정. 홀 승자 +1점, 다음 홀은 지난 홀 승자가 먼저 쳐요.
## 한 홀 안의 규칙은 rules (EightBallRules) 가 해요.

const HOLES := 9

var rules := EightBallRules.new()
var player_count := 2
## 사람마다 점수
var scores: Array[int] = []
## 지금 몇 번째 홀 (1~9)
var hole := 1
## 홀마다 승자 (-1 = 승자 없음: 혼자 칠 때)
var hole_winners: Array[int] = []
## 혼자 칠 때 지금까지 끝낸 홀들의 타수 합
var solo_total_shots := 0
var finished := false
## 이번 홀 먼저 치는 사람 (첫 홀은 0번, 그다음은 지난 홀 승자)
var starter := 0


func _init(count: int = 2, beginner := false) -> void:
	start(count, beginner)


func start(count: int, beginner := false) -> void:
	player_count = clampi(count, 1, 4)
	scores.clear()
	for i in player_count:
		scores.append(0)
	hole = 1
	hole_winners.clear()
	solo_total_shots = 0
	finished = false
	starter = 0
	rules.beginner_mode = beginner
	rules.start_hole(0, player_count)


## 홀이 끝났어요. winner = 이긴 사람 (혼자면 0). 9홀을 다 했으면 finished.
func finish_hole(winner: int) -> void:
	hole_winners.append(winner)
	if player_count == 1:
		solo_total_shots += rules.shots[0]
	elif winner >= 0:
		scores[winner] += 1
		starter = winner
	if hole >= HOLES:
		finished = true


## 스코어카드 뒤 다음 홀로
func next_hole() -> void:
	if finished:
		return
	hole += 1
	rules.start_hole(starter, player_count)


## 우승한 사람들 (같으면 공동 우승). 혼자 칠 때는 [0].
func winners() -> Array[int]:
	var result: Array[int] = []
	if player_count == 1:
		result.append(0)
		return result
	var best := -1
	for s in scores:
		best = maxi(best, s)
	for i in player_count:
		if scores[i] == best:
			result.append(i)
	return result
