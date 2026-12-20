# CLAUDE.md — 포켓볼 퍼팅 작업 안내

Claude Code 가 이 저장소에서 일할 때 먼저 읽는 파일이에요.

## 1. 가장 중요한 규칙: 설명은 아주 쉽게

- 사용자는 **처음 배우는 초보 프로그래머**예요. 설명은 **한국어로, 초등학생도 알아듣게** 해요.
- 코드를 고친 뒤에는 **무엇을, 왜 고쳤는지, 어떻게 확인하는지** 알려 줘요.
- 코드 주석도 쉬운 한국어로 써요.
- 사용자가 직접 할 일(Godot 버튼, GitHub Desktop)은 **1, 2, 3 순서**로 알려 줘요.

## 2. 이 게임: 포켓볼 퍼팅 (`docs/PLAN.md` 가 기획서예요. 먼저 읽어요)

- 매트에 당구대와 공 15개(그림)를 그리고, 볼트래커의 **멈춘 자리**가 어느 공 위인지로 판정해요. 공이 굴러가는 걸 계산하지 않아요.
- **사용자 규칙** (PLAN 6번 맨 위, 블로그보다 우선): ① 1~7 색깔공 / 8 까만 공 / 9~15 띠공 ② 1~4명 각자 ③ 처음 넣은 공 종류가 내 종류, 이후 내 종류를 넣을 때만 계속 침
  ④ 같은 종류 여럿이면 7개를 나눠 넣음 ⑤ **8번을 넣는 사람이 홀 승자**, 8번은 내 종류 7개가 (누가 넣었든) 다 들어간 사람만 ⑥ 한 게임 9홀 고정.
