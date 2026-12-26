#!/usr/bin/env python3
"""يجلب خطي التطبيق (Tajawal وPlus Jakarta Sans) كما هما من مستودعاتهما الرسمية ليُضمَّنا في التطبيق.

الخطان بترخيص SIL Open Font License؛ يُنسخ نص الترخيص معهما. لا يُعدَّل أي ملف خط.
تُسمّى الملفات بالصيغة التي تبحث عنها حزمة google_fonts في الأصول
(مثل Tajawal-Bold.ttf) فتستخدمها دون أي اتصال. أي ملف ناقص يوقف السكربت.
"""
import shutil
import subprocess
import sys
from pathlib import Path

OUT = Path('assets/google_fonts')
TAJAWAL = ['ExtraLight', 'Light', 'Regular', 'Medium', 'Bold', 'ExtraBold', 'Black']
JAKARTA = ['ExtraLight', 'Light', 'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']


def run(*cmd, cwd=None):
    subprocess.run(cmd, check=True, cwd=cwd)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path('/tmp/fontsrc')
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir()

    run('git', 'clone', '--depth', '1', '--filter=blob:none', '--sparse', 'https://github.com/google/fonts.git', str(tmp / 'gf'))
    run('git', 'sparse-checkout', 'set', 'ofl/tajawal', cwd=tmp / 'gf')
    run('git', 'clone', '--depth', '1', 'https://github.com/tokotype/PlusJakartaSans.git', str(tmp / 'pjs'))

    print('--- tajawal files'); print('\n'.join(sorted(p.name for p in (tmp / 'gf/ofl/tajawal').glob('*'))))
    print('--- jakarta ttf files'); print('\n'.join(sorted(str(p.relative_to(tmp / 'pjs')) for p in (tmp / 'pjs').rglob('*.ttf'))))

    missing = []
    for w in TAJAWAL:
        src = tmp / 'gf/ofl/tajawal' / f'Tajawal-{w}.ttf'
        (shutil.copyfile(src, OUT / src.name) if src.exists() else missing.append(str(src)))
    ttf_dirs = [p for p in (tmp / 'pjs').rglob('ttf') if p.is_dir()]
    for w in JAKARTA:
        found = [d / f'PlusJakartaSans-{w}.ttf' for d in ttf_dirs if (d / f'PlusJakartaSans-{w}.ttf').exists()]
        (shutil.copyfile(found[0], OUT / found[0].name) if found else missing.append(f'PlusJakartaSans-{w}.ttf'))
    lic = {'OFL-Tajawal.txt': tmp / 'gf/ofl/tajawal/OFL.txt'}
    for cand in ((tmp / 'pjs').rglob('OFL.txt')):
        lic['OFL-PlusJakartaSans.txt'] = cand
        break
    for name, src in lic.items():
        (shutil.copyfile(src, OUT / name) if src.exists() else missing.append(str(src)))
    if missing:
        sys.exit('missing: ' + ', '.join(missing))
    print('ok:', sorted(p.name for p in OUT.iterdir()))


if __name__ == '__main__':
    main()
