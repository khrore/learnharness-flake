import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

CURRENT = json.loads(Path(__file__).with_name("release.json").read_text())
PREFIX, PATCH = CURRENT["version"].rsplit(".", 1)
NEXT = {
    "version": f"{PREFIX}.{int(PATCH) + 1}",
    "hashes": {
        suffix: hashlib.sha256(digest.encode()).hexdigest()
        for suffix, digest in CURRENT["hashes"].items()
    },
}


def release(pin=NEXT):
    version = pin["version"]
    return {
        "tag_name": f"v{version}",
        "draft": False,
        "prerelease": False,
        "assets": [
            {
                "name": f"LearnHarness-{version}-{suffix}",
                "state": "uploaded",
                "digest": f"sha256:{digest}",
            }
            for suffix, digest in pin["hashes"].items()
        ],
    }


class UpdateTests(unittest.TestCase):
    def update(self, metadata, error=None, *, current=CURRENT):
        with tempfile.TemporaryDirectory() as tmp:
            script = shutil.copy(Path(__file__).with_name("update.py"), tmp)
            path = Path(tmp) / "release.json"
            original = json.dumps(current)
            path.write_text(original)
            result = subprocess.run(
                [sys.executable, script],
                input=json.dumps(metadata),
                capture_output=True,
                text=True,
                check=False,
            )
            updated = path.read_text()
        if error:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stderr)
            self.assertEqual(updated, original)
        else:
            self.assertEqual(result.returncode, 0, result.stderr)
        return updated

    def test_upgrade_updates_all_assets(self):
        self.assertEqual(json.loads(self.update(release())), NEXT)

    def test_patch_rollover_compares_numerically(self):
        # Cross a digit boundary where string ordering disagrees with numeric ordering.
        boundary = 10 ** len(PATCH)
        before = CURRENT | {"version": f"{PREFIX}.{boundary - 1}"}
        after = NEXT | {"version": f"{PREFIX}.{boundary}"}
        self.assertEqual(json.loads(self.update(release(after), current=before)), after)

    def test_same_release_leaves_no_diff(self):
        self.assertEqual(self.update(release(CURRENT)), json.dumps(CURRENT))

    def test_downgrade_and_replacement(self):
        self.update(release(CURRENT), "Refusing to downgrade", current=NEXT)
        replacement = CURRENT | {"hashes": NEXT["hashes"]}
        self.update(release(replacement), "Refusing to downgrade or replace")

    def test_unstable_release(self):
        for change in (
            {"draft": True},
            {"prerelease": True},
            {"tag_name": f"v{NEXT['version']}-rc1"},
        ):
            with self.subTest(change=change):
                self.update(release() | change, "Not a stable LearnHarness release")

    def test_incomplete_release_leaves_pin_unchanged(self):
        for index, suffix in enumerate(CURRENT["hashes"]):
            with self.subTest(suffix=suffix):
                data = release()
                data["assets"].pop(index)
                self.update(data, suffix)
            for change in (
                {"state": "new"},
                {"digest": None},
                {"digest": "sha256:abc"},
            ):
                with self.subTest(suffix=suffix, change=change):
                    data = release()
                    data["assets"][index].update(change)
                    self.update(data, suffix)
