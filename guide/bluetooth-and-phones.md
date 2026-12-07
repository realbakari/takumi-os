# Bluetooth and phones

This page is about things without wires: headphones, speakers, a mouse or a
keyboard over Bluetooth, your own phone, and sending files to the phones and
computers around you. None of it needs a terminal.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Pair headphones | Bluetooth in Control Center | Bluetooth in Quick Settings | `Super+I`, the arrow on Bluetooth, or type `bluetooth` |
| Send a file to someone nearby | AirDrop | Nearby sharing | **Send to…**, through LocalSend |
| Your phone on the computer | iPhone Mirroring, Continuity | Phone Link | **Connect your phone**, through KDE Connect |

## Pair headphones or a speaker

Put the headphones in pairing mode; their own instructions say how, often by
holding the power button. Then press `Super+I` and use the arrow on
Bluetooth, or press `Super+Space` and type `bluetooth` (`headphones`,
`airpods`, `speaker` and `pair` work too).

The Palette lists what is connected, then what is paired, then what is
nearby. While the list is open, the computer keeps looking, and new devices
appear by themselves. If nothing shows yet, the row says "Looking for
devices…". Devices with no name, such as a neighbour's television, are left
out.

A nearby device says "Nearby · Enter pairs". Press Enter. The headphones
pair, and the computer trusts them, so they connect by themselves whenever
they are on and in range. When they connect, sound moves to them, as on a
phone. See [Sound](sound.md) for what happens with the microphone and the
sound quality.

## Pair a keyboard or mouse

The same way: put it in pairing mode and press Enter on its row. A keyboard
may need a code typed on it. The capsule says, for example, "Type 482913 on
Keyboard K380, then press its Enter key". An old device that wants a PIN
gets a field to type it in; the capsule suggests "often 0000".

When a phone or another computer pairs over Bluetooth, the capsule asks
"Does Pixel 8 show 482913?" Enter means yes, Esc means no. This is how you
know you paired the right device.

## Connect, disconnect and forget

| The row says | Enter |
|---|---|
| Connected · battery 80% · Enter disconnects | disconnects it |
| Paired · Enter connects | connects it |
| Nearby · Enter pairs | pairs it |

The battery shows when the device reports one. To remove a device for good,
type `forget` and choose **Forget** with its name. Takumi asks first, and it
needs pairing again after that.

## Turn Bluetooth off

Press the Bluetooth switch in Quick settings (`Super+I`). Its words say what
is connected, such as "WH-1000XM4 and 1 more". Or type `bluetooth off` and
choose **Turn Bluetooth off**, which disconnects everything.

## Connect your phone

Your phone can show its notifications here, swap files and the clipboard
with this computer, and ring when you have lost it. This works through KDE
Connect, a free app, on your own Wi-Fi with nothing in between.

1. Install KDE Connect on your phone: from Google Play or F-Droid on
   Android, from the App Store on an iPhone. Open it.
2. Put the phone on the same Wi-Fi as this computer.
3. On the computer, type `phone` and choose **Connect your phone**. The
   first time, it installs what it needs and asks for your password in the
   capsule. If the firewall is on, it asks to let KDE Connect in.
4. The phone shows up within seconds. The capsule asks "Does Pixel 8 show
   1A2B3C4D? Tap Accept there". Check that both screens show the same code,
   then tap Accept on the phone.

If the phone asked first, the row says "Pixel 8 asks to pair".

## Use your phone from the computer

After pairing, typing `phone` shows its rows:

| Row | Does |
|---|---|
| Pixel 8 · Connected · battery 82%, charging | how it is; Enter opens Phone |
| Find my phone | rings it loudly, even on silent, and opens Phone |
| Send to Pixel 8 | sends the files you copied in Files |
| Send the clipboard to Pixel 8 | what you copied, ready to paste there |
| Pixel 8 is not connected | open KDE Connect on it, on the same Wi-Fi |

In Files you can also right-click files and choose Scripts, then **Send to
phone**. Files the phone sends land in your Downloads folder.

**Notifications.** On Android, allow KDE Connect to read notifications when
it asks; then the phone's notifications show here as they arrive. On an
iPhone they stay on the phone, because iOS does not let an app read other
apps' notifications. An iPhone also answers **Find my phone** only while
KDE Connect is open on it.

Texts are in the Phone app, below. Calls show only as the phone's
notifications.

To unpair, type `forget phone` and choose **Forget** with the phone's name.

## The Phone app

**Phone** is your phone in a window. Press `Super+Space` and type `phone`
(or `my phone`, or `texts`). Before a phone is paired, it shows the three
steps and one **Pair a phone** button; the code both screens must show is
big on the page, and you choose **The codes match** once they do.

After pairing, the phone is on the left: connected or not, its battery
(yellow when low), its mobile signal, **Ring my phone**, and **Share
clipboard both ways**. On the right, one section at a time (`Ctrl+1` to
`Ctrl+4`):

- **Messages**: your texts, newest first, with names from the phone's
  contacts. Open one, type in the field at the bottom and press Enter; the
  phone sends it as its own text.
- **Notifications**: what the phone shows now. **Dismiss** takes one off the
  phone too.
- **Photos**: the phone's camera, newest first. Click the ones you want, then
  **Copy to Pictures**: they go into a folder named after the phone in
  Pictures. A photo with the same name already there is never replaced; the
  copy gets "(2)" in its name. The first time, Photos may offer to install
  sshfs, which it needs; your password is asked in the capsule.
- **Send**: drop files on it, choose them, or send the files you copied in
  Files; **Send the clipboard** sends copied text.

When the phone cannot do something, Phone says why where it would be. An
iPhone does not share its texts, notifications or photos with any computer;
on Android, KDE Connect asks the phone for permission to read texts and
notifications, and to reach files, and each needs a yes there.

**Share clipboard both ways** on: what you copy here reaches the phone as you
copy it, and what the phone sends lands here. Off: copies stay where they are
until you send one.

## Send files to nearby computers and phones

**Send to…** works like AirDrop between any phones and computers that have
LocalSend open on the same network: Mac, Windows, Android, iPhone.

1. Copy the files in Files (`Super+C`), or right-click them and choose
   Scripts, then **Send to…**.
2. Type `send` (or `share`, or `airdrop`) and choose **Send to…**.
3. LocalSend opens with the files. Pick who gets them there.

The first time, the capsule offers to get LocalSend from Flathub, with no
password. With the firewall on, it also asks to let LocalSend in.

**To receive**, type `airdrop` and choose **Receive from nearby**. The
capsule says the name this computer shows under, such as "Quiet Fox". What
arrives is said in the capsule, for example "Received beach.jpg · from
Mira's iPhone", and a press opens it. Receiving lasts until you close
LocalSend or log out; it does not start by itself at login yet.

## Photos too big to send

An iPhone photo is often a HEIC file that many people cannot open, and a
video can be too big for mail. Copy the photos or videos in Files, type
`shrink`, and choose the row that offers to shrink them. Each gets a smaller
copy next to it, such as "IMG_0042 (small).jpg"; the original is not
touched. The first time, the capsule offers to install what it needs. In
Files, right-click and choose Scripts, then **Make smaller to
send**.

## At a terminal

```
takumi share [file...]
takumi share --receive
takumi phone pair
takumi phone ring
takumi phone send [file...]
```
