import unittest

from audit_app_translations import ROOT, evidence, read, verified_findings


class ArbIntegrityTests(unittest.TestCase):
    def test_all_arb_bundles_reject_duplicate_keys(self):
        for path in sorted((ROOT / "lib" / "l10n").glob("app_*.arb")):
            with self.subTest(locale=path.stem):
                read(path)


class FindingEvidenceTests(unittest.TestCase):
    def test_missing_evidence_is_reported_as_gone_instead_of_crashing(self):
        self.assertIsNone(evidence("lib/main.dart", "no such text in this file"))
        self.assertIsNone(evidence("lib/no_such_file.dart", "anything"))

    def test_existing_evidence_keeps_its_line_number(self):
        found = evidence("pubspec.yaml", "name: devops_quiz")
        self.assertEqual(found["file"], "pubspec.yaml")
        self.assertGreaterEqual(found["line"], 1)

    def test_only_findings_with_live_evidence_are_reported(self):
        for finding in verified_findings():
            with self.subTest(finding=finding["id"]):
                self.assertTrue(finding["evidence"])
                self.assertTrue(all(item for item in finding["evidence"]))


if __name__ == "__main__":
    unittest.main()
