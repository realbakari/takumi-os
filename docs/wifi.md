# Wi-Fi

Wi-Fi lives in the Core, like everything else. There is no network menu and
no settings window. Type "wifi" (or "network", or "internet"), or click the
Wi-Fi mark in the resting Core, and the Palette lists what is nearby.

![The Wi-Fi rows](screens/wifi.jpg)

## What you see

The rows read from the field upward:

1. The network you are on: "Connected · Enter to share".
2. Saved networks nearby: "Saved". Enter joins without asking.
3. Every other network, strongest first: "Needs a password", "Open, no
   password", "Work or school sign-in". A weak one adds "weak signal".
4. "Join a hidden network", then "Turn Wi-Fi off" at the top.

Each network's icon is its signal: three arcs, with the missing ones dimmed.
The list keeps this order whatever you picked most often, and a fresh scan
runs while it is open (at most every 20 seconds). If you moved to a row, it
keeps your selection when the list updates.

Three letters of a network's name find it from anywhere ("corner" finds
"Corner Café"), and every word counts: "wifi off" finds "Turn Wi-Fi off".

## Joining

Enter on a network runs `takumi wifi join` as a conversation in the Core.
Only that network's row stays, and when the network needs a password the
field under it asks "Password for Corner Café"; what you type shows as dots.
Show, at the field's right end, shows it as you type.

Enter joins. The row says "Joining Corner Café…" in the accent and a short
line sweeps along the field. Then one of three things happens:

- **It joined.** The Core closes and says "Connected to Corner Café". The
  network is saved and joins by itself from now on.
- **The password was wrong.** The field shakes, turns red and empties, the
  row says "That password did not work", and it asks again. Nothing is saved
  until a password works.
- **Something else.** The row says what, in words: not nearby, no address
  from the network, no answer in time. Enter tries again; Esc goes back.

![A wrong password](screens/wifi-password.jpg)

A wrong password is known in about ten seconds, not after a long timeout.
Esc while joining closes the Core; joining goes on, and a notice says how it
ended.

A hidden network asks for its name first, then its password (Enter with no
password joins an open one).

## Work and school networks

eduroam and other networks that sign you in with a username (WPA2 or
WPA3-Enterprise) say "Work or school sign-in". Enter asks three things, one
after another, in the Core:

1. "Username for eduroam": at a school, usually your email address there.
2. "Password for eduroam", as dots.
3. The domain of the network's server. When the username has one
   ("ada@uni.example"), Enter takes it: "Server domain, or Enter for
   uni.example". Otherwise: "Server domain, from your IT department's Wi-Fi
   page", where it is given as the server's name or its certificate's, such
   as radius.uni.example.