- **단계 하나씩만** 해요 (PLAN 11번 표). 지금 **단계 8 끝 + 24번 고치기(버전 1.0.2, 현장 시험 남음)**. **흩어지기(브레이크) 없음**: 세모 랙은 홀 내내 제자리, 멈춘 번호 공만 빠지고 빈자리는 미스, 다음 홀은 지난 승자가 먼저, `PERFECT` = 첫 공부터 한 차례에 8번까지. 공 크기는 세모가 선 안 30mm·포켓과 안 겹치는 가장 큰 크기로 자동(`PoolTable.max_fit_radius`). 매트 공 번호 숫자 방향은 F2 "공 번호 방향"(`PocketSettings.number_mode`, 기본 = 자동: 출발 원에서 세모를 보는 눈에 바로 서게 계산, F2 에서 0/90/180/270 고정 가능, 매트에서만. 모니터 작은 당구대 숫자는 판이 돌아도 항상 바로). 캡처 확인: `godot --path . -s res://tools/capture_mat.gd -- 4420x1920 rot=1 dir=0`. (아래 오래된 브레이크·흩어짐 설명은 24번 전 기록이에요.) 앞 단계 7-2·7-3: `PoolTable`(당구대 계산), `EightBallRules`(한 홀의 규칙: 종류·차례·파울·프리볼·8번·탈락), `PoolMatch`(9홀 점수·윈너 브레이크),
  `PocketballGame`(그리기·연출·규칙 결과를 글자로), 모니터 사람 칸·스코어카드, 터치 메뉴 1~4명·그만두기. 
  게임 설정 4개(`PocketSettings`: 난이도·초보 모드·연속 제한·프리볼 방식)는 `SettingsStore` [pocketball] 에 저장하고, F2 설정 화면(main.gd 가 만들어진 메뉴에 칸을 끼움, scripts/core 는 안 고침)과 터치 "🎱 게임 설정"(`GameSettingsPanel`)이 같은 값을 바꿔요. 난이도를 홀 도중에 바꾸면 다음 홀부터. 
  **바다 친구 8마리**(penguin seal turtle octopus dolphin crab seahorse whale)는 다트 폴더에서 가져왔어요 (볼링과 그림이 똑같아요): `assets/characters/`(보통·_happy·_sad 3장씩, `src/` SVG),
  `SeaFriends`(이름·그리기), `SetupScreen`(처음 메뉴: 인원 1~4명 + 친구 고르기, 같은 친구 두 번 못 고름, "지난번 그대로"는 같은 인원일 때만, 🏠 버튼·3분 무입력 종료),
  `tools/make_characters.py`, `tools/voice_config.csv`(목소리). 볼링·다트 멘트(mp3, voice_lines)는 안 가져왔어요 (포켓볼 멘트는 단계 7).
  처음 메뉴 → `PocketballGame.start_game(친구 id 목록)` → 모니터 글자에 캐릭터 이름·그림. "그만두기" = 처음 메뉴. 매트에는 캐릭터를 그리지 않아요. 
  **연출(단계 6)**: 공 번호는 가운데 작은 흰 동그라미 + 어두운 숫자(`number_layout`). 매트: 브레이크 흰 물결·포켓 번쩍·파울 X·미스 점 흔들림·종류 반짝·8번 승리 테두리 깜빡(`_add_fx`, 흰색·글자 없음).
  모니터: `MonitorFx`(큰 글씨·표정·폭죽·공 날아가기, 줄 서서 하나씩). 게임은 `effect(kind, data)` 신호로 알리고, `RUN_OUT`/`BREAK_AND_RUN` 은 `EightBallRules` 가 판정해요.
  소리 자리는 `play_sfx("break"|"pocket"|"foul"|"miss"|"group"|"win")` → `sfx_requested` 신호 (단계 7 에서 연결). 
  **소리(단계 7)**: 효과음 8개(`assets/sounds/` break pocket foul miss group win runout champion, ElevenLabs 후보 3개 중 `tools/pick_sfx.py` 가 수치로 고름, 크기는 `sfx_gain.json`)와
  바다 친구 멘트 224개(`assets/voices/`, `tools/voice_lines.csv` 의 14사건 × 8마리 × 2줄)는 `PocketAudio`(scripts/game)가 내요. 효과음 먼저, 멘트는 줄 서서 하나씩(겹치지 않음).
  게임은 `sfx_requested` / `voice_requested` 신호만 보내요. 멘트는 F2 "AI 음성"이 켜져 있을 때만. `launcher/voice_start.mp3` = 돌고래 목소리 "포켓볼 퍼팅!". 다음은 단계 8(런처 파일·내보내기, 게임 완성 뒤).
  **7-1 고침**: ① 소리가 안 난 진짜 원인 = 작은 매트(시뮬레이터 3000x1000)에서 공이 흩어질 자리가 없어 `_scatter_for` 가 에러로 멈춰서 소리 코드까지 못 갔어요 → `PoolTable` 이 매트 크기에 맞게 당구대(바깥 여백 = 포켓 반지름+20)·공 크기(안쪽 세로÷6.5, 난이도 차이는 비율로 유지)를 자동으로 맞추고, 흩어지기는 간격을 줄여서라도 꼭 15개를 놓아요(`start_circle` 은 왼쪽 포켓과 안 겹치게).
  소리 로그: `[SFX] 이름` / `[VOICE] 파일 (캐릭터)` 가 출력 창에 찍혀요 (`PocketAudio`, F2 "소리 로그"로 끄기). ② 모니터는 `PoolBackdrop`(배경) + `PoolView`(로고·홀 배지·큰 캐릭터·사람 카드·공 15개 줄·스코어카드)이 그려요. 공 그림은 `BallArt` 하나를 매트와 모니터가 같이 써요. 옛 글자 줄(`status_bbcode`)은 안 보여 줘요(시험용으로만 남음).
  `tools/mock_golf_tracker.py --mat 3000x1000` 으로 작은 매트를 시험해요.
  **공 크기(7-2 뒤 키움)**: 지름 아마추어 360 / 프로 255 / 투어프로 180mm (`PoolTable.RADIUS_*`). 작은 매트는 "세모 랙 5줄이 당구대 세로에 들어가는 크기"(`max_fit_radius`, 5% 걸침 봐줌, 맨 뒷줄 모서리 공이 포켓과 안 겹침)까지 비율로 줄여요. 맞힘 거리는 공 반지름 + 21. 작은 당구대(`LiveTable`)는 F2 "매트 180도 돌리기"를 따라 돌아요.
  **볼트래커 결과 받는 규칙**: golf_traker 의 RESULT 는 "처음 메뉴·시작 연출이 아닐 때 시작한 굴림(TRACK START)" 뒤에 온 것만 친 공으로 받아요(`main.gd` `_track_live`). 출발 원 안에서 멈춘 공은 안 세고, 새 홀·처음부터·처음 메뉴 때 남은 신호를 비워요. 마우스 시험은 그대로예요. 시험: `tests/test_early_result.gd`.
  **단계 8**: `launcher/cover.png`·`preview.png` 는 `godot --path . -s res://tools/make_cover.gd` 로 코드로 그려요 (글자 없음). 내보내기 = `D:\pocketball9_release` (런처 /bundle 이 찾는 폴더), 설명서 `docs/MANUAL.md`, 현장 시험표 `docs/FIELD_TEST.md`. 처음 메뉴에 난이도 버튼 3개(F2 와 같은 값).
  **매트 180도는 기본 꺼짐** (섯다와 같게, 12-20 바꿈). 돌림 값은 C 모서리와 짝이라 공용 파일이 주인이고, F2 로 끄고 켠 값이 저장돼요. 시험: `tests/test_default_rotation.gd`.
  **7-2 모니터 디자인 (하네스 부품 + 당구 테마)**: `scripts/core/show/`(템플릿 부품 그대로)와 새 `sound_board.gd`·`docs/MONITOR_DESIGN.md`·`/show-check` 를 들여왔어요. 이 게임이 얹은 것:
  `PoolTheme`(테마: 짙은 당구장 색·노란 조명·선수 4색) · `PoolBackdrop`(ThemedBackdrop 상속: 초록 갓 조명 3개·나무 허리벽+금색 띠·분홍 네온 "8 BALL") ·
  `LiveTable`(LiveViewBase 상속: 작은 당구대. 매트와 같은 mm 로 공을 그리고 골프공 꼬리, 넣은 공은 포켓으로 굴러감) · `PoolView`(시안 배치: 제목·HOLE 배지·작은 당구대·차례 큰 칸·사람 카드(세로 카드)·남은 공 줄, "N연속!" 기울어진 글씨) ·
  `PoolEffects`(ShowEffects 상속, 포켓볼 소리와 겹치는 하네스 소리는 건너뜀) · `MonitorFx`(사건 → 등급: 파울·미스=miss, 1개=good, 2연속·브레이크 넣음=great, 8번·RUN OUT·BREAK&RUN=legend, 스코어카드/우승은 ResultCards).
  `ButtonSounds`(하네스, SoundBoard 용)와 이름이 겹쳐서 이 게임 것은 `PocketButtonSounds` 로 바꿨어요. 확인: `godot --path . -- --show-demo` 또는 F9 (캡처는 `captures/`, 소리 기록은 `logs/sound_날짜.txt`).
  **7-3 처음 시작 음향 (볼링 본뜸)**: `ButtonSounds`(모든 버튼 누름 소리 select/cancel, 친구 버튼 bubble) · 친구 고르면 퐁+통통+인사 멘트 · 켤 때 환영(`welcome`)+돌고래 멘트 · 처음 메뉴 배경 음악(`bgm`, F2 로 끄기, 게임 중엔 아주 작게) ·
  게임 시작 = `start` 소리 + 랙 공 15개가 위에서 하나씩 떨어져 `rack`(딱) + 끝나면 모니터 "GAME START!" + "첫 브레이크는 ○○!" 멘트 · 홀이 바뀌면 `hole_next` + "N번째 홀!" · 공이 굴러가는 동안 `roll` 반복 · 말하는 동안 효과음 -6dB(duck). 로그에 `[BGM]` 도 찍혀요.
