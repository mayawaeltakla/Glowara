#!/usr/bin/env python3
"""يهيّئ مشروع Android المولَّد في CI: معرّف التطبيق والتوقيع.

الوضعان:

* ``--test``: يضبط ``applicationId`` فقط ويُبقي توقيع التجربة (debug) الذي يضعه
  Flutter. يُستعمل في بناء PR والاختبار. النتيجة **ليست إصدارًا رسميًا**.
* بدون ``--test`` (وضع الإصدار): يتطلب كل بيانات الاعتماد من متغيرات البيئة
  (أسرار GitHub Actions) ويفشل بوضوح إن نقص أي منها. لا توجد قيم افتراضية ولا
  رجوع إلى أي مفتاح قديم.

متغيرات وضع الإصدار (كلها إلزامية):

* ``GLOWARA_KEYSTORE_B64``: ملف keystore مشفّر Base64.
* ``GLOWARA_STORE_PASSWORD`` و``GLOWARA_KEY_PASSWORD`` و``GLOWARA_KEY_ALIAS``.
* ``GLOWARA_EXPECTED_SHA256``: بصمة SHA-256 المعتمدة لشهادة التوقيع (64 خانة hex،
  وتُقبل مفصولة بنقطتين). إلزامية: تُرفض القيمة الفارغة وغير الصالحة وبصمة المفتاح
  المكشوف، ويجب أن تطابق بصمة الـkeystore تمامًا قبل أي بناء.
* ``GLOWARA_KEYSTORE_PATH``: مسار ملف مؤقت خارج المستودع (مثل ``$RUNNER_TEMP``)
  يُكتب إليه المفتاح بصلاحيات 600. يحذفه الـworkflow في خطوة ``if: always()``.

بعد البناء يتحقق ``verify_apk_certs.py`` من شهادة كل APK ناتج.

لا تُكتب كلمات المرور في أي ملف ولا تُطبع في السجلات: يقرأها Gradle من البيئة.
"""
import base64
import binascii
import os
import re
import subprocess
import sys
from pathlib import Path

from signing_fingerprint import (  # بصمة المفتاح المكشوف مرفوضة دائمًا في وضع الإصدار
    EXPOSED_SHA256,
    FingerprintError,
    normalize_sha256,
    require_expected,
)

APPLICATION_ID = 'com.glowara.app'
REQUIRED = (
    'GLOWARA_KEYSTORE_B64',
    'GLOWARA_STORE_PASSWORD',
    'GLOWARA_KEY_PASSWORD',
    'GLOWARA_KEY_ALIAS',
    'GLOWARA_EXPECTED_SHA256',
    'GLOWARA_KEYSTORE_PATH',
)

app = Path('android/app')
test_mode = '--test' in sys.argv[1:]


def fail(message):
    print(f'::error::{message}', file=sys.stderr)
    sys.exit(1)


