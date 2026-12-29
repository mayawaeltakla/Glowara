"""اختبارات tool/verify_apk_certs.py بـapksigner وهمي (لا يوجد Android SDK هنا).

كل «APK» ملف نصي يحوي بصمات مفصولة بفواصل أو كلمة INVALID؛ والـapksigner
الوهمي يطبع بالصيغتين الحقيقيتين (Signer #N و V2 Signer:).
"""
import io
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import verify_apk_certs as v  # noqa: E402
from signing_fingerprint import EXPOSED_SHA256, normalize_sha256  # noqa: E402

GOOD = normalize_sha256('ab' * 32)
OTHER = normalize_sha256('cd' * 32)

FAKE = '''#!/usr/bin/env python3
import sys
args = sys.argv[1:]
assert args[:2] == ["verify", "--print-certs"], args
body = open(args[2]).read().strip()
if body == "INVALID":
    sys.stderr.write("DOES NOT VERIFY\\nERROR: bad signature\\n")
    sys.exit(1)
if body == "NODIGEST":
    print("Verifies")
    sys.exit(0)
print("Verifies")
fmt = sys.argv[0].endswith("apksigner") and __import__("os").environ.get("FAKE_FMT", "new")
for i, fp in enumerate(x for x in body.split(",") if x):
    h = fp.replace(":", "").lower()
    if fmt == "old":
        print(f"Signer #{i + 1} certificate DN: CN=x")
        print(f"Signer #{i + 1} certificate SHA-256 digest: {h}")
    else:
        print(f"V2 Signer: certificate DN: CN=x")
        print(f"V2 Signer: certificate SHA-256 digest: {h}")
'''


class VerifyApkCertsTest(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp(prefix='glowara-apk-test-'))
        self.addCleanup(lambda: __import__('shutil').rmtree(self.dir, ignore_errors=True))
        self.signer = self.dir / 'apksigner'
        self.signer.write_text(FAKE)
        self.signer.chmod(0o755)

    def apk(self, name, body):
        p = self.dir / name
        p.write_text(body)
        return str(p)

    def run_main(self, apks, expected=GOOD, env=None):
        argv = ['--apksigner', str(self.signer)]
        if expected is not None:
            argv += ['--expected', expected]
        argv += list(apks)
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = v.main(argv, env if env is not None else {})
        return code, out.getvalue(), err.getvalue()

    def test_all_match_both_apksigner_formats(self):
        a = self.apk('arm64.apk', GOOD)
        b = self.apk('arm32.apk', GOOD.lower())
        for fmt in ('new', 'old'):
            with self.subTest(fmt=fmt):
                os.environ['FAKE_FMT'] = fmt
                self.addCleanup(os.environ.pop, 'FAKE_FMT', None)
                code, out, err = self.run_main([a, b])
                self.assertEqual(code, 0, err)
                self.assertIn('All 2 APK file(s)', out)

    def test_expected_from_environment(self):
        a = self.apk('a.apk', GOOD)
        code, _, err = self.run_main([a], expected=None,
                                     env={'GLOWARA_EXPECTED_SHA256': GOOD.replace(':', '').lower()})
        self.assertEqual(code, 0, err)

    def test_mismatch_reports_all_failures(self):
        ok = self.apk('ok.apk', GOOD)
        bad1 = self.apk('bad1.apk', OTHER)
        bad2 = self.apk('bad2.apk', OTHER)
        code, out, err = self.run_main([bad1, ok, bad2])
        self.assertEqual(code, 1)
        self.assertIn('bad1.apk', err)
        self.assertIn('bad2.apk', err)
        self.assertIn('2 of 3', err)
        self.assertIn('OK', out)

    def test_empty_missing_and_invalid_expected(self):
        a = self.apk('a.apk', GOOD)
        for value in ('', '   ', 'xyz', GOOD[:-3], None):
            with self.subTest(value=value):
                code, _, err = self.run_main([a], expected=value, env={})
                self.assertEqual(code, 1)
                self.assertIn('GLOWARA_EXPECTED_SHA256 is invalid', err)

    def test_expected_is_exposed_key(self):
        a = self.apk('a.apk', EXPOSED_SHA256)
        code, _, err = self.run_main([a], expected=EXPOSED_SHA256)
        self.assertEqual(code, 1)
        self.assertIn('invalid', err)

    def test_apk_signed_with_exposed_key(self):
        a = self.apk('a.apk', EXPOSED_SHA256)
        code, _, err = self.run_main([a])
        self.assertEqual(code, 1)
        self.assertIn('publicly exposed', err)

    def test_missing_file_and_no_files(self):
        code, _, err = self.run_main([str(self.dir / 'nope.apk')])
        self.assertEqual((code, 'file not found' in err), (1, True))
        code, _, err = self.run_main([])
        self.assertEqual((code, 'no APK files' in err), (1, True))

    def test_apksigner_failure(self):
        a = self.apk('a.apk', 'INVALID')
        code, _, err = self.run_main([a])
        self.assertEqual(code, 1)
        self.assertIn('verification failed', err)

    def test_no_digest_in_output(self):
        a = self.apk('a.apk', 'NODIGEST')
        code, _, err = self.run_main([a])
        self.assertEqual(code, 1)
        self.assertIn('could not read a certificate', err)

    def test_two_distinct_certificates(self):
        a = self.apk('a.apk', f'{GOOD},{OTHER}')
        code, _, err = self.run_main([a])
        self.assertEqual(code, 1)
        self.assertIn('more than one distinct', err)

    def test_same_certificate_repeated_is_fine(self):
        a = self.apk('a.apk', f'{GOOD},{GOOD}')
        code, _, err = self.run_main([a])
        self.assertEqual(code, 0, err)

    def test_find_apksigner_uses_numeric_order(self):
        home = self.dir / 'sdk'
        for ver in ('9.0.0', '33.0.2', '34.0.0', '100.0.0'.replace('100', '37')):
            d = home / 'build-tools' / ver
            d.mkdir(parents=True)
            (d / 'apksigner').write_text('')
        found = v.find_apksigner({'ANDROID_HOME': str(home)})
        self.assertTrue(found.endswith('37.0.0/apksigner'), found)

    def test_find_apksigner_missing(self):
        with self.assertRaises(FileNotFoundError):
            v.find_apksigner({'ANDROID_HOME': str(self.dir / 'empty')})
        with self.assertRaises(FileNotFoundError):
            v.find_apksigner({})

    def test_parse_digests(self):
        text = ('Signer #1 certificate SHA-256 digest: ' + 'AB' * 32 + '\n'
                'V3 Signer: certificate SHA-256 digest: ' + 'cd' * 32 + '\n'
                'Signer #1 certificate SHA-1 digest: ' + 'ef' * 20 + '\n')
        self.assertEqual(v.parse_certificate_digests(text), [GOOD, OTHER])


if __name__ == '__main__':
    unittest.main()