- ⚠ **매트 글자 없음 규칙의 예외: 당구공 번호 숫자**(공 가운데 큰 흰 숫자)는 매트에 그려요. 다트판 숫자와 같은 예외예요. 그 밖의 글자는 모니터에만.
- 그리는 곳과 판정하는 곳은 같은 `PoolTable` 을 써요. 규칙 계산은 그림 없는 순수 클래스에 두고 테스트해요.
- HOLE_IN 은 `main.gd` 까지 "홀컵 자리에 멈춤" 으로만 넘어와요. 그래서 `PocketballGame` 이 멈춘 자리가 `mapping.holes` 의 홀컵 안인지 봐서 "파울 (홀컵)" 으로 처리해요.
- 게임이 공 자리를 `mock_balls.json` (SettingsStore 폴더)에 저장하고, 가짜 볼트래커(`b1`~`b15`, `break`, `miss`, `out`, `lost`, `hole`)가 읽어요. 판정에는 안 써요.
- 캐릭터(바다 친구 8마리)는 단계 5, 런처 파일·내보내기는 단계 8.
- `scripts/main.gd` 의 `GAME` 한 줄이 이 게임이에요. 게임에 `balls_bbcode()` 가 있으면 모니터에 남은 공 줄을 보여 줘요.

## 3. 폴더 지도

