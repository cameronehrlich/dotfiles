"""Offline installer tests with synthetic skills, a local Git source and a fake uv."""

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
        self.invoke()
        self.script.write_text(self.new_script)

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
