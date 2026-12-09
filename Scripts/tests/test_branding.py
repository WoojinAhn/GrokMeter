"""Keep owned names consistent while preserving reviewed compatibility contracts."""

import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[2]
POLICY_PATH = "Scripts/branding_exceptions.json"
GUARD_PATH = "Scripts/tests/test_branding.py"
LEGACY_NAME = "Cursor"
LEGACY_PATTERN = re.compile(LEGACY_NAME, re.IGNORECASE)
FABRICATED_NAME_PATTERNS = (
    re.compile(r"\bGrok[ -]IDE\b", re.IGNORECASE),
    re.compile(r"GrokAppAuthStore|GrokDotCom|GrokSh(?!ared)"),
    re.compile(r"\bgrok\.sh\b", re.IGNORECASE),
)
IDE_UI_PATHS = {
    "Sources/GrokMeter/MenuBarView.swift",
    "Sources/GrokMeter/SettingsGeneralTabViewController.swift",
    "Sources/GrokMeter/SettingsUsageTabViewController.swift",
    "Sources/GrokMeter/LoginWindow.swift",
}
AMBIGUOUS_IDE_LABEL = re.compile(r'"[^"\n]*\bIDE\b[^"\n]*"')
REASONS = {
    "bundle-preferences-signing", "css-platform", "external-service-domain",
    "external-reference-url", "external-ide-name",
    "ide-authentication", "ide-keychain", "installed-ide-path",
    "legacy-installation", "pagination-wire-key", "product-wire-value",
    "provider-model-classifier", "provider-model-id", "saved-keychain",
    "service-authentication", "stored-data-path", "stored-or-wire-fixture",
    "persisted-enum", "persisted-cache", "rename-history", "naming-guard",
}


def current_files(root):
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=root,
    ).decode("utf-8").split("\0")
    return {
        path: (root / path).read_bytes()
        for path in sorted(set(paths) - {""}) if (root / path).is_file()
    }


def validate_policy(policy):
    if not isinstance(policy, dict) or set(policy) != {"version", "exceptions"}:
        raise ValueError("Invalid naming policy keys")
    if type(policy["version"]) is not int or policy["version"] != 1:
        raise ValueError("Unsupported naming policy version")
    rules = policy["exceptions"]
    if not isinstance(rules, dict):
        raise ValueError("Naming exceptions must be grouped by file")
    for path, entries in rules.items():
        if (not isinstance(path, str) or path == POLICY_PATH
                or PurePosixPath(path).is_absolute() or ".." in PurePosixPath(path).parts
                or LEGACY_PATTERN.search(path)):
            raise ValueError(f"Invalid exception path: {path}")
        if not isinstance(entries, list) or not entries:
            raise ValueError(f"Empty or invalid exception list: {path}")
        tokens = set()
        for entry in entries:
            if not isinstance(entry, dict) or set(entry) != {"token", "count", "reason"}:
                raise ValueError(f"Invalid exception fields: {path}")
            token = entry["token"]
            if not isinstance(token, str) or not LEGACY_PATTERN.search(token) or token in tokens:
                raise ValueError(f"Invalid or duplicate exception token: {path}")
            if type(entry["count"]) is not int or entry["count"] <= 0:
                raise ValueError(f"Invalid exception count: {path}")
            if entry["reason"] not in REASONS:
                raise ValueError(f"Unrecognized exception reason: {path}")
            if entry["reason"] == "external-ide-name" and token.strip('`\" ').casefold() == LEGACY_NAME.casefold():
                raise ValueError(f"IDE name exceptions must include their specific context: {path}")
            tokens.add(token)
    return rules


