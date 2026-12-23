#!/usr/bin/env bash
# Read-only collection of what belongs to the elevator controller only. Run after collect_rpi.sh, the same way:
#   tr -d '\r' < collect_elevator.sh | ssh user@device 'bash -s' > collect-elevator-1.txt 2>&1
# Changes nothing. Of the settings file it prints names of keys and set/empty, never a secret and no tag number.
set -u
export LC_ALL=C
FLAGS=(); flag() { FLAGS+=("$*"); }
sec() { printf '\n== %s\n' "$*"; }
S=""; [ "$(id -u)" = 0 ] || { sudo -n true 2>/dev/null && S="sudo -n"; }
R() { timeout "${TMO:-10}" $S "$@" 2>/dev/null; }
red() { sed -E 's/(AIza)[0-9A-Za-z_-]{10,}/\1***/g; s#(https?://)[^/@ ]+:[^/@ ]+@#\1***@#g; s/((password|secret|token|_key)["'"'"']?[[:space:]]*[=:][[:space:]]*)[^[:space:],}]+/\1***/Ig'; }
P=$(systemctl show -p WorkingDirectory --value rfid-tracker 2>/dev/null)
[ -n "$P" ] && [ -d "$P" ] || for d in "$HOME/elevator-RFID" "$HOME/elevator-rpi" /home/*/elevator-RFID /home/*/elevator-rpi; do [ -f "$d/elevator_tracker_rfid.py" ] && { P=$d; break; }; done
[ -n "$P" ] && [ -d "$P" ] || { echo "not an elevator controller: project folder not found"; exit 1; }

sec "VERSION"
echo "folder: $P   version: $(cat "$P/VERSION" 2>/dev/null)   code: $(R git -c safe.directory='*' -C "$P" log -1 --format='%h %cs')"
G=$(R git -c safe.directory='*' -C "$P" status --porcelain --untracked-files=no | head -5); [ -n "$G" ] && { echo "$G"; flag "files changed by hand on the device: an update may stop on them"; }
OWN=$(stat -c %U "$P"); OG=$(stat -c %U "$P/.git" 2>/dev/null); OC=$(stat -c %U "$P/rfid_config.json" 2>/dev/null); echo "belongs to: folder=$OWN .git=$OG settings=$OC"
{ [ "$OG" = root ] || [ "$OC" = root ] || [ "$OWN" = root ]; } && flag "FILES belong to root: updates and services break on it"

sec "SERVICES"
for u in rfid-tracker shabbat-detector fleet-agent elevator-config-web fix_cp210x; do
  A=$(systemctl is-active $u 2>/dev/null | head -1); E=$(systemctl is-enabled $u 2>/dev/null | head -1)
  printf '  %-22s enabled=%-10s active=%-12s restarts=%-5s user=%-6s since=%s\n' $u "$E" "$A" "$(systemctl show -p NRestarts --value $u 2>/dev/null)" "$(systemctl show -p User --value $u 2>/dev/null)" "$(systemctl show -p ActiveEnterTimestamp --value $u 2>/dev/null)"
  [ "$E" = enabled ] && [ "$A" = inactive ] && [ "$(systemctl show -p InactiveExitTimestampMonotonic --value $u 2>/dev/null)" = 0 ] && flag "SERVICE $u is enabled and NEVER started since the power came: an order circle at start"
  case $u in rfid-tracker|shabbat-detector) [ "$(systemctl show -p User --value $u 2>/dev/null)" = root ] && flag "SERVICE $u runs as root";; esac
  case "$A" in activating|failed) flag "SERVICE $u is $A";; esac
done
grep -ls '^After=.*multi-user.target' /etc/systemd/system/*.service 2>/dev/null | while read -r f; do grep -q '^WantedBy=multi-user.target' "$f" && echo "  order circle in: $f"; done

sec "SETTINGS (names only)"
R python3 - "$P/rfid_config.json" <<'PY' || { echo "cannot read rfid_config.json"; flag "SETTINGS: rfid_config.json missing or not valid"; }
import json,sys
c=json.load(open(sys.argv[1])); s=c.get('settings',{})
show={'SERIAL_PORT','BAUDRATE','CONFIRMATION_SAMPLES','RF_POWER','TIME_PER_FLOOR','TIME_PASS_FLOOR','REDUCE_SD_WEAR','FLEET_ENABLED','LOG_BACKUP_ENABLED','DASHBOARD_AUTOSTART'}
t=c.get('tags',{}); fl={}
for f in t.values(): fl[str(f)]=fl.get(str(f),0)+1
print('  tags:',len(t),' floors:',len(fl),' tags per floor:',sorted(set(fl.values())))
for k in sorted(s):
    if k.startswith('_'): continue
    print('  %s=%s'%(k,s[k] if k in show else ('set' if s[k] not in ('',None) else 'empty')))
PY

sec "READER AND CABLE"
SP=$(R python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["settings"].get("SERIAL_PORT",""))' "$P/rfid_config.json"); echo "port in settings: ${SP:-?}   there: $([ -n "$SP" ] && [ -e "$SP" ] && echo yes || echo NO)"
[ -n "$SP" ] && [ ! -e "$SP" ] && flag "READER: the port in the settings does not exist: cable, adapter or its number changed"
ls -l /dev/ttyUSB* /dev/ttyACM* /dev/serial/by-id/ 2>/dev/null; (command -v lsusb >/dev/null && lsusb)
US=$(R dmesg --ctime | grep -iE 'cp210|ch34|ftdi|ttyUSB|usb [0-9-]+: (USB disconnect|device descriptor)|over-current' | tail -n 15); echo "$US"
echo "$US" | grep -qiE 'disconnect|descriptor|over-current' && flag "READER: the USB adapter disconnected since start"

sec "TRACKER, last lines"
L="$P/logs"; ls -la "$L" 2>/dev/null | tail -n +2
[ -f "$L/rfid_tracker.log" ] && { M=$(( ( $(date +%s) - $(stat -c %Y "$L/rfid_tracker.log") ) / 60 )); echo "last write: $M minutes ago"; [ $M -gt 720 ] && flag "TRACKER: wrote nothing for more than 12 hours"; }
find "$L" -size +90M 2>/dev/null | grep -q . && flag "LOG over 90 MB: a tag that jumps, and the backup may fail"
tail -n 40 "$L/rfid_tracker.log" 2>/dev/null | red
sec "DETECTOR, last lines"
tail -n 40 "$L/shabbat_detector.log" 2>/dev/null | red
grep -h "Traceback" -A 12 "$L/shabbat_detector.log" "$L/rfid_tracker.log" 2>/dev/null | tail -n 30 | red
R journalctl -b --no-pager -u rfid-tracker -u shabbat-detector -u fleet-agent | grep -E 'Traceback|Error|error' | tail -n 20 | red
R journalctl -b --no-pager -u rfid-tracker -u shabbat-detector | grep -q 'Traceback' && flag "a program crashed in this start, see the lines above"
sec "KEPT STATE"
ls -la /var/lib/shabbat_detector 2>/dev/null
printf '\n== FLAGS (leads, not verdicts)\n'; [ ${#FLAGS[@]} -eq 0 ] && echo none || printf -- '- %s\n' "${FLAGS[@]}"
echo "== END"
