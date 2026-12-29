#!/usr/bin/env python3
"""يتحقق من شهادة توقيع كل ملف APK رسمي مقابل البصمة المعتمدة.

الاستعمال::

    python3 tool/verify_apk_certs.py [--expected FP] [--apksigner PATH] APK [APK ...]

* البصمة المعتمدة من ``--expected`` أو من المتغير ``GLOWARA_EXPECTED_SHA256``؛
  إلزامية، وتُرفض الفارغة وغير الصالحة وبصمة المفتاح المكشوف.
* يشغّل ``apksigner verify --print-certs`` على كل ملف، فيفشل إن لم يتحقق التوقيع.
* يستخرج كل بصمات الشهادات التي يطبعها (تدعم الصيغتين
  ``Signer #1 certificate SHA-256 digest: ...`` و``V2 Signer: certificate SHA-256
  digest: ...``). يجب أن تكون بصمة واحدة فقط عبر كل مخططات التوقيع، وأن تطابق
  المعتمدة تمامًا.
* يفشل (رمز خروج 1) إن لم يُمرَّر أي ملف، أو غاب ملف، أو تعذّر استخراج بصمة، أو
  اختلفت بصمة أي ملف. يفحص كل الملفات ويذكر كلها في الخطأ، ولا يتوقف عند الأول.
* إن لم يُعطَ ``--apksigner`` يختار أعلى إصدار (مقارنة رقمية) من
  ``$ANDROID_HOME/build-tools/*/apksigner``.

لا يُطبع هنا إلا بصمات الشهادات (معلومة عامة)، لا أي سر.
"""
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

from signing_fingerprint import (
    EXPOSED_SHA256,
    FingerprintError,
    normalize_sha256,
    require_expected,
)

# تدعم صيغ apksigner القديمة والحديثة (build-tools 37 تطبع «V2 Signer: ...»).
_DIGEST_LINE = re.compile(
    r'^\s*(?:Signer\b[^\n]*?|V\d[\d.]*\s+Signer\b[^\n]*?)'
    r'certificate SHA-256 digest:\s*([0-9A-Fa-f]{64})\s*$',
    re.MULTILINE,
)


def parse_certificate_digests(output):
    """يعيد قائمة بصمات الشهادات بالصيغة القياسية كما طبعها apksigner."""
    return [normalize_sha256(m.group(1)) for m in _DIGEST_LINE.finditer(output)]


def _version_key(path):
    parts = re.findall(r'\d+', path.parent.name)
    return tuple(int(p) for p in parts), path.parent.name


def find_apksigner(environ=None):
    environ = os.environ if environ is None else environ
    roots = [environ.get(k) for k in ('ANDROID_HOME', 'ANDROID_SDK_ROOT') if environ.get(k)]
    found = []
    for root in roots:
        found.extend(Path(root).glob('build-tools/*/apksigner'))
    if not found:
        raise FileNotFoundError('apksigner not found under ANDROID_HOME/build-tools')
    return str(max(found, key=_version_key))


def check_apk(apksigner, apk, expected):
    """يعيد (بصمة, خطأ). الخطأ None عند النجاح."""
    path = Path(apk)
    if not path.is_file():
        return None, f'{apk}: file not found'
    result = subprocess.run(
        [apksigner, 'verify', '--print-certs', str(path)],
        capture_output=True, text=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip().splitlines()
        return None, f'{apk}: apksigner verification failed ({detail[0] if detail else "no detail"})'
    digests = sorted(set(parse_certificate_digests(result.stdout)))
    if not digests:
        return None, f'{apk}: could not read a certificate SHA-256 from apksigner output'
    if len(digests) > 1:
        return None, (f'{apk}: more than one distinct signing certificate '
                      f'({", ".join(digests)})')
    found = digests[0]
    if found == EXPOSED_SHA256:
        return found, f'{apk}: signed with the publicly exposed key ({found})'
    if found != expected:
        return found, f'{apk}: certificate SHA-256 {found} does not match the approved fingerprint'
    return found, None


def verify_all(apksigner, apks, expected):
    """يفحص كل الملفات ويعيد (قائمة نجاحات, قائمة أخطاء)."""
    ok, errors = [], []
    for apk in apks:
        found, error = check_apk(apksigner, apk, expected)
        if error:
            errors.append(error)
        else:
            ok.append((apk, found))
    return ok, errors


def main(argv=None, environ=None):
    environ = os.environ if environ is None else environ
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--expected', default=None,
                        help='approved SHA-256 (default: $GLOWARA_EXPECTED_SHA256)')
    parser.add_argument('--apksigner', default=None, help='path to apksigner')
    parser.add_argument('apks', nargs='*', help='APK files to verify')
    args = parser.parse_args(argv)

    def fail(message):
        print(f'::error::{message}', file=sys.stderr)
        return 1

    raw = args.expected if args.expected is not None else environ.get('GLOWARA_EXPECTED_SHA256', '')
    try:
        expected = require_expected(raw)
    except FingerprintError as error:
        return fail(f'GLOWARA_EXPECTED_SHA256 is invalid: {error}')
    if not args.apks:
        return fail('no APK files were given to verify')
    try:
        apksigner = args.apksigner or find_apksigner(environ)
    except FileNotFoundError as error:
        return fail(str(error))

    ok, errors = verify_all(apksigner, args.apks, expected)
    for apk, found in ok:
        print(f'OK {apk}: certificate SHA-256 {found}')
    if errors:
        for message in errors:
            print(f'::error::{message}', file=sys.stderr)
        return fail(f'{len(errors)} of {len(args.apks)} APK file(s) failed certificate verification')
    print(f'All {len(ok)} APK file(s) are signed with the approved certificate.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