| 폴더 / 파일 | 내용 |
| --- | --- |
| `scripts/main.gd` | 껍데기: 창, 볼트래커, 매트 맞추기, 설정, 소리를 이어 줘요 |
| `scripts/core/` | 어느 게임이든 그대로 쓰는 부품. **게임 때문에 고치지 않아요** |
| `scripts/game/` | 게임 규칙: `pool_table.gd`(계산), `pocketball_game.gd`(그리기·판정) |
| `scripts/core/launcher_link.gd`, `launcher_idle.gd` | 런처 연결 도구: 🏠 버튼, 끄기 순서, 3분 자동 종료 (`--from-launcher` 쪽지가 있을 때만) |
| `launcher/` | 런처용 파일: `game.json`(게임 정보), `cover.png`(600×800), `preview.png`(1920×1080), `voice_start.mp3` |
| `assets/` | 출발 원 그림, 공통 효과음. 음성은 `assets/voices/` (만들면 생겨요) |
| `tests/` | 자동 테스트 |
| `tools/` | 가짜 볼트래커, 효과음·음성 만들기, 카드 그림 만들기(`make_cover.py`), `game.json` 검사(`check_game_json.py`, 런처 저장소 것 그대로), 테스트 실행 (`.gdignore` 지우지 않기) |
| `.claude/commands/` | `/test`, `/export`, `/voices` |
| `.githooks/` | 커밋 전 검사 |

### 창 3개

| 창 | 어디에 | 보여 주는 것 |
| --- | --- | --- |
| MatWindow | 프로젝터 → 매트 | 게임 그림만 (검은 바탕, **글자 없음** — 단, 당구공 번호 숫자는 예외) |
| 메인 창 | 모니터 2 (**기본 세로**) | 제목, 안내, 결과 |
| ControlWindow | 터치 모니터 (있으면) | 큰 버튼, 설정, 연결 상태 (**키보드가 없어요**) |

## 4. golf_traker (볼트래커) 연결 — 꼭 지킬 것