def audit_files(files, policy):
    rules = validate_policy(policy)
    errors = []
    for path in sorted(set(rules) - set(files)):
        errors.append(f"Stale exception file: {path}")
    for path, content in sorted(files.items()):
        if LEGACY_PATTERN.search(path):
            errors.append(f"Legacy name in repository path: {path}")
        if any(pattern.search(path) for pattern in FABRICATED_NAME_PATTERNS):
            errors.append(f"Fabricated external name in repository path: {path}")
        if path == POLICY_PATH:
            # Its exact schema and token fields are checked above, avoiding recursive exceptions.
            continue
        try:
            if b"\0" in content:
                raise UnicodeError("binary resource")
            text = content.decode("utf-8")
        except UnicodeError:
            if LEGACY_NAME.lower().encode() in content.lower():
                errors.append(f"Legacy name in binary metadata: {path}")
            if path in rules:
                errors.append(f"Text exception points to a binary resource: {path}")
            continue
        # Only this guard's negative fixtures are exempt; all other test files remain checked.
        if path != GUARD_PATH:
            for number, line in enumerate(text.splitlines(), 1):
                if any(pattern.search(line) for pattern in FABRICATED_NAME_PATTERNS):
                    errors.append(f"Fabricated external name: {path}:{number}: {line.strip()[:180]}")
        if path in IDE_UI_PATHS:
            for number, line in enumerate(text.splitlines(), 1):
                if AMBIGUOUS_IDE_LABEL.search(line):
                    errors.append(f"Ambiguous IDE UI label: {path}:{number}: {line.strip()[:180]}")
        if PurePosixPath(path).name.startswith("README"):
            heading = f"## from {LEGACY_NAME} to Grok"
            match = re.search(rf"(?m)^{re.escape(heading)}\s*$", text)
            outside = text
            if match:
                following = re.search(r"(?m)^## ", text[match.end():])
                end = match.end() + following.start() if following else len(text)
                outside = text[:match.start()] + text[end:]
            # Actual external app names are not former GrokMeter branding.
            for entry in sorted(rules.get(path, []), key=lambda item: (-len(item["token"]), item["token"])):
                if entry["reason"] == "external-ide-name":
                    outside = outside.replace(entry["token"], " " * len(entry["token"]))
            if LEGACY_PATTERN.search(outside):
                errors.append(f"Legacy README name outside rename history: {path}")
        # Consume longer contracts before contained tokens, making overlapping counts unambiguous.
        for entry in sorted(rules.get(path, []), key=lambda item: (-len(item["token"]), item["token"])):
            token = entry["token"]
            count = text.count(token)
            if count != entry["count"]:
                errors.append(f"Exception count changed: {path}: {token!r}: expected {entry['count']}, found {count}")
            text = text.replace(token, " " * len(token))
        for number, line in enumerate(text.splitlines(), 1):
            if LEGACY_PATTERN.search(line):
                errors.append(f"Unclassified legacy name: {path}:{number}: {line.strip()[:180]}")
    return errors


