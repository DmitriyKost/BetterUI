#!/usr/bin/env python3
"""Build and validate a local ZIP using BetterUI's .pkgmeta exclusions.

No publishing, version changes or runtime generation. Optional --baseline checks
that runtime bytes and TOC execution order match a prior Git revision across
directory-only moves. Output must be outside the source checkout.
"""

import argparse
from collections import Counter
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile


ROOT = Path(__file__).resolve().parent.parent


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def toc_paths(text):
    return [line.strip() for line in text.splitlines()
            if line.strip() and not line.lstrip().startswith("#")]


def git_modes():
    modes = {}
    for record in git("ls-files", "--stage", "-z").split(b"\0"):
        if record:
            fields, path = record.split(b"\t", 1)
            modes[path.decode()] = int(fields.split()[0], 8)
    return modes


def package_rules():
    text = (ROOT / ".pkgmeta").read_text()
    package = re.search(r"^package-as:\s*([A-Za-z0-9_-]+)\s*$", text, re.M)
    if not package:
        raise ValueError("Missing package-as name")
    exclusions = []
    in_ignore = False
    for line in text.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if line == "ignore:":
            in_ignore = True
        elif line.startswith("package-as:"):
            continue
        elif in_ignore and re.fullmatch(r"\s+- [A-Za-z0-9_./-]+", line):
            exclusions.append(line.strip()[2:].rstrip("/"))
        else:
            raise ValueError("Unsupported packaging directive: " + line)
    return package.group(1), exclusions


def baseline_check(ref, toc, paths):
    modes = git_modes()
    old_toc = git("show", ref + ":BetterUI.toc").decode()
    old_paths = toc_paths(old_toc)
    assert [Path(p).name for p in old_paths] == [Path(p).name for p in paths], "Runtime order/identity changed"
    by_old_path = dict(zip(old_paths, paths))
    expected_toc = "".join(by_old_path.get(line.rstrip("\r\n"), line.rstrip("\r\n"))
                           + line[len(line.rstrip("\r\n")):]
                           for line in old_toc.splitlines(keepends=True))
    assert toc == expected_toc, "TOC changed beyond file paths"
    for old, new in zip(old_paths, paths):
        assert (ROOT / new).read_bytes() == git("show", ref + ":" + old), "Runtime implementation changed: " + new
        mode = git("ls-tree", ref, "--", old).decode().split()[0]
        current_mode = modes.get(new, (ROOT / new).stat().st_mode)
        assert bool(current_mode & 0o111) == (mode == "100755"), "Runtime Git file mode changed: " + new
    old_files = git("ls-tree", "-r", "--name-only", ref).decode().splitlines()
    media = [p for p in old_files if p.endswith((".tga", ".ogg")) or p in ("LICENSE", "Sounds/README.md")]
    for path in media:
        assert (ROOT / path).read_bytes() == git("show", ref + ":" + path), "Media/license changed: " + path
    print(f"PASS baseline {ref}: {len(paths)} byte-identical implementations/modes, exact TOC order/headers, {len(media)} unchanged media/license files")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline", help="Optional original Git revision to compare against")
    args = parser.parse_args()
    output = args.output.resolve()
    if output == ROOT or ROOT in output.parents:
        parser.error("Write the ZIP outside the source checkout")
    if not output.parent.is_dir():
        parser.error("Output parent directory must already exist")
    package, exclusions = package_rules()
    toc = (ROOT / "BetterUI.toc").read_text()
    paths = toc_paths(toc)
    assert len(paths) == len(set(paths)) and paths, "TOC contains duplicate/empty paths"
    for path in paths:
        assert not PurePosixPath(path).is_absolute() and ".." not in PurePosixPath(path).parts
        assert (ROOT / path).is_file(), "Missing manifest dependency: " + path
    if args.baseline:
        baseline_check(args.baseline, toc, paths)
    candidates = set(git("ls-files", "--cached", "--others", "--exclude-standard", "-z").decode().split("\0"))
    def excluded(path):
        return path == ".pkgmeta" or any(path == item or path.startswith(item + "/") for item in exclusions)
    files = sorted(p for p in candidates if p and (ROOT / p).is_file() and not excluded(p))
    required = set(paths) | {"BetterUI.toc", "LICENSE", "ASSETS.md", "CHANGELOG.md", "Sounds/README.md",
                             "Smooth.tga", "Soft.tga", "Dim.tga", "Keg_Icon.tga", "ProcGlowMask.tga"}
    required.update(f"Sounds/rtb-cash-register-{volume}.ogg" for volume in range(10, 101, 10))
    assert required <= set(files), "Missing packaged dependencies: " + repr(required - set(files))
    assert {p for p in files if p.endswith(".lua")} == set(paths), "ZIP would include unlisted runtime Lua"
    for path in files:
        assert not any(part in {"docs", "tests", "tools", ".opencode", ".git", "__pycache__"} for part in PurePosixPath(path).parts), path
        assert not path.endswith(("AGENTS.md", ".py", ".pyc", ".luac")) and path != "README.md", path
    modes = git_modes()
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            info = zipfile.ZipInfo.from_file(ROOT / path, package + "/" + path)
            info.external_attr = (modes.get(path, 0o100644) & 0xFFFF) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, (ROOT / path).read_bytes())
    with zipfile.ZipFile(output) as archive:
        assert archive.testzip() is None, "ZIP CRC failure"
        counts = Counter(archive.namelist())
        assert all(n == 1 for n in counts.values()), "Duplicate ZIP members"
        assert archive.read(package + "/BetterUI.toc").decode() == toc
        for path in files:
            assert archive.read(package + "/" + path) == (ROOT / path).read_bytes(), "Packaged content mismatch: " + path
            assert archive.getinfo(package + "/" + path).external_attr >> 16 == modes.get(path, 0o100644), "Packaged Git mode mismatch: " + path
        for path in paths:
            assert counts[package + "/" + path] == 1, "Manifest entry not packaged exactly once: " + path
    print(f"PASS package: {len(files)} files, {len(paths)} runtime modules loaded exactly once; docs/tests/tools/instructions excluded; media/attribution retained")
    print(output)


if __name__ == "__main__":
    main()
