# Wi-Fi and networks

This page is about getting online and staying safe there: joining Wi-Fi,
hotel and café sign-in pages, networks at work or school, a network cable,
a VPN, the firewall, and checking how fast the internet is. Everything here
is a row in the Palette (`Super+Space`) or a switch in Quick settings
(`Super+I`).

| | Mac | Windows | Takumi |
|---|---|---|---|
| Join a network | the Wi-Fi menu | the network icon | `Super+I`, the arrow on Wi-Fi, or type `wifi` |
| Give a guest the Wi-Fi | share from a nearby iPhone | read the password out | Enter on your own network: a code to scan |
| Turn Wi-Fi off | the Wi-Fi menu | Quick Settings | the Wi-Fi switch in Quick settings |

## Join a Wi-Fi network

Press `Super+Space` and type `wifi` (or `network`, or `internet`). The
Palette lists what is nearby: the network you are on, then the ones you have
saved, then the rest, strongest first. Each row says what it needs:
"Needs a password", "Open, no password" or "Work or school sign-in". A weak
one adds "weak signal". The icon shows the signal as one to three arcs.

![The Wi-Fi rows](../docs/screens/wifi.jpg)

Three letters of a name find a network from anywhere: `corner` finds
"Corner Café". You can also open Quick settings with `Super+I` and use the
arrow on Wi-Fi.

Press Enter on a network. If it needs a password, a field asks for it right
there; what you type shows as dots, and Show at the end of the field shows
it as you type. Enter joins. When it works, the capsule says "Connected to
Corner Café", and the network joins by itself from then on.

To turn Wi-Fi off, press its switch in Quick settings, or type `wifi off`
and choose **Turn Wi-Fi off**.

If Wi-Fi is slow close to the router, type `wifi band` and choose **Keep Wi-Fi
to 5 GHz**. It is faster but reaches less far; 2.4 GHz is the other way round.
If the network does not answer there, the computer goes back by itself.

To share this computer's own connection, type `hotspot`.

## When the password is wrong

You know in about ten seconds. The field shakes, turns red and empties, the
row says "That password did not work", and it asks again. Nothing is saved
until a password works.

If something else goes wrong, the row says what in words, such as the
network not being nearby or not answering in time. Enter tries again; Esc
goes back. A password that starts or ends with a space does not work yet.

![A wrong password](../docs/screens/wifi-password.jpg)

## Wi-Fi follows your country's rules

Countries allow different Wi-Fi channels. Takumi picks the right ones from
your time zone, so fast 5 GHz and 6 GHz networks show up where your country
allows them. There is nothing to set. If you move to another time zone,
Wi-Fi follows that one. To see which country's rules are in use, type
`takumi wifi country` in a terminal.

To choose the country yourself, set it in `/etc/conf.d/wireless-regdom`:
remove the `#` in front of your country's line (for example
`WIRELESS_REGDOM="DE"`) and restart. Takumi then leaves the country to you.

## Join a hidden network

Type `hidden` and choose **Join a hidden network**. It asks for the
network's name, then its password. Press Enter with no password to join an
open one.

## Sign in at a hotel, café or airport

Many public networks want you to accept terms on a web page first. Takumi
notices within about ten seconds and opens that page in your browser. Until
you sign in, the network mark in the capsule takes the accent colour and the
network's row says "Connected · sign in to use the internet".

If you closed the page, press Enter on that row, or type `hotel` and choose
**Open the Wi-Fi sign-in page**.

## Join a network at work or school

eduroam and other networks that sign you in with a username say "Work or
school sign-in". Enter asks three things, one after another:

1. Your username. At a school, this is usually your email address there.
2. Your password.
3. The domain of the network's server. If your username has one
   (ada@uni.example), Enter takes it. Otherwise, your IT department's Wi-Fi
   page gives it, such as radius.uni.example.

The domain keeps a network that only looks like eduroam from collecting your
password. Networks that need a certificate file or an installer from the IT
page are not supported yet; the row then says the certificate is "not from
an authority this computer trusts".

## Share your network with a visitor

Press Enter on the network you are on, or type `share wifi`. A card shows a
code a phone's camera reads to join, and the password, hidden until you
press Enter. Esc goes back.

![Sharing a network](../docs/screens/wifi-share.jpg)

## Forget a network

Type `forget` and the name, and choose **Forget Corner Café**. Takumi asks
first. Next time, that network asks for its password again.

## Use a network cable

Plug the cable in. When it is connected, the network mark in the capsule is
a socket instead of Wi-Fi arcs.

## Connect to a VPN

Your work or your VPN provider gives you a file: a WireGuard `.conf` or an
OpenVPN `.ovpn`. Type `vpn` and choose **Import a VPN…**. Pick the file. If
the VPN needs a username and password, the capsule asks for them. Then it
asks "Connect to VPN Work now?"

After that, `vpn` lists it as **VPN Work**. Enter connects, and Enter again
disconnects. A VPN never connects by itself. A wrong password shakes the
field and asks again. To remove one, type `forget vpn` and choose **Forget
VPN Work**; its password goes with it.

Not there yet: VPNs that ask for a one-time code, and VPNs that come as
settings rather than a file, such as Cisco AnyConnect or GlobalProtect.

## Use Tailscale

Tailscale links this computer with your other devices, wherever they are.
Type `vpn` and choose **Set up Tailscale**. It asks once, installs it with
your password, and then shows a card to sign in: a code your phone's camera
can open, while the sign-in page opens in your browser too. A notice says
"Tailscale is on" when this computer has joined.

After that, the **Tailscale** row connects and disconnects without a
password. If your Tailscale network offers exit nodes, type `exit` to list
them; Enter on one sends your internet through it, and your printer and
speakers at home keep answering. Enter on the one in use stops it.

## The firewall, in plain words

The firewall turns away connections that other devices start, and lets out
everything this computer starts. A café's Wi-Fi cannot reach something you
never meant to offer. It is on from the start.

Type `firewall` to see how it stands, for example "On · 1 app allowed".
When an app needs to be reached, such as LocalSend receiving files, its row
reads **Allow LocalSend**. Enter asks what the app does, then your password
once. **Block LocalSend** closes it again. **Turn the firewall off** asks
first, and keeps your choices for when it is on again.

Not there yet: different rules for home and for a café, and letting an app
in from your own network only.

## Check the internet speed

Type `speed` and choose **Test the internet speed**. It takes about twenty
seconds and ends with one line, such as "Download 94 Mbit/s · Upload 21
Mbit/s · 18 ms". Later, the row **Last speed test** shows the result, and
Enter tests again.

If the internet stops working, see [When something is wrong](when-something-is-wrong.md).
At a terminal, the `takumi wifi`, `takumi vpn`, `takumi firewall` and
`takumi doctor speed` commands do the same as these rows.
