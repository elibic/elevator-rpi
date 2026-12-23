#!/usr/bin/env bash
# Read-only collection from a Raspberry Pi. Changes nothing: no file written, no service touched, no Wi-Fi scan asked for.
# usage:  tr -d '\r' < collect_rpi.sh | ssh user@device 'bash -s' > collect-1.txt 2>&1
# Works without sudo; with password-less sudo it also reads the kernel and system logs.
set -u
export LC_ALL=C
FLAGS=()
flag() { FLAGS+=("$*"); }
sec() { printf '\n== %s\n' "$*"; }
T() { timeout "${TMO:-8}" "$@" 2>&1; }
S=""; sudo -n true 2>/dev/null && S="sudo -n"
R() { timeout "${TMO:-10}" $S "$@" 2>/dev/null; }
have() { command -v "$1" >/dev/null 2>&1; }
# Secrets never leave the device, whatever a log line holds.
redact() {
  sed -E \
    -e 's/(AIza)[0-9A-Za-z_-]{10,}/\1***/g' \
    -e 's/gh[pousr]_[0-9A-Za-z]{10,}|github_pat_[0-9A-Za-z_]{10,}/***token***/g' \
    -e 's/eyJ[0-9A-Za-z_-]{8,}\.[0-9A-Za-z_.-]+/***jwt***/g' \
    -e 's#(https?://)[^/@ ]+:[^/@ ]+@#\1***@#g' \
    -e 's/((pass(word|wd)?|psk|secret(_?key)?|token|api_?key|auth|key)["'"'"']?[[:space:]]*[=:][[:space:]]*)("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:],;&}]+)/\1***/Ig'
}

main() {
echo "device-qa collect_rpi 1   $(date -Is 2>/dev/null)   root reads: $([ -n "$S" ] || [ "$(id -u)" = 0 ] && echo yes || echo "NO (no password-less sudo)")"

sec "WHO"
echo "model:   $(cat /proc/device-tree/model 2>/dev/null | tr -d '\0')"
echo "system:  $(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-?}")  kernel $(uname -r) $(uname -m)"
echo "uptime:  $(uptime -p 2>/dev/null)  since $(uptime -s 2>/dev/null)   load $(cut -d' ' -f1-3 /proc/loadavg)"
echo "boot id: $(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
UP=$(cut -d. -f1 /proc/uptime 2>/dev/null || echo 0)
[ "${UP:-0}" -lt 900 ] && flag "restarted less than 15 minutes ago: evidence kept in memory from before is gone"

sec "ACCESS"
MYIP=$(echo "${SSH_CONNECTION:-}" | awk '{print $3}')
SIF=""
[ -n "$MYIP" ] && SIF=$(ip -o addr show 2>/dev/null | awk -v ip="$MYIP" '{split($4,a,"/"); if (a[1]==ip) {print $2; exit}}')
echo "ssh comes in over: ${SIF:-unknown}"
case "$SIF" in wl*) flag "SSH runs over the Wi-Fi ($SIF): a Wi-Fi test will cut it";; esac
echo "wired socket: $(ls /sys/class/net 2>/dev/null | grep -E '^(eth|en|usb)' | tr '\n' ' ' | grep . || echo none)"

sec "POWER AND HEAT"
if have vcgencmd; then
  TH=$(T vcgencmd get_throttled | sed 's/.*=//'); echo "throttled: $TH   $(T vcgencmd measure_temp)   $(T vcgencmd measure_volts core)"
  V=$((TH)) 2>/dev/null || V=0
  [ $((V & 1)) -ne 0 ] && flag "POWER: low voltage right now"
  [ $((V & 65536)) -ne 0 ] && flag "POWER: low voltage happened since this start (get_throttled bit 16)"
  [ $((V & 4)) -ne 0 ] && flag "throttled right now"
  [ $((V & 524288)) -ne 0 ] && flag "HEAT: soft heat limit reached since this start"
else echo "vcgencmd not here"; fi
[ -r /sys/class/thermal/thermal_zone0/temp ] && echo "cpu: $(( $(cat /sys/class/thermal/thermal_zone0/temp) / 1000 )) C"

