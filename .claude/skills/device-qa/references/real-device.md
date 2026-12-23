# A real device

Run this from a session on the owner's own computer, on the same network as the device.

## 1. Before you connect

One message, all together, only what is missing: how do I reach it (name or address, user), which device is it (sticker or
the number on its screen), what is on its screen now. Never ask for a password. If the key login is not set up, tell him
the one command that sets it (`ssh-copy-id`, or on Windows `type %USERPROFILE%\.ssh\id_ed25519.pub | ssh USER@HOST "cat >> ~/.ssh/authorized_keys"`);
he runs it and types the password there himself.

```bash
H=user@device
ssh -o BatchMode=yes -o ConnectTimeout=8 $H 'hostname; cat /proc/device-tree/model; echo; uptime -p'
```

`Permission denied` = no key. `timed out` = other network, or the device is off. Name not found = use the address.
Check it is the device he meant, not its neighbour, before going on.

## 2. Collect, read only

Scripts go through a pipe, so nothing is copied to the device. `tr` removes Windows line endings.

```bash
OUT=$(mktemp -d)/device-qa; mkdir -p "$OUT"
D=.claude/skills/device-qa/scripts
tr -d '\r' < $D/collect_rpi.sh | ssh -o BatchMode=yes $H 'bash -s' > "$OUT/collect-1.txt" 2>&1
```

If `this-repo.md` names another collector, run it the same way. Read `== FLAGS` first, then the rest. A flag is a lead, not
a verdict. Keep the file: it is the "before" picture for every later step.

## 3. How does SSH get in?

The collector prints `ssh comes in over:`. If it is the Wi-Fi you are about to test, the connection will die in the middle.
A cable is better when the board has a socket. When it has none, that is normal, and the test runs like this:

1. **On the device, not through SSH.** The test is started as its own system job, detached. SSH may die; the job goes on.
2. **It writes to a place that survives a restart**, line by line, flushed.
3. **The way back is armed first**, as a second, separate job on a timer. It returns the known network even when the test
   itself got stuck. Last step of the way back: a restart.
4. **Rehearse before the first drop.** The rehearsal proves, without dropping anything: the network can be rebuilt from what
   was kept, the timer really fires, the log is really written, and a restart alone also returns to the network. One item
   that fails = no drop. Tell him what is missing.
5. **Short drop first**, then the long one.
6. Tell him before each drop: what he will see, how long, and what to do by hand if it is not back.
7. **Wait, reconnect, read the log.** Do not guess in between:

```bash
for i in $(seq 1 90); do ssh -o BatchMode=yes -o ConnectTimeout=5 $H true 2>/dev/null && { echo back after $((i*10))s; break; }; sleep 10; done
```

The address can change after a new join. Not found? The name, then the router's list, then the fleet dashboard, by the
hardware address you wrote down in step 2.

`this-repo.md` says whether there is a ready test for this. If there is none, do not improvise a drop on a device whose only
door is Wi-Fi. Stay with what can be read, and say what is missing.

## 4. When his hands are needed

Scanning, pulling a plug, moving a cable: one instruction at a time, in Hebrew, with what he should see. Say "now", ask him
to write when it happened, and note the time. Match his times with the device's log.

## 5. If it does not come back

Wait the longest time that was promised, a restart included, plus five minutes. Then, in this order:
1. Pull the plug, count to ten, plug in, wait four minutes.
2. What is on the screen? Its picture tells the layer: dark, rainbow square, text, picture without network.
3. The way in that the device offers when it has no network (`this-repo.md`).
4. The card in the computer: the boot partition opens on Windows, and settings and logs can be read there.
Do not send him to burn the card again. That deletes the evidence, and it is his decision.

## 6. Leave it as it was

Collect again, compare with the first file, remove what the test left (ask first if it is evidence), and list in the report
every change that was made and undone.

## ESP32 over USB

Same order: identify by USB serial, read status, collect, and only then anything else. Tools and commands are in
`this-repo.md`; `esp.md` says what restarts a board by accident.
