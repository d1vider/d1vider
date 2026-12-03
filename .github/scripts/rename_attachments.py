#!/usr/bin/env python3
"""Rename exported xcresult attachments to their human-readable names.

`xcresulttool export attachments` writes files under UUID names plus a
manifest.json that maps each one to the name the test gave it. Without this the
screenshot artifact is thirteen indistinguishable UUIDs.

Usage: rename_attachments.py <directory>
"""
import json
import pathlib
import re
import sys


def readable_names(node, out):
    """Walk the manifest and collect (exportedFileName, suggestedHumanReadableName)."""
    if isinstance(node, dict):
        exported = node.get("exportedFileName")
        suggested = node.get("suggestedHumanReadableName")
        if isinstance(exported, str) and isinstance(suggested, str):
            out[exported] = suggested
        for value in node.values():
            readable_names(value, out)
    elif isinstance(node, list):
        for value in node:
            readable_names(value, out)


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2

    directory = pathlib.Path(sys.argv[1])
    manifest = directory / "manifest.json"
    if not manifest.is_file():
        print(f"no manifest.json in {directory}; leaving names as they are")
        return 0

    mapping: dict[str, str] = {}
    readable_names(json.loads(manifest.read_text()), mapping)
    if not mapping:
        print("manifest.json had no attachment names; leaving names as they are")
        return 0

    renamed = 0
    for exported, suggested in sorted(mapping.items()):
        source = directory / exported
        if not source.is_file():
            continue
        # Screenshots are attached as "01-Today"; the exporter appends an index and
        # a UUID. Keep the readable prefix and drop the noise.
        stem = re.sub(r"_\d+_[0-9A-Fa-f-]{36}$", "", pathlib.Path(suggested).stem)
        safe = re.sub(r"[^A-Za-z0-9._-]", "_", stem) or source.stem
        target = directory / f"{safe}{source.suffix}"

        counter = 2
        while target.exists() and target != source:
            target = directory / f"{safe}-{counter}{source.suffix}"
            counter += 1

        source.rename(target)
        renamed += 1
        print(f"{exported} -> {target.name}")

    print(f"renamed {renamed} attachment(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