DM=$(R dmesg --ctime || true); [ -n "$DM" ] || DM=$(T dmesg --ctime || true)
echo "$DM" | grep -iE 'under-?voltage|voltage normal' | tail -n 8

sec "CARD AND DISK"
findmnt -no SOURCE,FSTYPE,OPTIONS / 2>/dev/null | sed 's/^/root: /' | cut -c1-200
CMD=$(cat /proc/cmdline 2>/dev/null)
LOCK=no; { echo "$CMD" | grep -qE 'boot=overlay|overlayroot=tmpfs' || findmnt -no FSTYPE / 2>/dev/null | grep -q overlay; } && LOCK=yes
echo "locked card (root in memory): $LOCK"
[ "$LOCK" = no ] && findmnt -no OPTIONS / 2>/dev/null | grep -qE '(^|,)ro(,|$)' && flag "CARD: root is read-only but not by the lock: the system may have closed it after an error"
for b in /boot/firmware /boot; do mountpoint -q $b 2>/dev/null && { echo "boot: $(findmnt -no SOURCE,FSTYPE,OPTIONS $b | cut -c1-160)"; break; }; done
df -h / /boot/firmware 2>/dev/null | sort -u
df -P / 2>/dev/null | awk 'NR==2 && $5+0>=90{exit 1}' || flag "DISK: root is 90% full or more"
CE=$(echo "$DM" | grep -iE 'mmc[0-9].*(error|timeout|fail)|I/O error|EXT4-fs (error|warning)|FAT-fs.*(error|not properly)|Remounting filesystem read-only' | tail -n 12)
echo "card lines: ${CE:-none in the kernel log of this start}"
[ -n "$CE" ] && flag "CARD: kernel reports storage errors or an unclean boot partition"

sec "MEMORY"
free -m 2>/dev/null; swapon --show 2>/dev/null || true
SW=$(awk '/^SwapTotal/{print $2}' /proc/meminfo); MT=$(awk '/^MemTotal/{print $2}' /proc/meminfo)
[ "${SW:-0}" -eq 0 ] && [ "${MT:-0}" -lt 1100000 ] && flag "MEMORY: small board with no swap"
echo "$DM" | grep -iE 'out of memory|oom-kill|Killed process' | tail -n 6 | grep . && flag "MEMORY: the system killed a program (see above)"
ps -eo pid,rss,etimes,comm --sort=-rss 2>/dev/null | head -n 8

sec "START"
FU=$(T systemctl --failed --no-legend --plain | awk '{print $1}' | tr '\n' ' '); echo "failed services: ${FU:-none}"
[ -n "$FU" ] && flag "SERVICES failed: $FU"
J0=$(R journalctl -b --no-pager -o short-iso 2>/dev/null | head -n 4000)
OC=$(echo "$J0" | grep -iE 'ordering cycle|deleted to break|Dependency failed' | tail -n 8); echo "${OC:-no order circle seen}"
[ -n "$OC" ] && flag "START: systemd broke an order circle or a dependency failed"
echo "kept starts in the journal: $(R journalctl --list-boots --no-pager | wc -l)"
echo "journal kept on card: $([ -d /var/log/journal ] && [ "$LOCK" = no ] && echo yes || echo "no - it is lost at restart")"
last -x -n 8 reboot shutdown 2>/dev/null | head -n 8

sec "CLOCK"
T timedatectl show -p Timezone -p NTPSynchronized -p TimeUSec
[ "$(T timedatectl show -p NTPSynchronized --value)" = yes ] || flag "CLOCK: not synchronized"
ls /dev/rtc* 2>/dev/null || echo "no battery clock"
echo "$J0" | grep -iE 'time (has been|jumped)|clock (change|jump)|System time' | tail -n 4
T systemctl list-timers --no-pager --all | head -n 14

