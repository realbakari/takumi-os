# takumi doctor

"Something is wrong" is a sentence people type. `takumi doctor` (the Palette
row "Check this computer", found by "doctor", "fix", "broken", "slow",
"something is wrong") checks what usually is, fixes what is safe to fix, and
says what it did in one sentence. In the Core it is a conversation: one note
per check while it works, then the sentence; at a terminal it prints the same
lines.

![Something is wrong](screens/doctor.jpg)

| Check | Fine | Fixed by itself | Said to you |
|---|---|---|---|
| Internet | "Online" | Wi-Fi left off is switched on | a sign-in page in the way, a network that does not answer, no network |
| Sound | "Sound works" | a stopped sound service is restarted | no output at all, sound muted |
| Space | "50 GB free" | under 5 GB: old downloaded packages are removed (asks for the password in the Core) | still under 5 GB: "Free up space" ([updates.md](updates.md)) |
| Updates | "Updated 3 days ago" | | more than 30 days: "update" brings it up to date |
| Services | "Every service is running" | | the ones that stopped, by name; then the ones that keep starting again (ten restarts or more: a service that fails at once and restarts is never "failed"), by name |
| Phone | | | paired, but KDE Connect is not in this system (a room older than the pairing, or KDE Connect removed): "takumi phone pair" puts it back, "takumi phone forget" stops using it |
| Settings files | | | an update left another version beside one (`.pacnew`, `.pacsave`): which one, and `pacdiff` to compare. pam's `faillock.conf`, which Takumi changes itself, is merged for you ([security.md](security.md)) |
| Clock | "The clock is right" | set to follow the network (asks for the password) | |
| Battery | "The battery holds 80% of what it did when new" (each one, "The first battery…", when there are two) | | under 70%: it lasts less and can be replaced |
| This computer | "Takumi's fixes for this computer are in place, and no firmware is missing" | | fixes this room lacks ("update" sets them up), firmware the kernel looked for ([hardware.md](hardware.md)) |
| Secure Boot (only when it is on, or was set up here) | "Secure Boot is on: each system starts as one image signed with this computer's own key"; the modules built on this computer by name, signed or not, and that the kernel loads them | | set up here but off in the firmware; a kernel that loads only modules signed with its own key, so the ones built here do not load ([security.md](security.md#secure-boot)) |

The sentence is "All fine: …", "Fixed 1; the rest is fine", "1 needs you:" or "2 need you:"
and the first of them. The report is kept in `~/.local/state/takumi/doctor.txt`
(one line per check: ok, fixed or needs), and the Palette's "Last check" row
opens it.

## In Computer Health

[Computer Health](health.md) is the same check as a picture: every part of the
computer with its state in words and its numbers. When something there needs
you, its one prominent action, **Fix what’s safe**, runs `takumi doctor` in
the window as a conversation, listing each note as a step and ending on the
same sentence; a password it needs is asked by the Core. The window reads
every part again when it ends. `takumi doctor`'s thresholds are Computer
Health's too: under 5 GB free, more than 30 days without an update and a
battery under 70% of new all wait on you in both.

## Restarting one thing

When one thing stops working, a row restarts just that, in the Core, and
says what it did in one sentence. "fix" or "restart" lists all five; "no
sound", "wifi not working", "bluetooth not working" or "touchpad stuck" finds
the one.

| Row | What happens | Said |
|---|---|---|
| Restart Wi-Fi | the wireless card's driver module, found through `/sys/class/net/<card>/device/driver/module`, is unloaded and loaded again with the modules that hold it (iwlmvm on iwlwifi) through `modprobe`, then `nmcli radio wifi on`; a driver built into the kernel, or one too busy to unload, restarts NetworkManager instead. Asks for the password | "Wi-Fi restarted (its driver was reloaded) and joined Corner Café" |
| Restart Bluetooth | `bluetooth.service` is restarted (asks for the password), then each paired device you trusted is connected again | "Bluetooth restarted; AirPods connected again" |
| Restart sound | your `pipewire`, `pipewire-pulse` and `wireplumber` services | "Sound restarted and plays on Built-in Audio; an app that was playing may need to start again" |
| Restart the touchpad | the touchpad (the input device named so, else the first pointer moved on a surface that is not a mouse) is let go by its own driver and taken again: its device's name written to `/sys/bus/<bus>/drivers/<driver>/unbind`, then `bind` ([sysfs: binding](https://docs.kernel.org/driver-api/driver-model/binding.html)). Only that device: a keyboard, a touchscreen or another device on the same driver (`hid-multitouch`, `psmouse`) is not touched, as unloading the module would. Asks for the password | "The touchpad restarted (hid-multitouch); the keyboard and the rest were left as they were" |
| Restart the desktop | `takumi-shell.service`, the Core, the Sky and the Lock, without ending the session; apps stay open | "The desktop is restarting; it is back in a moment, with your apps still open" (said first: the Core is what restarts) |

```
takumi doctor restart <wifi|bluetooth|sound|touchpad|desktop>
```

Exit status: 0 done · 2 usage · 3 nothing here to restart (no Wi-Fi card,
Bluetooth not set up, no touchpad, no takumi-shell.service) · 1 it did not come back.

## The internet's speed

"speed" or "internet slow" finds "Test the internet speed"
(`takumi doctor speed`). In the Core it notes each step and ends with one
sentence: "Download 94 Mbit/s · Upload 21 Mbit/s · 18 ms". It takes about
20 seconds.

It uses curl alone, against Cloudflare's speed test
(`speed.cloudflare.com/__down` and `/__up`), so nothing is installed:
librespeed-cli is only in the AUR, and Arch's `speedtest-cli` reaches
Ookla's servers through an interface Ookla does not document. The time an answer takes is the quickest of
five connections. Download and upload each fetch or send 25 MB at a time
for about 10 seconds, and the speed is what moved over the time it took.
The last result is kept in `~/.local/state/takumi/speed.txt`, and the
Palette shows it as "Last speed test: …"; Enter tests again. Exit status:
0 measured · 1 the internet did not answer.

## Testing

`test/doctor` runs every case against a fake computer: the checks, the four
restarts against a fake `/sys/class/net` (`TAKUMI_NET_SYS`), sudo, modprobe,
NetworkManager, BlueZ and PipeWire, and the speed test against a fake curl
(`TAKUMI_SPEED_URL`, `TAKUMI_SPEED_SECONDS`).