def prepare_keystore():
    """يتحقق من الأسرار ويكتب الـkeystore لملف مؤقت ويطابق بصمته مع المعتمدة."""
    missing = [name for name in REQUIRED if not os.environ.get(name, '').strip()]
    if missing:
        fail('Release signing credentials are missing: ' + ', '.join(missing))
    # صيغة البصمة المعتمدة تُفحص قبل كتابة أي ملف. لا تُطبع القيمة المُدخلة.
    try:
        expected = require_expected(os.environ['GLOWARA_EXPECTED_SHA256'])
    except FingerprintError as error:
        fail(f'GLOWARA_EXPECTED_SHA256 is invalid: {error}')
    path = Path(os.environ['GLOWARA_KEYSTORE_PATH']).resolve()
    if Path.cwd().resolve() in path.parents:
        fail('GLOWARA_KEYSTORE_PATH must be outside the repository checkout')
    try:
        data = base64.b64decode(os.environ['GLOWARA_KEYSTORE_B64'], validate=False)
    except (binascii.Error, ValueError):
        fail('GLOWARA_KEYSTORE_B64 is not valid Base64')
    if not data:
        fail('GLOWARA_KEYSTORE_B64 decoded to an empty file')
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, 'wb') as handle:
        handle.write(data)
    os.chmod(path, 0o600)

    result = subprocess.run(
        ['keytool', '-list', '-v', '-keystore', str(path),
         '-storepass:env', 'GLOWARA_STORE_PASSWORD',
         '-alias', os.environ['GLOWARA_KEY_ALIAS']],
        capture_output=True, text=True,
    )
    if result.returncode != 0:
        fail('keystore could not be opened with the given password and alias')
    if 'trustedCertEntry' in result.stdout:
        fail('the alias is a certificate-only entry and has no private key')
    match = re.search(r'SHA-?256:\s*([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){31})', result.stdout)
    if not match:
        fail('could not read the certificate fingerprint')
    fingerprint = normalize_sha256(match.group(1))
    if fingerprint == EXPOSED_SHA256:
        fail('this keystore is the publicly exposed Glowara key and must not be used')
    if fingerprint != expected:
        fail('keystore certificate fingerprint does not match GLOWARA_EXPECTED_SHA256 '
             f'(keystore certificate SHA-256: {fingerprint})')
    print(f'Release certificate SHA-256: {fingerprint} (matches GLOWARA_EXPECTED_SHA256)')


def patch_gradle():
    kts = app / 'build.gradle.kts'
    groovy = app / 'build.gradle'
    if kts.exists():
        text = kts.read_text(encoding='utf-8')
        if not test_mode and 'GLOWARA_KEYSTORE_PATH' not in text:
            block = '''
    signingConfigs {
        create("glowara") {
            storeFile = file(System.getenv("GLOWARA_KEYSTORE_PATH"))
            storePassword = System.getenv("GLOWARA_STORE_PASSWORD")
            keyAlias = System.getenv("GLOWARA_KEY_ALIAS")
            keyPassword = System.getenv("GLOWARA_KEY_PASSWORD")
        }
    }
'''
            text, n = re.subn(r'(\nandroid\s*\{)', lambda m: m.group(1) + block, text, count=1)
            if n == 0:
                fail('android block not found')
            text, n = re.subn(r'signingConfigs\.getByName\("debug"\)',
                              'signingConfigs.getByName("glowara")', text)
            if n == 0:
                fail('debug signing line not found')
        text, n = re.subn(r'applicationId\s*=\s*"[^"]+"',
                          f'applicationId = "{APPLICATION_ID}"', text, count=1)
        if n == 0:
            fail('applicationId not found')
        kts.write_text(text, encoding='utf-8')
    elif groovy.exists():
        text = groovy.read_text(encoding='utf-8')
        if not test_mode and 'GLOWARA_KEYSTORE_PATH' not in text:
            block = '''
    signingConfigs {
        glowara {
            storeFile file(System.getenv("GLOWARA_KEYSTORE_PATH"))
            storePassword System.getenv("GLOWARA_STORE_PASSWORD")
            keyAlias System.getenv("GLOWARA_KEY_ALIAS")
            keyPassword System.getenv("GLOWARA_KEY_PASSWORD")
        }
    }
'''
            text, n = re.subn(r'(\nandroid\s*\{)', lambda m: m.group(1) + block, text, count=1)
            if n == 0:
                fail('android block not found')
            text, n = re.subn(r'signingConfigs\.debug', 'signingConfigs.glowara', text)
            if n == 0:
                fail('debug signing line not found')
        text, n = re.subn(r'applicationId\s*=?\s*"[^"]+"',
                          f'applicationId "{APPLICATION_ID}"', text, count=1)
        if n == 0:
            fail('applicationId not found')
        groovy.write_text(text, encoding='utf-8')
    else:
        fail('no build.gradle(.kts) found')


if not app.exists():
    fail('android/app is missing')
if not test_mode:
    prepare_keystore()
patch_gradle()
print('test build (debug-signed, NOT an official release)' if test_mode else 'release signing configured')