sec "NETWORK"
ip -br addr 2>/dev/null; ip route 2>/dev/null
if have nmcli; then
  T nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev status
  echo "saved networks (name | type | auto | priority | last used):"
  T nmcli -f NAME,TYPE,AUTOCONNECT,AUTOCONNECT-PRIORITY,TIMESTAMP-REAL con show | grep -iE 'NAME|wifi|wireless'
  NW=$(T nmcli -t -f TYPE con show | grep -c wireless); [ "${NW:-0}" -gt 2 ] && flag "WIFI: $NW saved networks; dead ones cost time at every join"
fi
IWB=$(command -v iw || ls /usr/sbin/iw /sbin/iw 2>/dev/null | head -1)
WL=$(ls /sys/class/net 2>/dev/null | grep -m1 '^wl')
if [ -n "$WL" ] && [ -n "$IWB" ]; then
  LK=$(T "$IWB" dev "$WL" link); echo "$LK"
  T "$IWB" dev "$WL" info | grep -E 'type|channel|addr'
  SIG=$(echo "$LK" | awk '/signal/{print $2}'); [ -n "$SIG" ] && [ "$SIG" -lt -70 ] && flag "WIFI: weak signal ($SIG dBm)"
  PS=$(T "$IWB" dev "$WL" get power_save); echo "$PS"
  echo "$PS" | grep -qi ': on' && flag "WIFI: power saving is on (a known source of delays and drops; needs a comparison to prove)"
  RG=$(T "$IWB" reg get | grep -m1 country); echo "region: $RG"; echo "$RG" | grep -q 'country 00' && flag "WIFI: no country set"
  T "$IWB" dev "$WL" station dump | grep -E 'signal|tx failed|tx retries|beacon loss|connected time' | head
fi
(command -v rfkill >/dev/null && T rfkill list) || for f in /sys/class/rfkill/*/soft; do [ -r "$f" ] && echo "$f $(cat "$f")"; done
GW=$(ip -4 route show default 2>/dev/null | awk '{print $3; exit}')
[ -n "$GW" ] && { P=$(TMO=15 T ping -c 10 -i 0.3 -W 2 "$GW" | tail -n 2); echo "router: $P"; echo "$P" | grep -qE '(^|[ ,])0% packet loss' || flag "NETWORK: lost packets on the way to the router"; }
getent hosts debian.org >/dev/null 2>&1 && echo "dns: ok" || { echo "dns: FAILED"; flag "NETWORK: names do not resolve"; }
have curl && echo "outside: $(TMO=12 T curl -sS -o /dev/null -w 'http %{http_code} in %{time_total}s' https://www.google.com/generate_204)"

sec "WI-FI LOG OF THIS START (last 60 lines that matter)"
R journalctl -b --no-pager -o short-iso -u NetworkManager -u wpa_supplicant | grep -iE 'disconnect|reason|supplicant|activation|deauth|assoc|4way|handshake|no secrets|carrier|state change' | tail -n 60
echo "$DM" | grep -iE 'brcmf|wlan0|cfg80211' | tail -n 15
echo "$DM" | grep -qiE 'brcmf.*(error|fail|timed? ?out|crash|halt)' && flag "WIFI: the radio driver reports errors in the kernel log"

sec "PROGRAMS THAT KEEP RESTARTING"
while IFS='|' read -r u n st; do
  [ "${n:-0}" -gt 0 ] 2>/dev/null && { echo "$u  restarts=$n  $st"; flag "SERVICE $u restarted $n times"; }
done < <(TMO=25 T systemctl show '*.service' -p Id -p NRestarts -p SubState | awk -F= '/^Id=/{i=$2} /^NRestarts=/{n=$2} /^SubState=/{s=$2} /^$/{if(i!="")print i"|"n"|"s; i="";n="";s=""} END{if(i!="")print i"|"n"|"s}')

sec "LAST ERRORS OF THIS START"
R journalctl -b -p err --no-pager -o short-iso | tail -n 40
}

main > >(redact) 2>&1
wait 2>/dev/null; sleep 0.3
{ printf '\n== FLAGS (leads, not verdicts)\n'
  if [ ${#FLAGS[@]} -eq 0 ]; then echo "none"; else printf -- '- %s\n' "${FLAGS[@]}"; fi
  echo "== END"; } | redact
