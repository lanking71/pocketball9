# 사용 설명서

## 1. 준비물
- Godot 4.7 (GDScript 판)
- 파이썬 (가짜 볼트래커, 테스트, 소리 만들기). 효과음을 직접 만들 때는 `pip install numpy`
- 볼트래커 golf_traker (진짜 공으로 할 때)

## 2. 화면 설정 (F2 또는 "⚙ 설정" 버튼)
1. "화면 번호 보기" 를 눌러 모니터 번호를 확인해요.
2. 1번 = 매트(프로젝터), 2번 = 진행 모니터, 3번 = 터치 모니터를 골라요.
3. **적용** 을 눌러요. 다음에 켜도 그대로예요.
- F11 은 작은 창(시험) ↔ 전체화면(실전)을 바꿔요.

## 3. 매트 맞추기 (C)
1. C 를 누르면 빨간 점 4개가 나와요. 매트 네 모서리로 끌어요.
2. A = 자동 정렬, Z = 되돌리기, Tab = 홀컵/공으로 맞추기.
3. C 를 다시 누르면 저장돼요.
- K = 볼트래커를 맞출 때 쓰는 노란 십자.

## 4. 설정 저장과 백업
- exe 로 실행하면 exe 옆 `settings` 폴더에 저장돼요. exe 만 바꿔 넣으면 설정이 남아요.
- F2 의 "설정 백업", "백업 불러오기" 를 써요. 최근 10개를 남겨요.

## 5. 궤적 기록
- `settings/logs/track_날짜.txt`. 첫 줄에 버전, 시작 시각, 파일 경로가 있어요.
- F2 맨 아래에서 "기록 중 / 실패" 를 확인해요. 빗나가면 `# 빗나감 확인` 줄이 남아요.
- 로그는 자동으로 지워지지 않아요.
- 다른 공이 섞이는 것을 거르는 거리는 `settings.cfg` 의 `[tracker] near_mm`, `max_jump_mm`.

## 6. 소리
- 효과음 직접 만들기: `python tools/make_sounds.py`
- AI 효과음: `python tools/make_sfx.py` → `--listen 이름` → `--pick 이름 글자`
- AI 음성: `tools/voice_lines.csv` 를 고치고 `python tools/make_voices.py`
- 크기 맞추기: `python tools/make_sfx.py --balance`
- 게임에서 음성 멘트를 틀려면 코드에서 `voice_bank.say("성공" 에 해당하는 "hit", "all")` 처럼 불러요. 예시 게임은 음성을 아직 쓰지 않아요.

## 7. exe 만들기
1. Godot → 에디터 → 내보내기 템플릿 관리 → 템플릿 설치 (한 번만).
2. 프로젝트 → 내보내기 → Windows Desktop → 프로젝트 내보내기.
3. "디버그와 함께 내보내기" 는 꺼요. 프로젝트 폴더 밖에 저장해요.

## 8. 자동 테스트
- `python tools/run_tests.py`
- 커밋 전에 자동으로 돌리려면 `tools/install_hooks.bat` 를 한 번 더블클릭해요.
- Godot 를 못 찾는다고 하면 환경 변수 `GODOT` 에 `Godot_..._console.exe` 경로를 넣어요.
