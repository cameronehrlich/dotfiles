#!/bin/zsh -f
# Shared desktop preferences. A check never writes or restarts apps.
set -eu
mode=${1:---check}
case "$mode" in
  --check|--install) ;;
  *) print -u2 'Usage: zsh -f macos.zsh [--check|--install]'; exit 2 ;;
esac

integer failures=0
preference() {
  local domain=$1 key=$2 kind=$3 expected=$4 actual
  local -a cmd=(/usr/bin/defaults)
  if [[ ${5:-} == host ]]; then
    cmd+=(-currentHost)
  fi
  actual=$("${cmd[@]}" read "$domain" "$key" 2>/dev/null) || actual=unset
  if [[ "$actual" != "$expected" && "$mode" == --install ]]; then
    local value=$expected
    if [[ "$kind" == bool ]]; then
      [[ "$expected" == 1 ]] && value=true || value=false
    fi
    "${cmd[@]}" write "$domain" "$key" "-$kind" "$value"
    actual=$("${cmd[@]}" read "$domain" "$key")
    print "Set $domain $key to $expected"
  fi
  if [[ "$actual" != "$expected" ]]; then
    print -u2 "Check $domain $key (expected $expected, found $actual)"
    failures=1
  fi
}

# Fastest rate and shortest initial delay on the Keyboard sliders.
preference -g ApplePressAndHoldEnabled bool 0
preference -g KeyRepeat int 2
preference -g InitialKeyRepeat int 15

for domain in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
  preference "$domain" Clicking bool 1
  preference "$domain" FirstClickThreshold int 0
  preference "$domain" SecondClickThreshold int 0
done
preference -g com.apple.mouse.tapBehavior int 1 host
for domain in com.apple.AppleMultitouchMouse com.apple.driver.AppleBluetoothMultitouch.mouse; do
  preference "$domain" MouseButtonMode string TwoButton
done

preference com.apple.finder FXPreferredViewStyle string clmv
preference com.apple.dock autohide bool 1
preference com.apple.dock tilesize int 28

# Skip desktops, including those connected to a UPS.
if /usr/bin/pmset -g batt | /usr/bin/grep -q 'InternalBattery'; then
  preference com.apple.controlcenter BatteryShowPercentage bool 1 host
fi

# Unattended remote access: check the Studio, never configure the firewall.
if [[ $mode == --check ]]; then
  model=$(/usr/sbin/system_profiler SPHardwareDataType -json |
    /usr/bin/plutil -extract SPHardwareDataType.0.machine_name raw -o - -) || model=''
  if [[ $model == 'Mac Studio' ]]; then
    fw=/usr/libexec/ApplicationFirewall/socketfilterfw
    if state=$(LC_ALL=C "$fw" --getglobalstate) &&
       block=$(LC_ALL=C "$fw" --getblockall) &&
       signed=$(LC_ALL=C "$fw" --getallowsigned) &&
       [[ $state == 'Firewall is enabled.'* && $block == *'set to disabled.' &&
          $signed == *'built-in signed software ENABLED.'* &&
          $signed == *'downloaded signed software DISABLED.'* ]]; then
      print 'Mac Studio firewall verified.'
    else
      print -u2 'Check System Settings → Network → Firewall: enable it, turn off Block all, and automatically allow built-in software only.'
      failures=1
    fi
  elif [[ -z $model ]]; then
    print -u2 'Could not identify Mac model; skipped Studio firewall check.'
  fi
fi
exit "$failures"
