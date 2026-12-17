#!/usr/bin/env python3
"""Check the packaged launcher aliases, after manifest merging and signing."""

import argparse
import re
import subprocess

ICONS = {
    "original": "mipmap/ic_launcher",
    "spotify": "drawable/identity_spotify",
    "tidal": "drawable/identity_tidal",
    "deezer": "drawable/identity_deezer",
}


def check_icons(manifest: str, resources: str) -> None:
    # IDs vary between builds. Resolve them from this APK's own resource table.
    names = dict(re.findall(r"^\s*resource (0x[\da-fA-F]+) (\S+)", resources, re.M))
    expected = {f"{name}_{icon}": res for name in ICONS for icon, res in ICONS.items()}
    expected.update({f"{name}_{icon}_v2": res for name in ICONS
                     for icon, res in ICONS.items() if icon != "original"})
    errors = []
    for block in re.split(r"^\s*E: activity-alias\b", manifest, flags=re.M)[1:]:
        attrs = block.split("E:", 1)[0]
        match = re.search(r'android:name\([^)]+\)="com\.zarz\.mornye\.launcher\.(\w+)"', attrs)
        if not match:
            continue
        alias = match[1]
        required = expected.pop(alias, None)
        icon = re.search(r"android:icon\([^)]+\)=@(0x[\da-fA-F]+)", attrs)
        actual = names.get(icon[1]) if icon else None
        if required is None or actual != required:
            errors.append(f"{alias}: expected {required}, found {actual}")
    if expected:
        errors.append("Missing launcher aliases: " + ", ".join(sorted(expected)))
    if errors:
        raise ValueError("\n".join(errors))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk")
    parser.add_argument("--aapt2", default="aapt2")
    args = parser.parse_args()

    def dump(kind: str, *extra: str) -> str:
        return subprocess.check_output(
            [args.aapt2, "dump", kind, args.apk, *extra], encoding="utf-8", errors="replace"
        )

    try:
        check_icons(
            dump("xmltree", "--file", "AndroidManifest.xml"),
            dump("resources"),
        )
    except ValueError as error:
        raise SystemExit(f"Incorrect launcher icons in {args.apk}\n{error}") from error
    print(f"Verified all launcher aliases in {args.apk}")


if __name__ == "__main__":
    main()
