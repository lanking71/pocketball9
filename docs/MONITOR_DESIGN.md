# 모니터(2번 화면) 디자인 기준

다트·볼링 모니터처럼 **배경에 무늬가 있고, 조명이 움직이고, 캐릭터가 크고, 소리가 나는** 화면이 기준이에요.
**단색 배경 + 글자만 있는 화면은 미완성이에요.** 새 게임은 처음부터 아래 부품을 써요.
게임마다 바꾸는 건 **테마(색·배경 무늬)** 와 **사건 이름** 뿐이에요.

## 부품 (`scripts/core/show/`, 게임 때문에 고치지 않아요)

| 파일 | 하는 일 |
| --- | --- |
| `show_theme.gd` ShowTheme | 색 한 묶음 (`ShowTheme.current`). 기본 = 초록 펠트 |
| `themed_backdrop.gd` ThemedBackdrop | 그라데이션 → 장소 무늬 → 움직이는 조명 4개 → 불빛 방울 → 무대 → 맥박 네온 |
| `turn_header.gd` TurnHeader | 차례 카드 (캐릭터, 이름표, 결과 칸, 합, 모두의 점수 줄) |
| `show_face.gd` ShowFace | 캐릭터 그리기. `ShowFace.drawer` 로 게임 그림을 끼워요 |
| `big_banner.gd` BigBanner | 통! 하고 커지는 큰 글자 |
| `particles.gd` Particles | 폭죽, 꽃가루, 번개, 번쩍, 금빛 폭발 |
| `count_up.gd` CountUp | 점수가 날아와 더해지기 + `count` 소리 |
| `result_cards.gd` ResultCards | 홀 스코어카드 + 우승 화면 (표 데이터로 받아요) |
| `show_effects.gd` ShowEffects | 위를 한 번에 붙이고 **사건 등급 5개** 를 불러 줘요 |
| `live_view_base.gd` LiveViewBase | 공 따라가는 작은 경기장 화면의 뼈대 (그리기는 게임이) |
| `fx.gd` Fx | 연출 세기 보통/화려하게/끄기 (F2, `[show] fx`) |
| `../button_sounds.gd` | 모든 버튼에 누르는 소리 |

## 사건 등급 (게임은 "이 일은 몇 등급" 만 정해요)

| 함수 | 화면 | 소리 | 캐릭터 |
| --- | --- | --- | --- |
| `tier_miss(글, 작은글)` 실패 | "앗!" 배너 (빨강) | miss | 고개 숙임 |
| `tier_small` 보통 | 큰 글자만 | hit_small | - |
| `tier_good` 좋음 | 배너 + 화면 번쩍 | hit_good | 기쁨 |
| `tier_great` 대박 | 배너 + 햇살 + 번개/폭발 + 흔들림 + 폭죽 | hit_great + cheer | 기쁨 |
| `tier_legend` 전설 | 뒤 어둡게 + 햇살 + 폭죽 많이 + 꽃가루 + 번개 + 큰 흔들림 | legend + cheer | 기쁨 3초 |

`hole_win(표)` = hole_win 소리 + 스코어카드, `champion(표)` = champion 소리 + 우승 화면.
숫자(폭죽 개수·흔들림)는 `Fx.amount()` 를 곱해요. 연출 세기가 **끄기여도 소리는 그대로** 나요.

main.gd 는 게임의 `ball_stopped` 가 돌려주는 값에 `"tier"`, `"banner"`, `"sub"` 가 있으면 그 등급으로 연출해요.
차례 카드 내용은 게임의 `show_turn()` 이 돌려줘요. (예: `scripts/game/example_game.gd`)

## 체크리스트 (새 게임이 끝나기 전에 모두 ✅)

