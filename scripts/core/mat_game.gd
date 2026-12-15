class_name MatGame
extends Node2D
## 게임 규칙의 "약속(틀)" 이에요. 새 게임은 이 파일을 고치지 말고,
## scripts/game/ 에 `extends MatGame` 파일을 만들어 아래 함수들을 채워요.
##
## 이 노드는 매트 창(프로젝터) 안에 들어가요. 여기서 그린 것은 매트 바닥에 비쳐요.
## 위치는 매트 mm 로 계산하고, 화면 픽셀로는 mapping 이 바꿔 줘요.
## 매트에는 글자를 쓰지 않아요. 글자는 돌려주는 값으로 2번 모니터에 보여 줘요.

## 매트 mm ↔ 화면 픽셀 번역기 (main 이 넣어 줘요)
var mapping: MatMapping


## 게임 이름 (모니터 위쪽 큰 글씨)
func title() -> String:
	return "새 게임"


## 처음부터 다시 (R 키, "다시 하기" 버튼)
func reset() -> void:
	queue_redraw()


## 매트 맞추기나 매트 크기가 바뀌어서 다시 그려야 할 때
func relayout() -> void:
	queue_redraw()


## 공이 멈췄어요. point = 매트 화면 픽셀, mm = 매트 위 실제 자리.
## 돌려주는 값: {"text": 모니터에 보여 줄 글, "hit": 맞혔는지, "nearest": 빗나갔을 때 확인용 글(선택)}
func ball_stopped(_point: Vector2, _mm: Vector2) -> Dictionary:
	return {"text": "", "hit": false}


## 공이 매트 밖으로 나갔어요.
func ball_lost() -> Dictionary:
	return {"text": "공이 매트 밖으로 나갔어요", "hit": false}


## 모니터 "차례 카드" 에 보여 줄 값 (비워 두면 기본 "연습" 카드). 쓸 수 있는 칸은 TurnHeader 설명을 봐요.
##   {"name": "토끼", "face": "캐릭터 이름표", "color": 선수색, "sub": "3번 홀 / 9홀", "hint": "남은 기회 2번",
##    "cell_count": 3, "cells": ["3", "5"], "sum": "합 8", "rows": [{"name", "color", "text", "chips"}], "active": 0}
func show_turn() -> Dictionary:
	return {}
