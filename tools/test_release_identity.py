import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('candidate', Path(__file__).parent / 'ci/package_candidate.py')
candidate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(candidate)

class ReleaseIdentityTests(unittest.TestCase):
    def test_only_tags_identify_a_release(self):
        self.assertEqual(candidate.release_tag('refs/tags/v0.24.0-alpha.2', '0.24.0'), 'v0.24.0-alpha.2')
        for prefix in ('refs/heads/codex/release-', 'refs/heads/release-request/'):
            self.assertEqual(candidate.release_tag(prefix + 'v0.24.0-alpha.2', '0.24.0'), '')
        self.assertEqual(candidate.release_tag('refs/heads/codex/editor-fix', '0.24.0'), '')
        self.assertEqual(candidate.release_tag('refs/pull/2/merge', '0.24.0'), '')
    def test_mismatched_or_malformed_release_request_fails_closed(self):
        for suffix in ('v0.23.0-alpha.1', 'v0.24.0', 'v0.24.0-alpha.1/x', 'v0.24.0-alpha.1\n'):
            with self.assertRaises(ValueError):
                candidate.release_tag('refs/tags/' + suffix, '0.24.0')

    def test_release_cannot_inherit_nearby_devices_from_internet(self):
        for badging in ["", "targetSdkVersion:'36'", "targetSdkVersion:'REL'"]:
            with self.assertRaisesRegex(ValueError, 'implicit local network'):
                candidate.verify_release_manifest(badging)
        self.assertEqual(candidate.verify_release_manifest("targetSdkVersion:'37'\n"), 37)

    def test_manifest_verification_rejects_the_android_debuggable_marker(self):
        badging = "targetSdkVersion:'37'\napplication: label='Omnialldoc'\n"
        candidate.verify_release_manifest(badging)
        with self.assertRaisesRegex(ValueError, 'allows Android debugging'):
            candidate.verify_release_manifest(badging + 'application-debuggable\n')

if __name__ == '__main__':
    unittest.main()