- 엔진 = 서버, 게임 = 손님. **TCP `127.0.0.1:9000`**, 한 줄에 JSON 하나 (`PROTOCOL.md v2.6`).
- `HELLO`(매트 크기, 출발 구역, 홀컵), `STATUS`(굴러가는 공), `RESULT`(`STOP`/`HOLE_IN`/`LOST`)를 받아요.
- 좌표는 매트 **왼쪽 위가 (0,0)**, 단위 mm.
- ⛔ 게임에서 `ALIGN`, `SET_ADDR` 같은 **명령을 보내지 않아요.**
- ⛔ golf_traker 코드는 **먼저 물어보지 않고 고치지 않아요.**

## 4-1. 런처에 붙이기 (퍼터존 게임 천국)

런처는 게임을 `게임.exe -- --from-launcher` 로 켜요. 이 쪽지(`--from-launcher`)가 **있을 때만** 아래가 생겨요. 쪽지 없이 켜면 지금과 똑같아요.
게임이 꺼지면 런처가 알아서 돌아오니, 게임은 **끄기만** 하면 돼요. 규칙 전체는 런처 저장소의 `docs/GAME_SIDE.md`.

- **처음 메뉴** (인원·레벨 고르는 화면): 큰 "🏠 다른 게임 고르기" 버튼 (높이 100 이상). 3분 동안 아무도 안 만지면 저절로 끄기 (게임 하는 중에는 세지 않아요).
- **우승 화면**: 버튼 두 개 — "↻  같은 게임 또 하기" (처음 메뉴로 돌아가기) / "🏠  다른 게임 고르기" (끄기).
- **끄는 순서**: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기. (`LauncherLink.on_before_quit` 로 등록한 순서대로 해요. `main.gd` 의 `_setup_launcher` 가 해 줘요)
- "그만두기"(게임 중 처음 메뉴로 돌아가기)는 그대로예요. 끄는 버튼이 아니에요.

예제 (처음 메뉴 화면을 만드는 곳에서):

```gdscript
# 처음 메뉴: 쪽지가 없으면 null 이라서 아무것도 안 생겨요
var home := LauncherLink.add_home_button(menu_layer, Rect2(60, 1500, 960, 120))

# 처음 메뉴가 보일 때만 3분을 세요 (게임 하는 중에는 false)
LauncherLink.watch_idle(self, func() -> bool: return menu_layer.visible)
```

```gdscript
# 우승 화면: 두 버튼
var again := Button.new()            # ↻  같은 게임 또 하기 → 처음 메뉴로
again.text = "↻  같은 게임 또 하기"
again.pressed.connect(show_first_menu)
win_layer.add_child(again)
LauncherLink.add_home_button(win_layer, Rect2(60, 1300, 960, 120))   # 🏠  다른 게임 고르기 → 끄기
```

