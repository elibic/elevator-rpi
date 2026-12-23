# ESP32

## Connect without disturbing it

- Find the board by its USB **serial**, not by the COM number. Numbers move between boards.
- Opening the serial port can restart the board through DTR and RTS. Use the repository's own tool, which holds them right;
  `this-repo.md` names it. A plain serial monitor may restart it and lose the state you came to see.
- Read status first. A restart is a step that needs his yes.
- Ask what the board is powered from. USB from a computer is not the supply it has on the wall.

## Why did it restart?

The reset reason is the first question. It is kept only until the next restart.

| Reason | Usually | Next check |
|---|---|---|
| power on | plug, supply, loose cable | does it repeat when the cable is moved? another supply |
| brownout | voltage dropped under load: Wi-Fi sending, screen light, reader | measure at the board during load, not idle |
| panic | a crash. The lines `Guru Meditation` and `Backtrace` | decode with the ELF of **that exact version**, not a new build |
| task / interrupt watchdog | one task held the processor or waited forever | which task; what it waited for |
| software | our own code asked for it: update, settings, memory guard | find who called it |
| deep sleep / external | wiring on the EN pin | |

Regular restarts every few minutes with "software" as the reason: look for a memory guard, and then for the leak behind it.

## Memory

Watch free heap, **largest free block** and the lowest ever, over time. Falling steadily = leak. Enough free but a small
largest block = broken into pieces; TLS needs large blocks. Internal memory and PSRAM are separate: a lot of the second does
not help the first. Many received and unread network buffers point to a reader stuck on a half-open connection.

## Network

- 2.4 GHz only on most of these boards. A network that is only on 5 GHz does not exist for it.
- Disconnect reasons: 2, 15, 202 and 204 usually password or handshake; 200 signal lost; 201 network not found.
- Scans share one state in the Arduino library: two screens that scan at once can erase each other's result.
- Certificates need a right clock. Wrong time looks like "server refuses".
- A connection that opens and then goes silent hangs a read that has no time limit.
- Retries need growing waits. A storm of retries hides the first fault.

## Sensors and wires

Work from the wire inwards: supply at the sensor, common ground, RX and TX crossed, the right level (3.3 V), speed.
- **Zero bytes** received = wire, supply or enable pin. Not the protocol.
- Our own bytes coming back = loopback. It is not an answer.
- Bytes that make no sense = speed or ground.
- Works alone but not in place = length, noise, metal nearby, two tags in the field.

## Update over the air

Check: the version it runs, from which slot, whether the new image was **confirmed** or will roll back, the size and hash
that the server gives against the file, enough free memory during the download, and that it is the image of **this** board.
Pull the plug in the middle only on a bench board and only on his yes.

## What code alone can and cannot tell

Tests on the computer prove logic. They do not prove timing, memory, radio, voltage or the panel. Say so.
