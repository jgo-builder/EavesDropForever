#!/usr/bin/env python3
"""Fail the build if the addon zip or the GitHub release tree has blocked wording."""
import os
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ADDON = os.path.join(ROOT, "EavesDropForever")
WORDS = ("zs" + "bt", "zo" + "re", "clean" + ".?" + "room", "re" + "write")
PAT = re.compile("|".join(WORDS), re.I)
GITHUB = "https://github.com/jgo-builder/EavesDropForever.git"


def scan_bytes(label, data):
    hits = []
    text = data.decode("utf-8", "replace")
    for number, line in enumerate(text.splitlines(), 1):
        if PAT.search(line):
            hits.append("%s:%d:%s" % (label, number, line.strip()))
    return hits


def addon_files():
    found = []
    for dirpath, dirnames, filenames in os.walk(ADDON):
        dirnames[:] = [name for name in dirnames if name != ".git"]
        for name in filenames:
            found.append(os.path.join(dirpath, name))
    return found


def check_zip():
    hits = []
    if not os.path.isdir(ADDON):
        return ["addon folder is missing"]
    for dirpath, dirnames, filenames in os.walk(ADDON):
        for name in dirnames + filenames:
            if name.lower() == "research.md" or name.lower() == "docs":
                hits.append("repo-only path in addon folder: " + os.path.join(dirpath, name))
    handle, path = tempfile.mkstemp(prefix="edf-pack-", suffix=".zip")
    os.close(handle)
    try:
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
            for full in addon_files():
                rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
                archive.write(full, rel)
        with zipfile.ZipFile(path) as archive:
            names = archive.namelist()
            if not names or not all(name == "EavesDropForever/" or name.startswith("EavesDropForever/") for name in names):
                hits.append("zip root is not the EavesDropForever folder")
            for name in names:
                base = os.path.basename(name.rstrip("/")).lower()
                if base == "research.md" or "/docs/" in ("/" + name.lower()):
                    hits.append("repo-only path in zip: " + name)
                if name.endswith("/"):
                    continue
                hits.extend(scan_bytes("zip:" + name, archive.read(name)))
    finally:
        os.remove(path)
    return hits


def git(args, cwd=ROOT):
    return subprocess.run(["git"] + args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)


def github_rev():
    fetched = git(["fetch", "--depth", "1", GITHUB, "main"])
    if fetched.returncode == 0:
        head = git(["rev-parse", "FETCH_HEAD"])
        if head.returncode == 0:
            return head.stdout.strip(), None
        return None, "GitHub fetch did not produce a release tree"
    local = git(["rev-parse", "--verify", "github/main"])
    if local.returncode == 0:
        return local.stdout.strip(), None
    return None, "could not fetch the GitHub release tree: " + fetched.stderr.strip()


def check_github():
    rev, error = github_rev()
    if error:
        return [error]
    listed = git(["grep", "-n", "-i", "-E", "|".join(WORDS), rev])
    if listed.returncode == 1:
        return []
    if listed.returncode != 0:
        return ["GitHub release tree grep failed: " + listed.stderr.strip()]
    hits = []
    for line in listed.stdout.splitlines():
        hits.append("github:" + line)
    return hits


def main():
    hits = check_zip() + check_github()
    if hits:
        sys.stdout.write("\n".join(hits) + "\n")
        return 1
    sys.stdout.write("package grep clean\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
