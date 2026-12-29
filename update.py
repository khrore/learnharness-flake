import json
import re
import sys
from pathlib import Path


def version_tuple(version):
    return tuple(map(int, version.split(".")))


path = Path(__file__).with_name("release.json")
current = json.loads(path.read_text())
release = json.load(sys.stdin)
tag = release["tag_name"]
if (
    release["draft"]
    or release["prerelease"]
    or not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag)
):
    sys.exit(f"Not a stable LearnHarness release: {tag}")

version = tag[1:]
digests = {
    a["name"]: a.get("digest") for a in release["assets"] if a["state"] == "uploaded"
}
hashes = {}
for suffix in current["hashes"]:
    name = f"LearnHarness-{version}-{suffix}"
    digest = digests.get(name)
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest or ""):
        sys.exit(f"Missing asset or SHA-256 digest: {name}")
    hashes[suffix] = digest.removeprefix("sha256:")

latest = {"version": version, "hashes": hashes}
if latest == current:
    sys.exit(0)
if version_tuple(version) <= version_tuple(current["version"]):
    sys.exit("Refusing to downgrade or replace an existing release")

path.write_text(json.dumps(latest, indent=2) + "\n")
