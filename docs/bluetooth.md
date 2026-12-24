# Bluetooth

Headphones, keyboards, mice and speakers, from the Core. Nothing opens a
terminal, and pairing works the way a phone does: the computer shows the code
it expects and asks whether the device shows the same.

## Where it lives

- **Quick settings** (`Super+I`, or the status marks): the Bluetooth switch,
  saying what is connected ("WH-1000XM4 and 1 more"). Its arrow opens the rows
  below.
- **The Palette**: "bluetooth", "headphones", "airpods", "speaker" or "pair"
  lists, in this order, what is connected (with its battery when it reports
  one), what is paired, and what is nearby. A device's name finds it. While
  the rows are on show the computer looks for devices and the rows update.
  "forget" lists the paired ones to forget.

| Row | Enter |
|---|---|
| Connected · battery 80% | disconnects (`takumi bluetooth disconnect`) |
| Paired | connects, in the Core (`takumi bluetooth connect`) |
| Nearby | pairs, in the Core (`takumi bluetooth pair`) |
| Forget … | asks, then forgets it (`takumi bluetooth forget`) |
| Turn Bluetooth on / off | `takumi switch bluetooth on`, or `off` |

Nearby devices that only have an address, no name, are left out: they are
someone else's watch or a television across the street.

A device that connects says so in the Core, whether you asked for it or it came
back by itself: its name and, when it reports one, its battery, which is given
two and a half seconds to arrive. At 15 % it says once that it needs charging,
and again only after it has been above 20 %. BlueZ announces all of it
(`shell/Sources/Devices.qml`), so nothing is asked on a clock; what was connected
before the desktop started is no news. To see the battery all the time, keep it
in the capsule: `takumi core keep headphones` ([shell.md](shell.md#readings-you-keep)).

Paired headphones and speakers take over playback each time they connect,
including at login. The shell waits for the matching [sound output](sound.md#bluetooth-headsets)
independently of the battery notice. Disconnecting cancels that wait.

## Pairing

`takumi bluetooth pair <address>` is a conversation (`lib/core.sh`). It runs
`bluetoothctl` with an agent that can show and confirm codes, and answers for
you:

- a phone or a computer shows six digits: the Core asks **"Does Pixel 8 show
  482913?"**, Enter for yes, Esc for no
- a keyboard needs digits typed on it: the Core says **"Type 482913 on
  Keyboard K380, then press its Enter key"**
- an old device that wants a PIN gets a field ("often 0000")

Then the device is trusted, so it reconnects by itself, and connected. If it
does not connect straight away, it connects whenever it is on and nearby.

## Under it

`lib/bluetooth.sh` reads `bluetoothctl` (BlueZ): the adapter, the devices,
`info` for a device's icon and battery, and a background search
(`bluetoothctl --timeout 12 scan on`, one at a time). The state Quick
settings shows comes from `takumi switch state`. `test/bluetooth` checks the
rows and the pairing conversation against a fake `bluetoothctl`.

Bluetooth privacy is on: the installer adds `Privacy = device` under
`[General]` in BlueZ's `/etc/bluetooth/main.conf` (that file has no folder
for drop-ins). A running `bluetoothd` is not restarted for it, because that
would drop a Bluetooth keyboard or mouse in the middle of a reinstall; the
setting applies the next time `bluetoothd` starts, at the next boot at the
latest. Some controllers, such as
Xbox controllers on Bluetooth Low Energy firmware, keep a pairing only when
the computer sends its identity key, which BlueZ sends only with privacy on.
A `Privacy` line already in the file, `off` included, is a choice and stays
(`bt_with_privacy` in `lib/bluetooth.sh`, checked by `test/bluetooth`).
