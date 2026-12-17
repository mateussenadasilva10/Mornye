"""Regression tests for the launcher resources in aapt2 build-tools 37 dumps."""

import unittest

from check_launcher_icons import check_icons


class LauncherIconsTest(unittest.TestCase):
    def setUp(self):
        ids = {"original": "0x7f0e0000", "spotify": "0x7f080183",
               "tidal": "0x7f080184", "deezer": "0x7f080182"}
        self.resources = """
            resource 0x7f080182 drawable/identity_deezer
            resource 0x7f080183 drawable/identity_spotify
            resource 0x7f080184 drawable/identity_tidal
            resource 0x7f0e0000 mipmap/ic_launcher
        """
        self.aliases = []
        for name in ids:
            for icon, resource in ids.items():
                suffixes = ("",) if icon == "original" else ("", "_v2")
                for suffix in suffixes:
                    self.aliases.append(f"""
                    E: activity-alias (line=245)
                      A: http://schemas.android.com/apk/res/android:icon(0x01010002)=@{resource}
                      A: http://schemas.android.com/apk/res/android:name(0x01010003)="com.zarz.mornye.launcher.{name}_{icon}{suffix}"
                      E: intent-filter
                    """)

    def test_all_pairs(self):
        check_icons("".join(self.aliases), self.resources)

    def test_generator_replaced_icons_but_kept_all_resources(self):
        manifest = "".join(self.aliases)
        for icon in ("0x7f080182", "0x7f080183", "0x7f080184"):
            manifest = manifest.replace(icon, "0x7f0e0000")
        with self.assertRaisesRegex(ValueError, "original_spotify"):
            check_icons(manifest, self.resources)

    def test_wrong_icon_on_one_pair(self):
        with self.assertRaisesRegex(ValueError, "tidal_deezer"):
            aliases = [
                s.replace("0x7f080182", "0x7f080183") if "launcher.tidal_deezer" in s else s
                for s in self.aliases
            ]
            check_icons("".join(aliases), self.resources)

    def test_missing_alias(self):
        with self.assertRaisesRegex(ValueError, "Missing launcher aliases"):
            check_icons("".join(self.aliases[1:]), self.resources)

    def test_missing_new_component(self):
        legacy = [alias for alias in self.aliases if '_v2"' not in alias]
        with self.assertRaisesRegex(ValueError, "tidal_tidal_v2"):
            check_icons("".join(legacy), self.resources)


if __name__ == "__main__":
    unittest.main()
