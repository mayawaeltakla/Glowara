#!/usr/bin/env python3
"""يجلب نص القرآن (quran-uthmani) حرفيًا من api.alquran.cloud ويحفظه ملفًا واحدًا للتطبيق.

لا يعدّل أي حرف: يُحفظ النص كما يصل. ثم يتحقق من:
  - 114 سورة، وعدد آيات كل سورة يطابق الجدول المعروف، والمجموع 6236؛
  - ترقيم الآيات متصل (داخل السورة وعلى مستوى المصحف)؛
  - أن النص لا يحوي إلا حروفًا عربية وعلامات المصحف والمسافة (لا HTML ولا لاتينية ولا أرقام).
أي مخالفة توقف السكربت دون كتابة الملف.
"""
import json
import re
import sys
import time
import urllib.request
from pathlib import Path

BASE = 'https://api.alquran.cloud/v1/surah/{n}/quran-uthmani'
OUT = Path('assets/quran/quran_uthmani.json')

AYAH_COUNTS = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
    112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
    54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
    14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
    29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
    11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
]
assert len(AYAH_COUNTS) == 114 and sum(AYAH_COUNTS) == 6236, 'internal ayah table is wrong'

# حروف عربية وعلامات المصحف وعلامات التشكيل والمسافة فقط.
ALLOWED = re.compile(r'^[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF\u200c\u200d \u00a0]+$')


def get(n):
    last = None
    for attempt in range(1, 6):
        try:
            with urllib.request.urlopen(BASE.format(n=n), timeout=30) as r:
                body = json.loads(r.read().decode('utf-8'))
            if body.get('code') == 200 and isinstance(body.get('data'), dict):
                return body['data']
            last = f"bad body: {body.get('status')}"
        except Exception as e:  # noqa: BLE001
            last = repr(e)
        time.sleep(1.5 * attempt)
    sys.exit(f'surah {n}: failed after retries: {last}')


def main():
    surahs = []
    expected_global = 1
    problems = []
    for n in range(1, 115):
        d = get(n)
        ayahs = d['ayahs']
        if d['number'] != n:
            problems.append(f'surah {n}: number mismatch {d["number"]}')
        if len(ayahs) != d['numberOfAyahs'] or len(ayahs) != AYAH_COUNTS[n - 1]:
            problems.append(f'surah {n}: ayah count {len(ayahs)} / api {d["numberOfAyahs"]} / expected {AYAH_COUNTS[n - 1]}')
        out = []
        for i, a in enumerate(ayahs, start=1):
            if a['numberInSurah'] != i:
                problems.append(f'surah {n}: numberInSurah {a["numberInSurah"]} at position {i}')
            if a['number'] != expected_global:
                problems.append(f'surah {n}: global number {a["number"]} expected {expected_global}')
            expected_global += 1
            text = a['text']
            if not text.strip() or not ALLOWED.match(text):
                bad = sorted({c for c in text if not ALLOWED.match(c)})
                problems.append(f'surah {n} ayah {i}: unexpected characters {[hex(ord(c)) for c in bad]}')
            out.append({'number': a['number'], 'numberInSurah': a['numberInSurah'], 'text': text})
        surahs.append({
            'number': d['number'],
            'name': d['name'],
            'englishName': d['englishName'],
            'numberOfAyahs': d['numberOfAyahs'],
            'ayahs': out,
        })
        time.sleep(0.15)
    if expected_global != 6237:
        problems.append(f'total ayahs {expected_global - 1} != 6236')
    if problems:
        print('\n'.join(problems[:60]))
        sys.exit(f'{len(problems)} problem(s); file not written')
    OUT.parent.mkdir(parents=True, exist_ok=True)
    data = {'edition': 'quran-uthmani', 'source': 'https://api.alquran.cloud', 'surahs': surahs}
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    print(f'ok: 114 surahs, 6236 ayahs, {OUT.stat().st_size} bytes')


if __name__ == '__main__':
    main()
