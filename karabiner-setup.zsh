#!/bin/zsh -f
# Laptop-only Karabiner-Elements setup for Shift+F1/F2 keyboard brightness.
set -eu
here=${0:A:h}
mode=${1:---check}
case "$mode" in
  --check|--install) ;;
  *) print -u2 'Usage: ./karabiner-setup.zsh [--check|--install]'; exit 2 ;;
esac

pmset=/usr/bin/pmset
app=/Applications/Karabiner-Elements.app
bin="$app/Contents/MacOS/Karabiner-Elements"
cli="$app/Contents/Helpers/karabiner_cli"
rule_src="$here/karabiner/keyboard-brightness.json"

# Skip desktop Macs (such as Mac Studio), including those connected to a UPS.
if ! "$pmset" -g batt | /usr/bin/grep -q 'InternalBattery'; then
  print 'Skipped Karabiner-Elements on desktop Mac.'
  exit 0
fi

if [[ "$mode" == --install && ! -x "$bin" ]]; then
  if ! (( $+commands[brew] )); then
    print -u2 'Install Homebrew first before installing Karabiner-Elements.'
    exit 1
  fi
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install --cask karabiner-elements
fi

if [[ ! -x "$bin" ]]; then
  print -u2 'Check Karabiner-Elements in /Applications or run ./karabiner-setup.zsh --install.'
  exit 1
fi

if [[ -x "$cli" ]]; then
  "$cli" --lint-complex-modifications "$rule_src" >/dev/null
fi

/usr/bin/python3 - "$mode" "$rule_src" "$HOME/.config/karabiner" <<'PY'
import json
import os
import sys
import tempfile
from pathlib import Path

mode, rule_src_str, config_dir_str = sys.argv[1:4]
rule_src = Path(rule_src_str)
config_dir = Path(config_dir_str)
asset_dest = config_dir / "assets" / "complex_modifications" / rule_src.name
config_path = config_dir / "karabiner.json"

rule_doc = json.loads(rule_src.read_text(encoding="utf-8"))
expected_rules = rule_doc.get("rules", [])
if len(expected_rules) != 1 or not expected_rules[0].get("description"):
    sys.exit("Unexpected Karabiner rule source format.")
target_rule = expected_rules[0]
target_desc = target_rule["description"]


def atomic_write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(text)
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def load_config() -> dict:
    if not config_path.exists():
        return {
            "profiles": [
                {
                    "name": "Default profile",
                    "selected": True,
                    "virtual_hid_keyboard": {"keyboard_type_v2": "ansi"},
                }
            ]
        }
    return json.loads(config_path.read_text(encoding="utf-8"))


def find_selected_profile(config):
    profiles = config.get("profiles")
    if not isinstance(profiles, list) or not profiles:
        return None
    for profile in profiles:
        if isinstance(profile, dict) and profile.get("selected"):
            return profile
    return profiles[0] if isinstance(profiles[0], dict) else None


if mode == "--check":
    errors = []
    if not asset_dest.exists():
        errors.append(f"Missing {asset_dest}")
    else:
        try:
            if json.loads(asset_dest.read_text(encoding="utf-8")) != rule_doc:
                errors.append(f"Outdated {asset_dest}")
        except json.JSONDecodeError:
            errors.append(f"Invalid JSON in {asset_dest}")

    if not config_path.exists():
        errors.append(f"Missing {config_path}")
    else:
        try:
            config = json.loads(config_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            errors.append(f"Invalid JSON in {config_path}")
        else:
            profile = find_selected_profile(config)
            rules = (
                profile.get("complex_modifications", {}).get("rules", [])
                if profile
                else []
            )
            matching = [
                r for r in rules if isinstance(r, dict) and r.get("description") == target_desc
            ]
            if matching != [target_rule]:
                errors.append(
                    f"Missing or outdated keyboard brightness rule in {config_path}"
                )

    if errors:
        for err in errors:
            print(err, file=sys.stderr)
        sys.exit(1)
    sys.exit(0)

# --install: sync asset copy and merge rule into selected profile without clobbering other rules.
rule_text = json.dumps(rule_doc, indent=4) + "\n"
if not asset_dest.exists() or asset_dest.read_text(encoding="utf-8") != rule_text:
    atomic_write(asset_dest, rule_text)

config = load_config()
profiles = config.setdefault("profiles", [])
if not profiles:
    profiles.append(
        {
            "name": "Default profile",
            "selected": True,
            "virtual_hid_keyboard": {"keyboard_type_v2": "ansi"},
        }
    )
profile = find_selected_profile(config)
if profile is None:
    sys.exit(f"Could not locate a valid profile in {config_path}.")

cm = profile.setdefault("complex_modifications", {})
rules = cm.setdefault("rules", [])
new_rules = []
replaced = False
for existing in rules:
    if isinstance(existing, dict) and existing.get("description") == target_desc:
        if not replaced:
            new_rules.append(target_rule)
            replaced = True
    else:
        new_rules.append(existing)
if not replaced:
    new_rules.append(target_rule)

cm["rules"] = new_rules
atomic_write(config_path, json.dumps(config, indent=4) + "\n")
PY

print 'Verified Karabiner-Elements and Shift+F1/F2 keyboard brightness rule.'
