# VPN and firewall

Connect to your work's private network with a VPN, link your own devices, and choose what other devices can reach on
this computer.

<!-- words: wireguard openvpn tailscale private network ports security block allow dns ads connections -->

You do all of this in the Palette, the search that opens with `Super+Space`. `Super` is the Windows key, or Command on a
Mac keyboard. The Core, the bar at the bottom of the screen, asks the questions and shows the result.

## Add a VPN

Your work or VPN provider gives you a file that ends in `.conf` (WireGuard) or `.ovpn` (OpenVPN). To add it:

1. In the Palette, type `vpn` and choose **Import a VPN…**.
2. Choose the file.
3. If the VPN needs a username and a password, type them in the Core.
4. When the Core asks whether to connect now, press Enter.

<!-- try: vpn | Open VPN -->

VPNs that ask for a one-time code do not work yet. Neither do Cisco AnyConnect and GlobalProtect.

## Connect or disconnect a VPN

A VPN never connects by itself. To connect:

1. In the Palette, type `vpn`.
2. Choose **VPN** with its name. The row then says **Connected**.

To disconnect, choose the same row again.

To remove a VPN and its password, type `forget vpn` and choose **Forget VPN** with its name.

## Link your own devices with Tailscale

Tailscale is a service that connects your computers and phones to each other, wherever they are. You need an account
with it. To set it up:

1. In the Palette, type `tailscale` and choose **Set up Tailscale**.
2. Press Enter to install it, and type your password.
3. Sign in on the page that opens in your browser, or scan the code on the card with your phone.

<!-- try: tailscale | Open Tailscale -->

To connect or disconnect later, choose the **Tailscale** row.

### Send your internet through another device

Tailscale calls such a device an exit node. If your Tailscale network has one:

1. In the Palette, type `exit`.
2. Choose the device. Your internet now goes through it, and your printer at home still answers.

To stop, choose the same row again.

### Send files between your devices

Files go to any of your devices on Tailscale, even when you are not at home:

1. In Files, select the files and press `Super+C`.
2. In the Palette, type `taildrop` and choose **Send to** with the device's name.

To get files that another device sent, type `taildrop` and choose **Receive from my devices**. They land in Downloads.

## Let an app through the firewall

The firewall stops other devices from connecting to this computer. It does not stop what you start yourself, such as a
web page or a call. It is on after a new installation.

Some apps need to be reached, such as LocalSend when it receives files. Takumi asks you when you first use some of
them. To allow one yourself:

1. In the Palette, type `firewall`.
2. Choose **Allow** with the app's name.
3. Read what the app does, press Enter, and type your password.

<!-- try: firewall | Open the firewall -->

To close it again, choose **Block** with the app's name. An app that is allowed can be reached on every network, at home
and in a café.

## Turn the firewall off or on

Turn the firewall off only to find out whether it causes a problem:

1. In the Palette, type `firewall` and choose **Turn the firewall off**.
2. Confirm, and type your password.

To turn it on again, choose the **Firewall** row. Your allowed apps stay as they were.

> [!WARNING]
> While the firewall is off, others on the same network can reach anything this computer offers.

## See what this computer talks to

The **Connections** app shows which programs use the internet and to which countries they connect. In the Palette, type
`connections` and open it.

<!-- try: connections | Open Connections -->

## Block ads or harmful sites everywhere

Every app asks a service, called DNS, where to find a website. You can choose one that refuses known bad names. In a
terminal, run one of these commands:

| Command | What it does |
|---|---|
| `takumi dns quad9` | Refuses sites known to spread harmful software |
| `takumi dns adguard` | Refuses ads and trackers too |
| `takumi dns network` | Goes back to what each network offers |

If a hotel's sign-in page does not open, go back to `network` until you are online.

## Learn more

- [Join a Wi-Fi network](wifi-and-networks.md): at home, at a hotel or at school.
- [Control what apps see](privacy-and-security.md): the camera, your location and screenshots.
- [Send files to a phone](phone.md): with nothing to install on it.
