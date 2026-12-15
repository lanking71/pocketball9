class_name PoolEffects
extends ShowEffects
## 포켓볼용 모니터 연출 묶음 (하네스 ShowEffects 그대로 + 소리만 정리).
## 포켓볼의 사건 소리(break, pocket, foul, miss, group, win, runout, champion)는 PocketAudio 가 이미 내요.
## 그래서 하네스 등급이 같은 때에 또 내는 소리(miss, hit_*, legend, hole_win, champion)는 건너뛰고
## 환호(cheer)와 점수 세기(count)만 하네스 소리판으로 내요. (소리 기록 파일 sound_날짜.txt 에 남아요)

const ALREADY_PLAYED := ["miss", "hit_small", "hit_good", "hit_great", "legend", "hole_win", "champion"]


func _play(sound_name: String, pitch := 1.0) -> void:
	if sound_name in ALREADY_PLAYED:
		return
	super(sound_name, pitch)
