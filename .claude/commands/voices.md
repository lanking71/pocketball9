---
description: AI 음성 멘트(mp3)를 만들어요
argument-hint: "[언제, 예: 실패]"
---
음성 멘트를 만들어 주세요. 대상: $ARGUMENTS (비어 있으면 바뀐 줄 전부)

1. `tools/voice_lines.csv` 와 `tools/voice_config.csv` 를 확인해요.
2. 먼저 `python tools/make_voices.py --dry-run` 으로 크레딧 없이 표에 문제가 없는지 봐요.
   (dry-run 이 만든 삐 소리 파일은 확인 뒤에 `assets/voices` 에 남아 있으면 진짜로 다시 만들어야 해요)
3. ElevenLabs 크레딧이 쓰이니, 몇 줄을 만들지 알려 주고 **허락을 받은 뒤에** `python tools/make_voices.py` 를 돌려요. (대상이 있으면 `--only 대상`)
4. `python tools/make_sfx.py --balance` 로 소리 크기를 맞춰요.

`.env` 는 열어 보거나 화면에 찍지 않아요. 키는 도구가 알아서 읽어요.