- 매트 창·터치 창을 만지는 것도 "만졌다" 예요. 다른 창의 입력은 `LauncherIdle.touch()` 로 알려 줘요 (`main.gd` 의 `_on_window_input` 참고).
- 지금은 처음 메뉴가 없어서 `main.gd` 터치 버튼 층에 🏠 버튼을 붙이고, 3분 감시는 "항상 true" 자리표시예요. 단계 5에서 처음 메뉴(캐릭터 고르기)를 만들 때 "처음 메뉴가 보일 때만 true" 로 바꿔요.
- `LauncherLink.quit_action`(진짜 끄는 일)은 **시험에서만** 바꿔 끼워요.
- 내보내기(`/export`)는 `D:\<id>_release` 에 exe 와 `launcher/` 의 파일을 같이 넣고 `check_game_json.py --strict` 로 검사해요. `settings\` 는 건드리지 않아요.

## 4-2. 매트 맞추기(C)는 모든 게임 공용

- **C 는 한 게임에서만 하면 모든 게임에 같이 적용돼요.** 값은 런처 폴더의 `settings\mat_shared.cfg` 한 파일 (게임 exe 에서 보면 `exe 폴더\..\..\settings\mat_shared.cfg`)에 있어요. 템플릿의 `scripts/core/shared_mat.gd` (`SharedMat`)를 그대로 들여왔어요.
- 모서리와 짝인 "180° 돌림"(`mat_rotate_180`)·"그림 전체"(`mat_full_window`)·출발 원도 같이 저장해요. 게임 id 는 `launcher/game.json` 의 `pocketball9`.
- 순서: 공용 파일 있으면 그 값 → 없고 이 게임 값이 있으면 공용 파일을 만들어 줌 → 둘 다 없으면 기본 자리. F2 "매트 맞춤 모든 게임 같이 쓰기"(`[mat] use_shared`, 기본 켜짐)를 끄면 이 게임 `settings/` 만 써요. 예전 C 값(`settings/`)은 지우지 않아요.
- `main.gd` 의 `_sync_shared_mat`, `_on_calibration_finished` 안내, F2 적용 때 `save_shared_options` 도 템플릿과 같아요. 시험: `tests/test_shared_mat.gd`.
- **화면 설정(1·2·3번 화면 모니터, 2번 방향, 자동 정렬)도 공용 파일 `[screens]` 칸으로 모든 게임이 같이 써요** (`DisplaySettings.SHARED_KEYS`). F2 "매트 맞춤·화면 설정 모든 게임 같이 쓰기" 하나로 켜고 꺼요. 궤적 로그 둘째 줄 `[MAT] …` 에 공용 파일 상태가 남아요. 시험: `tests/test_shared_screens.gd`.
- **매트 180도는 그림만 돌려요**(섯다와 같게). 게임 코드에서 볼트래커 좌표를 뒤집지 않고, 처음 켤 때 억지로 켜지도 않아요 (기본 꺼짐, 돌림 값은 C 모서리와 짝이라 공용 파일이 주인).

## 5. 시험

- 전체 테스트: `python tools/run_tests.py` (커밋 전에 자동으로도 돌아요)
- 볼트래커 없이: 게임을 켜고 `python tools/mock_golf_tracker.py` → `break`, `b3`, `miss`, `out`, `lost`, `hole`, `2000 900`, `q`
  (진짜 볼트래커와 같은 포트라 **둘을 같이 켜지 않아요**)
- 마우스: 매트 창 왼쪽 클릭 = 공이 멈춤

## 6. 키보드

F2 설정 · F11 시험/실전 · C 매트 맞추기(Tab, Backspace, A, Z) · K 모서리 표시 · R 다시 하기 · S 소리 · V 음성.
새 키는 겹치지 않게 만들고, 터치 모니터에서도 필요하면 버튼을 만들어요.

## 7. 코드 약속

- 움직임은 `Tween`.
- 설정 저장은 **`SettingsStore` 로만** (exe 옆 `settings/`, 에디터에서는 `user://`). **`settings/` 는 지우거나 커밋하지 않아요.**
- 위치는 **매트 mm** 로 계산하고 `MatMapping` 으로 화면 픽셀로 바꿔요. 그리는 곳과 판정하는 곳이 같은 계산을 써야 해요.
- 새로 내보낼 때 `scripts/core/game_version.gd` 의 `VERSION` 을 올려요.
- 새 `.gd` 의 `.uid`, 그림·소리의 `.import` 도 같이 커밋해요. `.godot/`, `export/`, `*.exe` 는 올리지 않아요.
- ⛔ **`.env`(API 키)는 올리지도 열어 보지도 않아요.** 키는 `.env` 의 `ELEVENLABS_API_KEY` 에서 도구만 읽어요.
- 사용자가 고른 것(규칙, 크기, 화면 배치)을 바꾸기 전에는 **먼저 물어봐요.**

## 8. 일하는 순서

1. GitHub Desktop 에서 **Pull** 했는지 확인해요.
2. 작은 것 하나씩 고치고, 테스트를 돌려요.
3. 커밋 메시지는 쉬운 한국어 한 줄.
4. **커밋·Push 는 사용자가 해요.** Claude 는 부탁받았을 때만 git 을 써요.