The server's certificate must come from an authority this computer trusts
(the system's list, `/etc/ssl/certs/ca-certificates.crt`) and belong to that
domain. That is what keeps a network that only looks like eduroam from
collecting your password. Takumi offers PEAP or TTLS, whichever the server
asks for, with MSCHAPv2 inside, which covers eduroam and most offices.

When it does not join, wpa_supplicant's log says why, and the row says it
in words:

- "eduroam's certificate is not for uni.example": the domain is asked again.
- "That username or password did not work": both are asked again, and Enter
  keeps the username.
- "eduroam's certificate is not from an authority this computer trusts: ask
  your IT department": the network uses an authority of its own, which
  Takumi cannot add yet.

A saved work or school network whose password changed asks for the new one.

## Sharing

Enter on the network you are on opens a card: a code a phone's camera reads
to join, and the password as dots (never as many as it has letters) until
you press Enter or the dots themselves; either hides it again. Esc goes back.
"share wifi" finds the same card from anywhere.

![Sharing a network](screens/wifi-share.jpg)

The code is the standard `WIFI:` text phone cameras understand, drawn dark on
light whatever the theme. A hidden network's code says so.

**A hotspot.** "Wi-Fi hotspot" in the Palette (`takumi wifi hotspot on`)
makes a network of this computer's own for a phone or a tablet, sharing
whatever it is connected through. It is named as the computer is
(`takumi about name`), and its password is three groups of four letters and
digits, easy to read aloud and type on a phone (no 0, o, 1 or l), made once
and kept. The Core shows the same card as sharing: the name, the password,
and a code to scan. Most Wi-Fi cards make one network at a time, so a
computer on Wi-Fi leaves it while the hotspot is on, and the Core asks
first; on a cable it simply starts. `takumi wifi hotspot off` stops it and
Wi-Fi joins your own network again. It is one NetworkManager profile,
"Takumi hotspot", an access point with `ipv4.method shared`
([nmcli's settings](https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html)),
that never starts by itself. A card that cannot make a network of its own
says so.

## Who looks up names

Every name a browser or an app looks up is asked of a DNS server: by
default the one each network hands out, which its owner (a café, a hotel)
can read and change. "Choose DNS" (`takumi dns <provider>`) asks one
provider instead, on every network, cable and Wi-Fi alike:

| Provider | Servers | Also |
|---|---|---|
| `cloudflare` | 1.1.1.1, 1.0.0.1 | |
| `quad9` | 9.9.9.9, 149.112.112.112 | refuses names known to spread malware or phishing |
| `adguard` | 94.140.14.14, 94.140.15.15 | refuses names of advertising and trackers too |
| `google` | 8.8.8.8, 8.8.4.4 | |

With their IPv6 servers beside. It is one NetworkManager file of global DNS
servers, `/etc/NetworkManager/conf.d/90-takumi-dns.conf`
([`[global-dns-domain-*]`](https://networkmanager.dev/docs/api/latest/NetworkManager.conf.html)),
written with your password; `takumi dns network` takes it away. The lookups
are still plain DNS: the provider sees them, and the network can see them
pass. A hotel or café's sign-in page may open only through the network's
own DNS: choose `network` until you are in. (Tailscale's name server is
paused for you, below; a provider chosen here is not.)

## Sign-in pages

Hotel, café and airport networks often want you to accept terms on a web
page first. NetworkManager notices (its connectivity check finds a page in the
way), the shell sees that within ten seconds, and `takumi wifi signin --auto`
says "Sign in to Corner Café" and opens the page, once per network per hour. Until you sign in, the Wi-Fi mark is the accent colour and
the network's row says "Connected · sign in to use the internet"; Enter on it,
or typing "hotel", opens the page again.

The page opened is NetworkManager's own check address, which the network
answers with its sign-in page. Arch turns the check on
(`/usr/lib/NetworkManager/conf.d/20-connectivity.conf`).

With two networks connected, a cable that leads nowhere beside the hotel's
Wi-Fi, NetworkManager gives one answer for both, "limited". So the network
your traffic goes out by is asked by itself (`wifi_connectivity` in
`lib/wifi.sh`), and a sign-in page on the other one is not yours to answer.

**The page has a window of its own**, a browser with an empty profile that is
thrown away afterwards. Your own browser may insist on https, which such a
network blocks, and your cookies, extensions and proxy stay out of its reach.
Firefox and the Chromium family can be asked for one, when installed from
Arch and chosen as your browser; with any other browser (Flatpaks too) the
page opens in it as any link does. The window closes by itself once you are
online.

**Tailscale's name server waits meanwhile.** It answers every lookup when
MagicDNS is on, and cannot know the address of the hotel's page. It is paused
(`tailscale set --accept-dns=false`) only when it was on, and comes back when
you are online, when you close the window, or after twenty minutes. All of it
runs in one service, `takumi-signin.service`, whose end puts everything back
however it ends (`takumi wifi signin --back`). Which account was paused is
kept in `~/.local/state/takumi/signin-dns`, so a computer that lost its power
in between puts it back at the next login, and an account you changed to since
is left alone.

## Steady on the charger

While the computer is plugged in, the Wi-Fi card's power saving is off, so a
call or a game does not stutter when the card would doze between packets.
On battery it is on again, except on Intel BE211 (8086:e440) and Qualcomm
QCC2072 (17cb:1112) radios where power saving can freeze the computer or
stall uploads. A desktop without a battery keeps it off.

NetworkManager stores `wifi.powersave` per network. To follow the power
source, Takumi sets each card with
[`iw dev <card> set power_save on|off`](https://wireless.docs.kernel.org/en/latest/en/users/documentation/iw.html).
The script `default/networkmanager/dispatcher.d/80-takumi-wifi-power` is
installed in `/usr/lib/NetworkManager/dispatcher.d/`.

- When a charger comes or goes, `default/udev/80-takumi-wifi-power.rules`
  runs the script for every Wi-Fi card.
- When a card connects, NetworkManager runs it for that card because the
  driver may have reset the setting.

Mains, USB (including programmable USB Power Delivery) and wireless
chargers count. A peripheral's battery or charger is ignored.
`iw` is in the base packages.

## One band

A router often sends one name on 2.4, 5 and 6 GHz, and the computer picks. When
it sits on the slow one, type `wifi band`: a row for each band the network is
heard on, and one to let the computer choose again. `takumi wifi band 5` sets
[`802-11-wireless.band`](https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html)
on that saved network alone and joins it again there, which takes a few
seconds. A band the network is not heard on is refused before anything
changes, and when it does not answer there within 30 seconds the setting and
the connection go back. Undo puts it back too.

## The country's rules

Which channels a Wi-Fi card may use, and how strongly it may send, depends on
the country. Until Linux is told the country it keeps the "world" rules, the
narrowest, which can hide 5 and 6 GHz networks or slow them. Takumi tells it
from the time zone: Europe/Lisbon is Portugal, so Wi-Fi follows Portugal's
rules. Nothing to choose; `takumi wifi country` says which rules are in use
and why.

How it works: `takumi wifi country --apply` (as root) finds the time zone's
country in `/usr/share/zoneinfo/zone.tab`, or for an old spelling some lists
still offer (Japan, Canada/Eastern, US/Pacific, EST5EDT) in a short list in
`lib/wifi.sh`, gives it to the card with
[`iw reg set`](https://wireless.docs.kernel.org/en/latest/en/developers/regulatory.html),
and keeps it in `/var/lib/takumi/wifi-country`, which `takumi wifi country`
reads back. Without a Wi-Fi card nothing is kept, and it is given when one
appears. It runs from `takumi-wifi-country.service`: at each start, from
`takumi-wifi-country.path` whenever `/etc/localtime` changes (so it follows
`takumi clock zone` and the time zone by location), and from
`80-takumi-wifi-country.rules` whenever a Wi-Fi card appears, since a driver
that loads starts from the world rules again. A zone of no one country (UTC)
changes nothing.

`/etc/conf.d/wireless-regdom` belongs to Arch's `wireless-regdb` (in the base
packages), which applies a country set there whenever the Wi-Fi driver loads.
Takumi never edits it. A country set there by hand wins: `--apply` then gives
nothing to the card and forgets the one it kept. Takumi versions before this
one wrote that file under a first line marking it as Takumi's. `--apply`
puts the package's own copy back from pacman's cache (the installed version's
package, read with `bsdtar`), so pacman finds its file unchanged again. When
the cache no longer has that package, Takumi's lines are turned into comments
instead: the file then sets no country, as the package's own does, and the
package's next update replaces it (`wifi_regdom_restore` in `lib/wifi.sh`).

## The resting mark

| Mark | Means |
|---|---|
| Wi-Fi, 1 to 3 arcs | joined, by signal |
| A socket | on a cable |
| Wi-Fi, struck through | no network |
| Any of them in the accent | connected, but a sign-in page or a broken network is in the way |

## Commands

The Core runs these; they work at a terminal too.

```
takumi wifi list [--json] [--rescan]   nearby networks, the one in use first
takumi wifi join <name> [--hidden]     join; the password (and at work or school the username and the
                                       server's domain) comes on stdin or is asked for
takumi wifi forget <name>              forget a saved network (asks first in the Core)
takumi wifi share [name] [--card]      the password and a code a phone can scan
takumi wifi hotspot [on|off] [--card]  a network of this computer's own; none: whether it is on
takumi dns [network|cloudflare|quad9|adguard|google]   who looks up names, on every network
takumi wifi signin [--auto]            open a hotel or café sign-in page
takumi wifi band [2.4|5|6|auto]        keep the network you are on to one band; none: which is in use
takumi wifi country                    the country whose Wi-Fi rules are in use, and why
takumi switch wifi [on|off]            the radio; alone, the other of the two
```

`takumi wifi join` is a conversation (`lib/core.sh`): in the Core it asks for
the password in place and asks again after a wrong one; at a terminal it
prompts; fed by a pipe it reads answers line by line (at work or school: the
username, the password, then the domain, an empty line taking the one in the
username). For scripts, its exit
status says what happened and its last line says it in words:

| Exit | Means |
|---|---|
| 0 | joined |
| 3 | an answer was needed and none came (no password given, or the saved one stopped working) |
| 4 | that password (or that username) did not work, or cannot be right (WPA wants 8 to 63 characters) |
| 5 | not nearby |
| 6 | a work or school network whose server could not be checked: its certificate is for another domain, or from an authority this computer does not trust |
| 1 | anything else |

## How a password travels

A password never goes on a command line, where any user can read it in the
process list:

1. The Core writes it to `takumi wifi join`'s stdin when the command asks.
2. The command creates the network's profile without it, then hands it to
   nmcli's editor on stdin (`set 802-11-wireless-security.psk …`, `save`).
3. It activates the profile with nobody standing by to answer for secrets,
   so a wrong password fails in seconds instead of being asked again and
   again until a timeout.
4. A network that never joined is deleted, so a wrong password is never
   kept. A joined one is set to join by itself from then on.

A work or school password travels the same way (`set 802-1x.password …`).
The username and the domain are no secrets and go as arguments.

`takumi wifi share` reads the password back with `nmcli -s` and gives it to
`qrencode` on stdin and to `jq` through the environment, which only you can
read.

Two things nmcli does not offer were tried and dropped: a password file
(`passwd-file`) and nmcli's own asking (`--ask`) both answer every retry with
the same wrong password, so a typo costs a minute; `--ask` from a pipe also
prepends the old password to the new one.

**Saved for everyone, or just for you.** An administrator at the computer
saves networks for everyone, so the computer is online at the login screen
too (Arch's polkit rule for NetworkManager allows this for the `wheel` group
on a local session). Anyone else saves them just for themselves
(`connection.permissions user:…`), which needs no password.

## Not yet

- Work and school networks whose server's certificate comes from an
  authority of their own (a certificate file from the IT page, or an eduroam
  CAT installer), and those that want TTLS with PAP, EAP-TLS with a
  certificate of yours, or a hidden name.
- Passwords that start or end with a space: nmcli's editor drops those
  spaces.
- Choosing among several Wi-Fi adapters, or a hotspot on a second one
  while the first stays on your network.

## Testing

- `test/wifi` runs on any machine with a fake `nmcli`: names with colons,
  accents and a trailing colon, hidden and duplicate networks, every row the
  Core shows, every exit code, the conversation's lines in the Core, work and
  school networks (the three questions, a wrong password, a certificate for
  another domain or from an unknown authority, as wpa_supplicant writes them
  down), and that no password reaches any command's arguments; the
  hotspot made once, named as the computer, asked for when on Wi-Fi, and a
  card that cannot make one; DNS written with the password, read again,
  taken away, and every sudo naming its file.
- `test/system` runs the power-saving script against a fake `iw` and a fake
  `/sys`: off on the charger (a USB-C one too), on on battery, off on a
  desktop, only Wi-Fi cards, only the events it is for.
- `test/wifi` also runs `takumi wifi country` against a fake `/etc`, a fake
  `iw` and a fake pacman cache: the country of a current zone and of an old
  spelling, no country for UTC, no card yet, a country set by hand kept and
  wireless-regdb's file never written, an older Takumi's file put back from
  the cache or turned into comments, the udev rule, and `--apply` refused
  when not root.
- `test/vm wifi` gives the VM five real networks on simulated radios
  (`mac80211_hwsim`), in a namespace of their own with internet through the
  VM's cable: Takumi Home (WPA2), Corner Café (open), Attic: 5G (WPA3),
  Studio (hidden) and Campus (work or school: PEAP with MSCHAPv2 from
  hostapd's own sign-in server, its certificate from an authority the rig
  makes and adds to the VM's trusted list). The passwords and Campus's
  username are in `install/vm/wifi-rig.sh`. `test/vm wifi portal` makes them
  all seem to want a sign-in page; `test/vm wifi no-portal` undoes it. See
  [vm.md](vm.md).

The code: `lib/wifi.sh`, `commands/wifi/*`, the `wifi` case of
`commands/palette/index`, and in the shell `Core/Open.qml` (the question,
joining, the card), `Core/Card.qml`, `Parts/SignalIcon.qml` and
`Sources/Poll.qml` (the mark, sign-in pages).
