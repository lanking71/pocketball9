"""효과음 후보 3개를 수치로 재서 가장 좋은 1개를 골라요 (듣지 않고 고르기).
점수에 쓰는 것: 길이(목표 안에 들어오는지), 앞 무음(짧을수록 좋음), 뒤 무음, 가장 큰 순간(찢어짐/잘림 위험), 평균 크기.
사용: python tools/pick_sfx.py          (표를 보여 주고 고른 뒤 assets/sounds/이름.mp3 로 복사)
      python tools/pick_sfx.py --dry    (표만 보여 주기)
"""
import math
import sys

import make_sfx as ms

MAX_SECONDS = {"break": 1.0, "pocket": 0.8, "foul": 0.6, "miss": 0.5, "group": 0.8,
               "win": 2.0, "runout": 3.0, "champion": 4.0,
               "bubble": 0.5, "rack": 0.5, "roll": 3.0, "hole_next": 1.0, "welcome": 2.5, "bgm": 30.0}
# 끊김 없이 반복해야 하는 소리: 처음과 끝의 크기가 비슷해야 하고, 앞뒤 무음이 짧아야 해요
LOOPS = ("bgm", "roll")
LOUD = -35.0  # 이 아래는 "무음" (dBFS, 20ms 조각)


def analyze(path):
    pcm, rate = ms.read_pcm(path)
    win = int(rate * 0.02) * 2
    levels = []
    for i in range(0, len(pcm) - win + 1, win):
        r = ms._rms16(pcm[i:i + win])
        levels.append(20 * math.log10(max(r, 1) / 32768.0))
    total = len(levels) * 0.02
    first = next((i for i, v in enumerate(levels) if v > LOUD), len(levels))
    last = next((i for i, v in enumerate(reversed(levels)) if v > LOUD), len(levels))
    loud_cnt = [v for v in levels if v > LOUD]
    rms = 10 * math.log10(sum(10 ** (v / 10) for v in loud_cnt) / max(len(loud_cnt), 1)) if loud_cnt else -99.0
    peak = 20 * math.log10(max(ms._peak16(pcm), 1) / 32768.0)
    tail_end = levels[-3:] if len(levels) >= 3 else levels
    cut = max(tail_end) > -30.0  # 끝이 아직 큰 소리면 잘렸을 수 있어요
    head_db = sum(levels[:25]) / max(len(levels[:25]), 1)   # 처음 0.5초 평균
    end_db = sum(levels[-25:]) / max(len(levels[-25:]), 1)  # 마지막 0.5초 평균
    return {"len": total, "lead": first * 0.02, "tail": last * 0.02, "rms": rms, "peak": peak, "cut": cut,
            "loop_gap": abs(head_db - end_db)}


def score(name, a):
    limit = MAX_SECONDS.get(name, 3.0)
    s = 100.0
    if a["len"] > limit + 0.2:
        s -= 40 + 20 * (a["len"] - limit)      # 너무 길면 크게 감점
    s -= min(a["lead"], 1.0) * 40              # 앞 무음
    s -= max(0.0, a["tail"] - 0.3) * 15        # 뒤 무음이 너무 길면
    if a["cut"]:
        s -= 15                                 # 잘림 의심
    if a["peak"] > -0.5:
        s -= 15                                 # 찢어짐(클리핑) 위험
    if a["rms"] < -32:
        s -= 15                                 # 너무 작음
    if a["rms"] > -10:
        s -= 10                                 # 너무 시끄러움
    if a["len"] < limit * 0.35:
        s -= 10                                 # 너무 짧음
    if name in LOOPS:
        s -= min(a["loop_gap"], 20.0) * 2.0     # 처음과 끝 크기가 다르면 반복할 때 툭 끊겨요
        s += 15 if a["cut"] else 0              # 반복 소리는 끝이 큰 게 정상이라 잘림 감점을 되돌려요
    return s


def main():
    dry = "--dry" in sys.argv
    items = ms.load_list()
    data = ms.load_manifest()
    print("%-9s %-2s %5s %5s %5s %7s %7s %-4s %6s" % ("이름", "후보", "길이", "앞무음", "뒤무음", "평균dB", "피크dB", "잘림", "점수"))
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for name in (only or MAX_SECONDS):
        best = None
        for letter in "abc":
            it = ms.find_item(data, name, letter)
            if it is None:
                continue
            a = analyze(ms.candidate_path(it))
            sc = score(name, a)
            print("%-9s %-2s %5.2f %6.2f %6.2f %7.1f %7.1f %-4s %6.1f" % (
                name, letter, a["len"], a["lead"], a["tail"], a["rms"], a["peak"], "의심" if a["cut"] else "-", sc))
            if best is None or sc > best[0]:
                best = (sc, letter)
        if best and not dry:
            ms.run_pick(items, name, best[1])
        if best:
            print("  → %s: %s 선택 (점수 %.1f)" % (name, best[1], best[0]))


if __name__ == "__main__":
    main()
