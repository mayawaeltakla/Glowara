# Release signing: mandatory fingerprint verification

Summary of what the code does (the Arabic details are in `docs/SIGNING_AND_SECURITY.md`, section 6).

## Rules
- `GLOWARA_EXPECTED_SHA256` is **required** for an official release. It is the public SHA-256 fingerprint of the approved signing certificate. Accepted forms: 64 hex digits, or 32 colon-separated pairs, any case, optional `SHA256:` prefix.
- Rejected: missing, empty, wrong length, non-hex, bad or mixed separators, and the fingerprint of the publicly exposed old key.
- Error messages never echo the supplied value. Only public certificate fingerprints are ever printed.

## Where it is enforced
1. `tool/apply_signing.py` (before signing): validates the value, extracts the keystore certificate fingerprint with `keytool`, and requires an exact match. Fails on mismatch, extraction failure or the exposed key. `--test` mode (test-signed CI builds) is unchanged.
2. `tool/verify_apk_certs.py` (after the build): runs `apksigner verify --print-certs` on every `app-*-release.apk` produced (arm64-v8a, armeabi-v7a, x86_64) and requires the single signer certificate to equal the approved fingerprint. Fails if a file is missing, `apksigner` fails, no digest can be parsed, more than one certificate appears, or the digest differs. Reports all failures, not just the first.
3. `release.yml` calls it on all built APKs, then again on `Glowara.apk` and `Glowara-32bit.apk` right before `gh release create`.

## Tests
`python3 -m unittest discover -s tool/tests -v` (runs in `test.yml` with JDK 17). Uses a real `keytool` and a throwaway key generated at run time, and a fake `apksigner` for the APK checks.

## Not verified
- The real `apksigner` has not been run against these scripts; the first official release run is the real test.
- No release was run and no secret was created or changed by this change.

## Manual setup
Add `GLOWARA_EXPECTED_SHA256` as an environment secret in `production-release`. Until then an official release fails by design.

## `latest` release
Per the owner, the APK files were removed from the `latest` release on 28 December 2026; the release record and notes remain. On 29 December 2026 the GitHub API showed an empty asset list with the name and notes unchanged (the API cannot show when the removal happened).
