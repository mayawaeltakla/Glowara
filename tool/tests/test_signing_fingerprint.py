"""اختبارات صيغة البصمة المعتمدة (بلا شبكة)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from signing_fingerprint import (  # noqa: E402
    EXPOSED_SHA256,
    FingerprintError,
    normalize_sha256,
    require_expected,
)

# بصمة عشوائية عامة لا تخص أي مفتاح حقيقي (ثوابت اختبار فقط).
GOOD_PLAIN = '0123456789abcdef' * 4
GOOD_COLON = ':'.join(GOOD_PLAIN[i:i + 2] for i in range(0, 64, 2)).upper()


class NormalizeSha256Test(unittest.TestCase):
    def test_accepts_plain_lowercase(self):
        self.assertEqual(normalize_sha256(GOOD_PLAIN), GOOD_COLON)

    def test_accepts_plain_uppercase(self):
        self.assertEqual(normalize_sha256(GOOD_PLAIN.upper()), GOOD_COLON)

    def test_accepts_colon_separated_any_case(self):
        self.assertEqual(normalize_sha256(GOOD_COLON), GOOD_COLON)
        self.assertEqual(normalize_sha256(GOOD_COLON.lower()), GOOD_COLON)

    def test_accepts_keytool_prefix_and_surrounding_whitespace(self):
        self.assertEqual(normalize_sha256('  SHA256: ' + GOOD_COLON + '\n'), GOOD_COLON)
        self.assertEqual(normalize_sha256('SHA-256=' + GOOD_PLAIN), GOOD_COLON)

    def test_rejects_empty_and_blank(self):
        for value in (None, '', '   ', '\n\t'):
            with self.assertRaises(FingerprintError, msg=repr(value)):
                normalize_sha256(value)

    def test_rejects_wrong_length(self):
        for value in (GOOD_PLAIN[:-1], GOOD_PLAIN + '0', GOOD_PLAIN[:32],
                      GOOD_COLON[:-3], GOOD_COLON + ':00'):
            with self.assertRaises(FingerprintError, msg=value):
                normalize_sha256(value)

    def test_rejects_non_hex(self):
        for value in ('g' + GOOD_PLAIN[1:], GOOD_PLAIN[:-1] + 'z', 'not-a-fingerprint',
                      GOOD_COLON.replace('A', 'Q', 1)):
            with self.assertRaises(FingerprintError, msg=value):
                normalize_sha256(value)

    def test_rejects_misplaced_or_mixed_separators(self):
        mixed = GOOD_COLON[:6] + GOOD_PLAIN[6:]
        wrong_group = ':'.join(GOOD_PLAIN[i:i + 4] for i in range(0, 64, 4))
        dashes = GOOD_COLON.replace(':', '-')
        spaces = GOOD_COLON.replace(':', ' ')
        doubled = GOOD_COLON.replace(':', '::', 1)
        for value in (mixed, wrong_group, dashes, spaces, doubled):
            with self.assertRaises(FingerprintError, msg=value):
                normalize_sha256(value)

    def test_error_message_never_echoes_the_input(self):
        secret_like = 'not-a-hash-but-pretend-this-is-a-pasted-secret'
        with self.assertRaises(FingerprintError) as ctx:
            normalize_sha256(secret_like)
        self.assertNotIn(secret_like, str(ctx.exception))


class RequireExpectedTest(unittest.TestCase):
    def test_returns_normalized_value(self):
        self.assertEqual(require_expected(GOOD_PLAIN), GOOD_COLON)

    def test_rejects_the_exposed_key_in_every_spelling(self):
        spellings = (
            EXPOSED_SHA256,
            EXPOSED_SHA256.lower(),
            EXPOSED_SHA256.replace(':', ''),
            'SHA256: ' + EXPOSED_SHA256,
        )
        for value in spellings:
            with self.assertRaises(FingerprintError, msg=value):
                require_expected(value)

    def test_rejects_empty(self):
        with self.assertRaises(FingerprintError):
            require_expected('')


if __name__ == '__main__':
    unittest.main()