- [ ] 배경에 장소 무늬가 있다 (단색 아님)
- [ ] 조명이 천천히 움직인다
- [ ] 캐릭터가 크다 (세로 반지름 95, 이름 60pt)
- [ ] 사건 등급 5개(miss·small·good·great·legend)가 모두 연결됐다
- [ ] 실패도 반응한다 ("앗!" + 고개 숙임 + miss 소리)
- [ ] 합 숫자가 하나씩 날아와 세어진다 (점수가 있는 게임)
- [ ] 홀이 끝나면 스코어카드가 나온다
- [ ] 마지막에 우승 화면이 나온다 (공동 우승도)
- [ ] 세로(1080×1920)·가로(1920×1080) 둘 다 안 겹친다
- [ ] F2 에서 연출 세기(보통/화려하게/끄기)가 바뀐다
- [ ] 모든 사건에 소리가 난다 (소리 기록에 `파일없음` 이 없다)
- [ ] 모든 버튼에 누르는 소리가 난다
- [ ] 소리 기록(`settings/logs/sound_날짜.txt`)이 쌓이고 `ok` 가 찍힌다
- [ ] 글자는 모두 검은 외곽선, **30pt 보다 작은 글자 없음**
- [ ] `/show-check` 를 돌려서 캡처 PNG 를 직접 눈으로 봤다

## 화면 배치 (세로 1080×1920, 기본)

- 위 160: 게임 제목 (+ "3번 홀 / 9홀 · 아마추어", 40pt 이상)
- 그 아래: 차례 카드 (캐릭터 + 이름표)
- 가운데: 이번 차례 결과 칸 (72pt) + 합 (72~92pt)
- 그 아래: 모두의 점수 줄 (40pt, 지금 차례 줄은 선수색)
- 공이 굴러가는 동안: 무대 자리에 작은 경기장 따라가기 화면 (`LiveViewBase`)
- 아래 170: 터치 버튼 자리 비워 두기
- 가로(1920×1080)이면 왼쪽에 카드, **점수 줄은 오른쪽**

## 테마 바꾸는 법 (게임 시작할 때 한 번)

```gdscript
var theme := ShowTheme.new()
theme.top = Color(0.11, 0.04, 0.05)       # 배경 위
theme.bottom = Color(0.035, 0.02, 0.025)  # 배경 아래
theme.pattern = "bricks"                  # felt / bricks / lane / billiard / plain
ShowTheme.current = theme
```

1. **다트 바**: `pattern = "bricks"` (벽돌 + 나무 판자), 어두운 빨강 배경, 조명 주황·빨강·초록·파랑.
2. **볼링장**: `pattern = "lane"` (원근 레인 + 가장자리 네온), 남색 배경, `neon` = 하늘색, 조명 분홍·하늘·노랑·보라.
3. **당구장**: `pattern = "billiard"` (짙은 나무 벽 + 초록 펠트 빛 + 당구대 위 노란 등 3개), `glow` = 초록, 조명 노랑 계열.

새 무늬가 필요하면 `ThemedBackdrop` 을 상속해서 `_draw_pattern()` 을 덮어쓰고, `main.gd` 의 `backdrop` 을 그 클래스로 바꿔요.
캐릭터 그림이 따로 있으면 `ShowFace.drawer = func(canvas, id, center, r, pose, time, base, tint): ...` 로 끼워요.

## 소리

- 공통 소리 이름: `flip turn miss win select cancel start count hit_small hit_good hit_great legend cheer hole_win champion` (설명은 `tools/sfx_list.csv`).
- 게임 전용 소리: `sounds.register(["ball_hit"], {"ball_hit": ["flip", 1.1]})` (파일이 없을 때 대신할 소리).
- 어떤 이름이든 **진짜 파일 → 대신할 소리(STAND_INS) → flip/win** 순서로 찾아서 무음이 없어요.
- 캐릭터가 말하는 동안 효과음이 -6 dB 줄어요. 전체 소리 꼭대기는 -1 dB 리미터.
- 소리 기록 한 줄: `시각  이름 → 실제파일 dB 결과(ok / 대신함 / 파일없음 / 꺼짐)`. 시작할 때는 소리 장치, Master 볼륨/음소거, 빠진 파일도 적혀요.
- 진짜 소리 만들기: `python tools/make_sfx.py` → `--listen 이름` → `--pick 이름 b` → `--balance` (키는 `.env` 의 `ELEVENLABS_API_KEY`).

## 확인 도구

- `godot --path . -- --show-demo` (또는 게임에서 **F9**, F2 의 "연출 보기"): 가짜 선수 4명으로 차례 → 실패 → 보통 → 좋음 → 대박 → 전설 → 스코어카드 → 우승을 2초씩 보여 주고 장면마다 PNG 저장. 세로·가로 한 번씩 하고 `--show-demo` 로 켰으면 저절로 꺼져요.
- `/show-check`: 위를 돌리고 캡처 목록 + 소리 기록 + `대신함/파일없음` 표를 보여 줘요.