class BrandingPolicyTests(unittest.TestCase):
    def policy(self, path="Sources/Settings.swift", token=None, count=1):
        return {"version": 1, "exceptions": {path: [{
            "token": token or f'"{LEGACY_NAME.lower()}"',
            "count": count, "reason": "persisted-enum",
        }]}}

    def test_repository_names_have_only_reviewed_exceptions(self):
        policy = json.loads((ROOT / POLICY_PATH).read_text())
        self.assertEqual(audit_files(current_files(ROOT), policy), [])

    def test_rejects_unclassified_ui_text_and_case_variants(self):
        for name in (LEGACY_NAME, LEGACY_NAME.lower(), LEGACY_NAME.upper()):
            with self.subTest(name=name):
                errors = audit_files({"Sources/UI.swift": f'let title = "{name} Models"'.encode()},
                                     {"version": 1, "exceptions": {}})
                self.assertTrue(any("Unclassified" in error for error in errors))

    def test_rejects_legacy_repository_paths(self):
        errors = audit_files({f"Sources/{LEGACY_NAME}Reader.swift": b""},
                             {"version": 1, "exceptions": {}})
        self.assertTrue(any("repository path" in error for error in errors))

    def test_rejects_extra_missing_and_stale_exceptions(self):
        token = f'"{LEGACY_NAME.lower()}"'
        for text in (token * 2, ""):
            with self.subTest(text=text):
                errors = audit_files({"Sources/Settings.swift": text.encode()}, self.policy())
                self.assertTrue(any("count changed" in error for error in errors))
        self.assertTrue(any("Stale" in error for error in audit_files({}, self.policy())))

    def test_accepts_exact_contract_and_rejects_an_additional_label(self):
        token = f'"{LEGACY_NAME.lower()}"'
        self.assertEqual(audit_files({"Sources/Settings.swift": token.encode()}, self.policy()), [])
        errors = audit_files({"Sources/Settings.swift": f'{token}\n{LEGACY_NAME} Models'.encode()}, self.policy())
        self.assertTrue(any("Unclassified" in error for error in errors))

    def test_longest_token_is_counted_before_contained_token(self):
        long = f"com.woojin.{LEGACY_NAME}Meter"
        short = f"{LEGACY_NAME}Meter"
        policy = self.policy(token=long)
        policy["exceptions"]["Sources/Settings.swift"].append(
            {"token": short, "count": 1, "reason": "legacy-installation"})
        self.assertEqual(audit_files({"Sources/Settings.swift": f"{long} {short}".encode()}, policy), [])

    def test_readme_exceptions_cannot_escape_history_section(self):
        heading = f"## from {LEGACY_NAME} to Grok"
        policy = self.policy(path="README.md", token=LEGACY_NAME, count=2)
        inside = f"# GrokMeter\n{heading}\nFormerly {LEGACY_NAME}Meter.\n## Install\nInstall GrokMeter."
        self.assertEqual(audit_files({"README.md": inside.encode()}, policy), [])
        outside = inside.replace(f"Formerly {LEGACY_NAME}Meter.", "Former name removed.") + f"\n{LEGACY_NAME}Meter"
        self.assertTrue(any("outside rename history" in error
                            for error in audit_files({"README.md": outside.encode()}, policy)))

    def test_binary_metadata_is_not_silently_treated_as_empty_text(self):
        errors = audit_files({"Resources/Icon.icns": b"\0" + LEGACY_NAME.encode()},
                             {"version": 1, "exceptions": {}})
        self.assertTrue(any("binary metadata" in error for error in errors))

    def test_external_ide_ui_names_are_exact_scoped_exceptions(self):
        path = "README.md"
        token = f"Connect {LEGACY_NAME}"
        policy = self.policy(path=path, token=token)
        policy["exceptions"][path][0]["reason"] = "external-ide-name"
        self.assertEqual(audit_files({path: token.encode()}, policy), [])
        for extra in (f"\n{LEGACY_NAME} Models", f"\n{token}"):
            self.assertNotEqual(audit_files({path: (token + extra).encode()}, policy), [])
        self.assertNotEqual(audit_files({path: token.encode(), "Sources/UI.swift": token.encode()}, policy), [])
        policy["exceptions"][path][0]["token"] = LEGACY_NAME
        with self.assertRaises(ValueError):
            validate_policy(policy)

    def test_rejects_ambiguous_ide_labels_in_connection_surfaces(self):
        labels = ["Open IDE", "Connect IDE", "IDE is not signed in", "Auth: IDE",
                  "Connect your IDE to view recent usage.", "Refresh on IDE activity",
                  "IDE credentials are encrypted.", "Prefer IDE connection."]
        for path in IDE_UI_PATHS:
            for label in labels:
                with self.subTest(path=path, label=label):
                    errors = audit_files({path: f'let label = "{label}"'.encode()},
                                         {"version": 1, "exceptions": {}})
                    self.assertTrue(any("Ambiguous IDE UI label" in error for error in errors))

    def test_readme_external_name_masking_preserves_overlaps_and_separators(self):
        path = "README.md"
        short = f"Connect {LEGACY_NAME}"
        long = f"{LEGACY_NAME} app: {short}"
        policy = {"version": 1, "exceptions": {path: [
            {"token": short, "count": 1, "reason": "external-ide-name"},
            {"token": long, "count": 1, "reason": "external-ide-name"},
        ]}}
        # Removing the short token first loses the long match; empty replacements can join fragments.
        text = f"{long}\n{LEGACY_NAME[:3]}{short}{LEGACY_NAME[3:]}"
        self.assertEqual(audit_files({path: text.encode()}, policy), [])

    def test_rejects_known_fabricated_names_in_source_docs_and_tests(self):
        for path, content in (
            ("Sources/Login.swift", b'let label = "Grok IDE"'),
            ("docs/login.md", b"Connect to Grok-IDE."),
            ("Tests/StorageTests.swift", b"func testGrokAppAuthStoreUsesLegacyService() {}"),
            ("Tests/DomainTests.swift", b"func testGrokDotComCookies() {}"),
            ("Tests/DomainTests.swift", b"func testGrokShCookies() {}"),
            ("Sources/API.swift", b'let url = "https://api.grok.sh/usage"'),
            ("Tests/GrokDotComTests.swift", b""),
        ):
            with self.subTest(path=path, content=content):
                errors = audit_files({path: content}, {"version": 1, "exceptions": {}})
                self.assertTrue(any("Fabricated external name" in error for error in errors))

    def test_accepts_real_consumer_hosts_models_and_owned_shared_types(self):
        files = {
            "Sources/GrokSharedAPIClient.swift": b"struct GrokSharedAPIClient {}",
            "docs/models.md": b"Grok 4.5, Grok CLI, https://grok.com and https://api.x.ai",
        }
        self.assertEqual(audit_files(files, {"version": 1, "exceptions": {}}), [])

    def test_only_guard_fixtures_skip_fabricated_phrase_check_not_legacy_check(self):
        policy = {"version": 1, "exceptions": {}}
        self.assertEqual(audit_files({GUARD_PATH: b"Grok IDE"}, policy), [])
        errors = audit_files({GUARD_PATH: LEGACY_NAME.encode()}, policy)
        self.assertTrue(any("Unclassified legacy name" in error for error in errors))

    def test_rejects_policy_broadening_and_invalid_schema(self):
        invalid = [
            {"version": 1, "exceptions": {}, "skip": ["Sources"]},
            {"version": 1, "exceptions": {POLICY_PATH: []}},
            self.policy(path="../outside.md"),
            self.policy(count=True),
        ]
        unknown_reason = self.policy()
        unknown_reason["exceptions"]["Sources/Settings.swift"][0]["reason"] = "anything"
        invalid.append(unknown_reason)
        for policy in invalid:
            with self.subTest(policy=policy), self.assertRaises(ValueError):
                validate_policy(policy)


if __name__ == "__main__":
    unittest.main()
