"""Offline installer tests with synthetic skills, a local Git source, and fake package managers."""

import hashlib
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class WorkspaceSetup(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.env = {
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
            "HOME": str(self.home),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_ALLOW_PROTOCOL": "file",
        }
        source = self.home / "source"
        skill = source / "skills/project-workspaces"
        (skill / "agents").mkdir(parents=True)
        self.dest = self.home / ".codex/skills/project-workspaces"
        self.script = self.home / "workspaces-setup.zsh"
        self.receipt = self.home / "tools/project-workspaces/uv-receipt.toml"

        def git(*args):
            return subprocess.check_output(
                ["git", *args], cwd=source, env=self.env, text=True
            ).strip()

        git("init", "-q", "-b", "main")
        values = {"repo": source.as_uri()}
        for revision in ("previous", "current"):
            for name in ("SKILL.md", "agents/openai.yaml"):
                (skill / name).write_text(revision)
            git("add", "skills")
            git(
                "-c",
                "user.name=Test",
                "-c",
                "user.email=t@example.org",
                "commit",
                "-qm",
                revision,
            )
            digest = subprocess.check_output(
                ["shasum", "-a", "256", "SKILL.md", "agents/openai.yaml"],
                cwd=skill,
                env=self.env,
            )
            values["pin" if revision == "current" else "previous_pin"] = git(
                "rev-parse", "HEAD"
            )
            values["companion_sha" if revision == "current" else "previous_sha"] = (
                hashlib.sha256(digest).hexdigest()
            )
        script = (ROOT / self.script.name).read_text()
        for key, value in values.items():
            script, count = re.subn(
                f"^{key}=.*$", f"{key}={value}", script, flags=re.MULTILINE
            )
            self.assertEqual(count, 1)
        self.script.write_text(script)
        uv = self.home / ".local/bin/uv"
        uv.parent.mkdir(parents=True)
        uv.write_text(r"""#!/bin/zsh -f
set -eu
if [[ $2 == dir ]]; then
  if [[ $# == 3 ]]; then echo "$HOME/.local/bin"; else echo "$HOME/tools"; fi
  exit
fi
[[ $2 == install && -z ${FAIL_INSTALL:-} ]] || exit 1
tool=$HOME/tools/project-workspaces
mkdir -p "$tool/bin"
cp /usr/bin/true "$tool/bin/project"
ln -sf "$tool/bin/project" "$HOME/.local/bin/project"
arg=${@[-1]}
print -r -- "git = \"${${arg#git+}%@*}?rev=${arg##*@}\"" > "$tool/uv-receipt.toml"
if [[ -n ${EDIT:-} ]]; then echo draft > "$HOME/.codex/skills/project-workspaces/SKILL.md"; fi
""")
        uv.chmod(0o700)
        self.values = values
        self.uv = uv
        self.new_script = script
        self.old_script = script.replace(values["pin"], values["previous_pin"]).replace(
            values["companion_sha"], values["previous_sha"]
        )

    def invoke(self, mode="--install", success=True, **env):
        result = subprocess.run(
            ["/bin/zsh", "-f", self.script, mode],
            check=False,
            env=self.env | env,
            cwd=self.home,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode == 0, success, result.stderr)

    def install_previous(self):
        self.script.write_text(self.old_script)
        subprocess.run(
            [
                self.uv,
                "tool",
                "install",
                f"git+{self.values['repo']}@{self.values['previous_pin']}",
            ],
            env=self.env,
            check=True,
        )
        self.invoke()
        self.script.write_text(self.new_script)

    def mock_brew(self):
        prefix = self.home / "brew"
        remote = self.home / "tap"
        subprocess.run(["git", "init", "-q", str(remote)], env=self.env, check=True)
        subprocess.run(
            [
                "git",
                "-C",
                str(remote),
                "remote",
                "add",
                "origin",
                "https://github.com/cameronehrlich/project-workspaces.git",
            ],
            env=self.env,
            check=True,
        )
        (remote / "Formula").mkdir()
        self.formula = remote / "Formula/project-workspaces.rb"
        self.formula.write_text("reviewed")
        digest = hashlib.sha256(self.formula.read_bytes()).hexdigest()
        self.script.write_text(
            re.sub(
                "^formula_sha=.*$",
                f"formula_sha={digest}",
                self.new_script,
                flags=re.MULTILINE,
            )
        )
        brew = self.uv.with_name("brew")
        brew.write_text(r"""#!/bin/zsh -f
set -eu
prefix=$HOME/brew
case "$1" in
 --prefix) echo "$prefix" ;;
 --repository) echo "$HOME/brew-tap" ;;
 tap)
   [[ $2 == cameronehrlich/workspaces && $3 == https://github.com/cameronehrlich/project-workspaces.git ]]
   cp -R "$HOME/tap" "$HOME/brew-tap" ;;
 install|upgrade)
   if [[ $1 == upgrade ]]; then
     [[ -x $prefix/bin/project ]] || exit 1
   else
     [[ ! -e $prefix/bin/project ]] || exit 1
   fi
   [[ $2 == cameronehrlich/workspaces/project-workspaces && -z ${FAIL_INSTALL:-} ]] || exit 1
   tool=$prefix/opt/project-workspaces
   mkdir -p "$prefix/bin" "$tool/bin" "$tool/.brew" "$tool/share/project-workspaces"
   cp /usr/bin/true "$tool/bin/project"
   ln -sf "$tool/bin/project" "$prefix/bin/project"
   cp "$HOME/brew-tap/Formula/project-workspaces.rb" "$tool/.brew/"
   cp -R "$HOME/source/skills" "$tool/share/project-workspaces/"
   ;;
 *) exit 1 ;;
esac
""")
        brew.chmod(0o700)
        self.env["PATH"] = f"{prefix}/bin:" + self.env["PATH"]
        return prefix

    def test_new_install_uses_brew_even_with_uv(self):
        prefix = self.mock_brew()
        self.invoke("--check", False)
        self.assertFalse((self.home / "brew-tap").exists())
        self.invoke()
        self.assertTrue((prefix / "bin/project").exists())
        self.assertFalse(self.receipt.exists())
        self.assertEqual((self.dest / "SKILL.md").read_text(), "current")
        self.uv.unlink()
        self.invoke("--check")
        self.invoke(FAIL_INSTALL="1")
        (self.dest / "SKILL.md").write_text("custom")
        self.invoke(success=False)
        self.assertEqual((self.dest / "SKILL.md").read_text(), "custom")

    def test_reviewed_041_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v041", "v041_skill_sha")

    def test_reviewed_061_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v061", "v061_skill_sha")

    def test_reviewed_061_uv_upgrade_replaces_the_old_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v061", "v061_skill_sha")

    def test_reviewed_060_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v060", "v060_skill_sha")

    def test_reviewed_060_uv_upgrade_replaces_the_old_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v060", "v060_skill_sha")

    def test_reviewed_051_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v051", "v051_skill_sha")

    def test_reviewed_050_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v050", "v050_skill_sha")

    def test_reviewed_042_brew_upgrade_updates_the_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v042", "v041_skill_sha")

    def test_reviewed_brew_upgrade_updates_previous_skill(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v030", "v03_skill_sha")

    def test_reviewed_brew_upgrade_updates_previous_skill_040(self):
        self._test_reviewed_brew_upgrade_updates_previous_skill_from("v040", "v040_skill_sha")

    def _test_reviewed_brew_upgrade_updates_previous_skill_from(self, version, skill_key):
        prefix = self.mock_brew()
        self.invoke()
        previous = b"previous reviewed formula"
        installed = prefix / "opt/project-workspaces/.brew/project-workspaces.rb"
        installed.write_bytes(previous)
        self.script.write_text(
            re.sub(
                f"^{version}_formula_sha=.*$",
                f"{version}_formula_sha={hashlib.sha256(previous).hexdigest()}",
                self.script.read_text(),
                flags=re.MULTILINE,
            )
        )
        old_skill = prefix / "opt/project-workspaces/share/project-workspaces/skills/project-workspaces"
        for folder in (old_skill, self.dest):
            for name in ("SKILL.md", "agents/openai.yaml"):
                (folder / name).write_text("previous")
        self.script.write_text(re.sub(
            f"^{skill_key}=.*$", f"{skill_key}=" + self.values["previous_sha"],
            self.script.read_text(), flags=re.MULTILINE,
        ))
        self.invoke("--check", False)
        self.invoke(success=False, FAIL_INSTALL="1")
        self.assertEqual(installed.read_bytes(), previous)
        self.invoke()
        self.invoke("--check")
        self.assertEqual(installed.read_bytes(), self.formula.read_bytes())
        self.assertEqual((self.dest / "SKILL.md").read_text(), "current")
        self.assertEqual((old_skill / "SKILL.md").read_text(), "current")

    def test_reviewed_031_uv_upgrade_replaces_the_old_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v031", "v03_skill_sha")

    def test_reviewed_040_uv_upgrade_replaces_the_old_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v040", "v040_skill_sha")

    def _test_reviewed_031_uv_upgrade_replaces_the_old_skill_from(self, version, skill_key):
        self.install_previous()
        pin = re.search(rf"^{version}_pin=(.+)$", self.new_script, re.MULTILINE)[1]
        self.receipt.write_text(self.receipt.read_text().replace(self.values["previous_pin"], pin))
        self.script.write_text(re.sub(
            f"^{skill_key}=.*$", f"{skill_key}=" + self.values["previous_sha"],
            self.new_script.replace("previous_sha=" + self.values["previous_sha"], "previous_sha=other"),
            flags=re.MULTILINE,
        ))
        self.invoke("--check", False)
        self.invoke()
        self.invoke("--check")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "current")

    def test_reviewed_uv_upgrade_with_same_skill_needs_no_skill_source(self):
        self._upgrade_same_skill("v030")

    def test_reviewed_041_uv_upgrade_updates_the_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v041", "v041_skill_sha")

    def test_reviewed_051_uv_upgrade_updates_the_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v051", "v051_skill_sha")

    def test_reviewed_050_uv_upgrade_updates_the_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v050", "v050_skill_sha")

    def test_reviewed_042_uv_upgrade_updates_the_skill(self):
        self._test_reviewed_031_uv_upgrade_replaces_the_old_skill_from("v042", "v041_skill_sha")

    def test_retry_041_uv_upgrade_with_current_skill(self):
        self._upgrade_same_skill("v041")

    def _upgrade_same_skill(self, version):
        self.install_previous()
        self.invoke()
        old = re.search(rf"^{version}_pin=(.+)$", self.new_script, re.MULTILINE)[1]
        self.receipt.write_text(
            self.receipt.read_text().replace(self.values["pin"], old)
        )
        (self.home / "source").rename(self.home / "offline")
        self.invoke("--check", False)
        self.invoke()
        self.invoke("--check")
        self.assertIn(self.values["pin"], self.receipt.read_text())

    def test_changed_formula_never_installs(self):
        prefix = self.mock_brew()
        self.formula.write_text("local edit")
        self.invoke(success=False)
        self.assertFalse((prefix / "bin/project").exists())
        self.assertFalse(self.dest.exists())

    def test_unexpected_tap_remote_stops_before_install(self):
        prefix = self.mock_brew()
        tap = self.formula.parents[1]
        subprocess.run(
            ["git", "-C", str(tap), "remote", "set-url", "origin", "file:///other"],
            env=self.env,
            check=True,
        )
        tap.rename(self.home / "brew-tap")
        self.invoke(success=False)
        self.assertFalse((prefix / "bin/project").exists())
        self.assertFalse(self.dest.exists())

    def test_failed_brew_install_retry_and_changed_receipt(self):
        prefix = self.mock_brew()
        self.uv.unlink()
        self.invoke(success=False, FAIL_INSTALL="1")
        self.assertFalse(self.dest.exists())
        self.invoke()
        self.invoke("--check")
        installed = prefix / "opt/project-workspaces/.brew/project-workspaces.rb"
        installed.write_text("another formula")
        self.invoke("--check", False)
        self.invoke(success=False)
        self.assertEqual(installed.read_text(), "another formula")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "current")

    def test_other_command_stops_before_tap(self):
        self.mock_brew()
        self.uv.with_name("project").symlink_to("/usr/bin/true")
        self.invoke(success=False)
        self.assertFalse((self.home / "brew-tap").exists())

    def test_missing_uv_or_dangling_link_does_not_start_brew(self):
        self.mock_brew()
        self.uv.unlink()
        tools = self.home / ".local/share/uv/tools/project-workspaces"
        tools.mkdir(parents=True)
        self.invoke(success=False)
        tools.rmdir()
        self.uv.with_name("project").symlink_to(tools / "bin/project")
        self.invoke(success=False)
        self.assertFalse((self.home / "brew-tap").exists())

    def test_managed_uv_is_never_migrated(self):
        self.install_previous()
        self.mock_brew()
        self.invoke()
        self.invoke("--check")
        self.assertTrue(self.receipt.exists())
        self.assertFalse((self.home / "brew-tap").exists())

    def test_upgrade_and_repeat_without_source(self):
        self.install_previous()
        self.invoke("--check", False)
        self.invoke()
        (self.home / "source").rename(self.home / "offline")
        self.invoke("--check")
        self.invoke(FAIL_INSTALL="1")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "current")
        self.assertEqual(list(self.dest.parent.iterdir()), [self.dest])

    def test_local_edits_and_unknown_files_survive(self):
        self.install_previous()
        before = self.receipt.read_bytes()
        for name in ("SKILL.md", "agents/openai.yaml", ".draft"):
            target = self.dest / name
            target.write_text("custom")
            self.invoke(success=False)
            self.assertEqual(target.read_text(), "custom")
            self.assertEqual(self.receipt.read_bytes(), before)
            target.unlink()
            if name != ".draft":
                target.write_text("previous")
        target.symlink_to(self.receipt)
        self.invoke(success=False)
        self.assertTrue(target.is_symlink())

    def test_failed_install_and_concurrent_edit(self):
        self.install_previous()
        self.invoke(success=False, FAIL_INSTALL="1")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "previous")
        self.invoke(success=False, EDIT="1")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "draft\n")
        self.assertEqual(list(self.dest.parent.iterdir()), [self.dest])

    def test_interrupted_switch_requires_review(self):
        self.install_previous()
        stage = self.dest.parent / ".workspace-update"
        stage.mkdir()
        self.dest.rename(stage / "previous")
        self.invoke(success=False)
        self.assertFalse(self.dest.exists())
        self.assertEqual((stage / "previous/SKILL.md").read_text(), "previous")

    def test_unknown_cli_revision(self):
        self.install_previous()
        self.receipt.write_text("other")
        self.invoke(success=False)
        self.assertEqual(self.receipt.read_text(), "other")
        self.assertEqual((self.dest / "SKILL.md").read_text(), "previous")


if __name__ == "__main__":
    unittest.main()
