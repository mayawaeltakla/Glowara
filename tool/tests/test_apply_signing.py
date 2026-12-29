"""اختبارات tool/apply_signing.py مع keytool حقيقي ومفتاح مؤقت يُولَّد وقت الاختبار.

لا أسرار في الملف: كلمة المرور تُولَّد عشوائيًا في كل تشغيل، والمفتاح المؤقت
يُحذف مع المجلد المؤقت ولا علاقة له بأي مفتاح إصدار.
"""
import base64
import os
import re
import secrets
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOL))
from signing_fingerprint import EXPOSED_SHA256, normalize_sha256  # noqa: E402

SCRIPT = TOOL / 'apply_signing.py'
GRADLE = '''plugins { id("com.android.application") }
android {
    namespace = "com.example.x"
    defaultConfig {
        applicationId = "com.example.x"
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}
'''
ALIAS = 'testalias'


def _need_keytool():
    if shutil.which('keytool') is None:
        raise AssertionError('keytool is required for these tests (install a JDK)')


def _env(**extra):
    env = {k: v for k, v in os.environ.items() if not k.startswith('GLOWARA_')}
    env['PYTHONDONTWRITEBYTECODE'] = '1'
    env.update(extra)
    return env


class ApplySigningTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        _need_keytool()
        cls.base = Path(tempfile.mkdtemp(prefix='glowara-sign-test-'))
        cls.password = secrets.token_hex(12)
        jks = cls.base / 'throwaway.p12'
        env = _env(TEST_STOREPASS=cls.password)
        subprocess.run(
            ['keytool', '-genkeypair', '-keystore', str(jks), '-storetype', 'PKCS12',
             '-storepass:env', 'TEST_STOREPASS', '-keypass:env', 'TEST_STOREPASS',
             '-alias', ALIAS, '-keyalg', 'RSA', '-keysize', '2048', '-validity', '30',
             '-dname', 'CN=Glowara Unit Test'],
            check=True, capture_output=True, env=env)
        out = subprocess.run(
            ['keytool', '-list', '-v', '-keystore', str(jks), '-storepass:env', 'TEST_STOREPASS'],
            check=True, capture_output=True, text=True, env=env).stdout
        raw = re.search(r'SHA256:\s*([0-9A-F:]{95})', out).group(1)
        cls.fingerprint = normalize_sha256(raw)
        cls.keystore_b64 = base64.b64encode(jks.read_bytes()).decode()
        other = secrets.token_bytes(32).hex()
        cls.other_fingerprint = normalize_sha256(other)
        assert cls.other_fingerprint != cls.fingerprint

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.base, ignore_errors=True)

    def setUp(self):
        self.work = Path(tempfile.mkdtemp(prefix='glowara-work-', dir=self.base))
        (self.work / 'android/app').mkdir(parents=True)
        self.gradle = self.work / 'android/app/build.gradle.kts'
        self.gradle.write_text(GRADLE, encoding='utf-8')
        self.ks_path = self.base / f'out-{secrets.token_hex(4)}.jks'

    def run_script(self, *args, drop=(), **overrides):
        env = {
            'GLOWARA_KEYSTORE_B64': self.keystore_b64,
            'GLOWARA_STORE_PASSWORD': self.password,
            'GLOWARA_KEY_PASSWORD': self.password,
            'GLOWARA_KEY_ALIAS': ALIAS,
            'GLOWARA_EXPECTED_SHA256': self.fingerprint,
            'GLOWARA_KEYSTORE_PATH': str(self.ks_path),
        }
        env.update(overrides)
        for name in drop:
            env.pop(name, None)
        result = subprocess.run(
            [sys.executable, str(SCRIPT), *args], cwd=self.work,
            capture_output=True, text=True, env=_env(**env))
        combined = result.stdout + result.stderr
        self.assertNotIn(self.password, combined)
        self.assertNotIn(self.keystore_b64, combined)
        return result

    def assertRejected(self, result, fragment=None):
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn('release signing configured', result.stdout)
        self.assertNotIn('glowara', self.gradle.read_text())  # لم يُعدَّل gradle
        if fragment:
            self.assertIn(fragment, result.stderr)

    # ---- النجاح ----
    def test_correct_fingerprint_colon_form(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('release signing configured', result.stdout)
        self.assertIn(self.fingerprint, result.stdout)
        text = self.gradle.read_text()
        self.assertIn('signingConfigs.getByName("glowara")', text)
        self.assertIn('applicationId = "com.glowara.app"', text)
        mode = stat.S_IMODE(self.ks_path.stat().st_mode)
        self.assertEqual(mode, 0o600)

    def test_correct_fingerprint_other_spellings(self):
        plain = self.fingerprint.replace(':', '').lower()
        for value in (plain, 'SHA256:' + self.fingerprint, f'  {self.fingerprint.lower()}\n'):
            with self.subTest(value=value):
                self.gradle.write_text(GRADLE, encoding='utf-8')
                result = self.run_script(GLOWARA_EXPECTED_SHA256=value)
                self.assertEqual(result.returncode, 0, result.stderr)

    # ---- الرفض ----
    def test_wrong_fingerprint(self):
        result = self.run_script(GLOWARA_EXPECTED_SHA256=self.other_fingerprint)
        self.assertRejected(result, 'does not match GLOWARA_EXPECTED_SHA256')

    def test_empty_fingerprint(self):
        result = self.run_script(GLOWARA_EXPECTED_SHA256='')
        self.assertRejected(result, 'GLOWARA_EXPECTED_SHA256')

    def test_whitespace_only_fingerprint(self):
        result = self.run_script(GLOWARA_EXPECTED_SHA256='   ')
        self.assertRejected(result, 'GLOWARA_EXPECTED_SHA256')

    def test_absent_fingerprint(self):
        result = self.run_script(drop=('GLOWARA_EXPECTED_SHA256',))
        self.assertRejected(result, 'GLOWARA_EXPECTED_SHA256')
        self.assertFalse(self.ks_path.exists())

    def test_invalid_formats(self):
        bad = (
            self.fingerprint[:-3],
            self.fingerprint + ':00',
            'zz' + self.fingerprint[2:],
            'not-a-fingerprint',
            self.fingerprint.replace(':', '-'),
        )
        for value in bad:
            with self.subTest(value=value):
                result = self.run_script(GLOWARA_EXPECTED_SHA256=value)
                self.assertRejected(result, 'is invalid')
                self.assertFalse(self.ks_path.exists())

    def test_expected_equal_to_exposed_key_is_rejected(self):
        result = self.run_script(GLOWARA_EXPECTED_SHA256=EXPOSED_SHA256)
        self.assertRejected(result, 'publicly exposed')

    def test_each_other_required_variable(self):
        for name in ('GLOWARA_KEYSTORE_B64', 'GLOWARA_STORE_PASSWORD',
                     'GLOWARA_KEY_PASSWORD', 'GLOWARA_KEY_ALIAS', 'GLOWARA_KEYSTORE_PATH'):
            with self.subTest(name=name):
                result = self.run_script(drop=(name,))
                self.assertRejected(result, name)

    def test_wrong_store_password(self):
        result = self.run_script(GLOWARA_STORE_PASSWORD=secrets.token_hex(12))
        self.assertRejected(result, 'could not be opened')

    def test_wrong_alias(self):
        result = self.run_script(GLOWARA_KEY_ALIAS='no-such-alias')
        self.assertRejected(result, 'could not be opened')

    def test_keystore_path_inside_repo(self):
        result = self.run_script(GLOWARA_KEYSTORE_PATH=str(self.work / 'inside.jks'))
        self.assertRejected(result, 'outside the repository')
        self.assertFalse((self.work / 'inside.jks').exists())

    def test_fake_keytool_reporting_exposed_key(self):
        bindir = Path(tempfile.mkdtemp(dir=self.base))
        fake = bindir / 'keytool'
        fake.write_text(
            '#!/bin/sh\necho "Certificate fingerprints:"\n'
            f'echo "\t SHA256: {EXPOSED_SHA256}"\n', encoding='utf-8')
        fake.chmod(0o755)
        path = str(bindir) + os.pathsep + os.environ['PATH']
        result = self.run_script(PATH=path)
        self.assertRejected(result, 'publicly exposed')

    # ---- وضع الاختبار ----
    def test_test_mode_needs_no_expected_value(self):
        result = self.run_script('--test', drop=tuple(
            n for n in ('GLOWARA_KEYSTORE_B64', 'GLOWARA_STORE_PASSWORD',
                        'GLOWARA_KEY_PASSWORD', 'GLOWARA_KEY_ALIAS',
                        'GLOWARA_EXPECTED_SHA256', 'GLOWARA_KEYSTORE_PATH')))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('NOT an official release', result.stdout)
        self.assertIn('signingConfigs.getByName("debug")', self.gradle.read_text())


if __name__ == '__main__':
    unittest.main()
