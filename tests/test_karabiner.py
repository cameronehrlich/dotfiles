"""Offline tests for laptop-only Karabiner-Elements setup."""

import json
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class KarabinerSetupTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.home = self.root / "home"
        self.home.mkdir()
        self.bin_dir = self.root / "bin"
        self.bin_dir.mkdir()
        self.app_dir = self.root / "Applications" / "Karabiner-Elements.app"
        self.brew_log = self.root / "brew.log"

        self.pmset = self.bin_dir / "pmset"
        self._set_battery(True)

        self.brew = self.bin_dir / "brew"
        self.brew.write_text(
            f"""#!/bin/zsh -f
set -eu
print -r -- "$*" >> {str(self.brew_log)!r}
if [[ "$*" == "install --cask karabiner-elements" ]]; then
  mkdir -p {str(self.app_dir / "Contents/MacOS")!r}
  cat <<'APP' > {str(self.app_dir / "Contents/MacOS/Karabiner-Elements")!r}
#!/bin/sh
exit 0
APP
  chmod +x {str(self.app_dir / "Contents/MacOS/Karabiner-Elements")!r}
  exit 0
fi
exit 1
""",
            encoding="utf-8",
        )
        self.brew.chmod(0o755)

        repo_copy = self.root / "dotfiles"
        (repo_copy / "karabiner").mkdir(parents=True)
        (repo_copy / "karabiner/keyboard-brightness.json").write_text(
            (ROOT / "karabiner/keyboard-brightness.json").read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        script = (ROOT / "karabiner-setup.zsh").read_text(encoding="utf-8")
        script, n1 = re.subn(
            r"^pmset=.*$", f"pmset={self.pmset}", script, flags=re.MULTILINE
        )
        script, n2 = re.subn(
            r"^app=.*$", f"app={self.app_dir}", script, flags=re.MULTILINE
        )
        self.assertEqual((n1, n2), (1, 1))
        self.script = repo_copy / "karabiner-setup.zsh"
        self.script.write_text(script, encoding="utf-8")
        self.script.chmod(0o755)

        self.env = {
            "PATH": f"{self.bin_dir}:/usr/bin:/bin:/usr/sbin:/sbin",
            "HOME": str(self.home),
        }

    def _set_battery(self, has_battery: bool):
        if has_battery:
            output = "Now drawing from 'Battery Power'\n -InternalBattery-0\t95%; discharging"
        else:
            output = "Now drawing from 'AC Power'"
        self.pmset.write_text(f"#!/bin/sh\nprintf '%s\\n' {output!r}\n", encoding="utf-8")
        self.pmset.chmod(0o755)

    def run_script(self, *args):
        return subprocess.run(
            ["/bin/zsh", "-f", str(self.script), *args],
            env=self.env,
            text=True,
            capture_output=True,
        )

    def test_desktop_skips_check_and_install(self):
        self._set_battery(False)
        for flag in ("--check", "--install"):
            res = self.run_script(flag)
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("Skipped Karabiner-Elements", res.stdout)
        self.assertFalse(self.brew_log.exists())
        self.assertFalse((self.home / ".config/karabiner").exists())

    def test_laptop_install_and_check(self):
        before = self.run_script("--check")
        self.assertNotEqual(before.returncode, 0)

        install = self.run_script("--install")
        self.assertEqual(install.returncode, 0, install.stderr)
        self.assertEqual(
            self.brew_log.read_text(encoding="utf-8").strip(),
            "install --cask karabiner-elements",
        )

        config = json.loads(
            (self.home / ".config/karabiner/karabiner.json").read_text(encoding="utf-8")
        )
        rules = config["profiles"][0]["complex_modifications"]["rules"]
        self.assertEqual(len(rules), 1)
        self.assertIn("Shift+F1/F2", rules[0]["description"])

        after = self.run_script("--check")
        self.assertEqual(after.returncode, 0, after.stderr)

    def test_preserves_existing_app_and_other_rules_and_profiles(self):
        app_bin = self.app_dir / "Contents/MacOS/Karabiner-Elements"
        app_bin.parent.mkdir(parents=True)
        app_bin.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        app_bin.chmod(0o755)

        config_path = self.home / ".config/karabiner/karabiner.json"
        config_path.parent.mkdir(parents=True)
        config_path.write_text(
            json.dumps(
                {
                    "profiles": [
                        {"name": "Unused", "selected": False},
                        {
                            "name": "Custom",
                            "selected": True,
                            "complex_modifications": {
                                "rules": [
                                    {"description": "Keep me", "manipulators": []}
                                ]
                            },
                        },
                    ]
                }
            ),
            encoding="utf-8",
        )

        for _ in range(2):
            res = self.run_script("--install")
            self.assertEqual(res.returncode, 0, res.stderr)

        self.assertFalse(self.brew_log.exists())
        config = json.loads(config_path.read_text(encoding="utf-8"))
        self.assertEqual([p["name"] for p in config["profiles"]], ["Unused", "Custom"])
        rules = config["profiles"][1]["complex_modifications"]["rules"]
        self.assertEqual(len(rules), 2)
        self.assertEqual(rules[0]["description"], "Keep me")
        self.assertIn("Shift+F1/F2", rules[1]["description"])

        check = self.run_script("--check")
        self.assertEqual(check.returncode, 0, check.stderr)


if __name__ == "__main__":
    unittest.main()
