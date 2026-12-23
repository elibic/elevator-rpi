# From a symptom to a cause

## 1. Fix the symptom

Get these before any theory. Take from the logs what you can, ask him only for the rest:
- What exactly happens, in his words. "Falls" can be: dark screen, frozen picture, error page, no network, restart.
- When: hour, how often, how long, since when. Always the same hour points to a scheduled job; random points to power,
  radio or memory; after N hours points to a leak.
- What brings it back: by itself, a restart, pulling the plug, joining the network again.
- One device or all? Same place, same power supply, same router? One of many = hardware or place. All = software or server.
- What changed just before: update, new router or password, moved device, new cable, power cut.

## 2. Draw the time line

Put on one line, in the device's clock and in local time: restarts (and why), network losses, service restarts, errors,
updates, his report. Check the clock itself first: a device with no battery clock starts in the past, so entries can carry
a wrong date until it syncs. Use uptime and boot ids, not only dates.

## 3. Suspects

List at most five, from the layers in D3 and the catalogue. For each one:

| Suspect | Proves it | Clears it | Result |
|---|---|---|---|

Run first the check that splits the list best, not the easiest one. Good splitters:
- Uptime. Went back to zero -> the device restarted (power, crash, scheduled). Kept growing -> network, server or one program.
- Ping to the router from the device itself. Fails -> the link. Works -> the way out, DNS, or the server.
- Does the program die, or live and do nothing? Restart counter against last useful log line.
- Does it happen with everything else unplugged, or with another supply, cable, card or board?

## 4. Reproduce

A cause you can switch on and off is proven. Try in this order: the repository's tests, the same code on this computer with
fake inputs, the owner's bench device. Never on a device in the field.
When you simulate, say what was fake. A simulation proves the code, not the device.

## 5. Close

Ask "why" once more. Then: does this cause explain **everything** in the time line? What it does not explain stays open as
its own line. Two causes together are common (weak supply and a card that got damaged by it).

## Reading a log

- Read the whole file, not only lines with "error". The line before the silence matters most.
- Look for: gaps in time, the same line repeating, a jump in dates, a restart banner, counters that go back to zero.
- Say which program wrote it, which version, which device, what period. Missing any of these, ask once.
- What the log cannot show: a power cut leaves nothing at all. Logs kept in memory vanish at restart. Silence is a finding.
- Remove keys, passwords and addresses before quoting.

## Common traps

- Green light, "active", "online": says a program runs, not that it does its job.
- A screenshot taken by the device shows what it meant to draw, not what the glass shows.
- "It worked on my desk": other supply, short cable, strong Wi-Fi, one tag, one hour.
- The fix that happened to come with a restart. Repeat the restart without the fix.
