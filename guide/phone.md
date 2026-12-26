# Your phone

Connect your phone to read its texts and ring it when it is lost, and send files between this computer and any phone or
computer nearby.

<!-- words: android iphone texts sms messages photos airdrop localsend kde connect transfer nearby share heic find lost -->

`Super` is the Windows key, or Command on a Mac keyboard. The Palette is the search that opens with `Super+Space`, and
the Core is the bar at the bottom of the screen.

## Send a file to any phone

Drop needs no app on the phone and no account. With the phone on the same Wi-Fi as this computer:

1. In Files, right-click the file and choose **Offer to a phone with Drop**.
2. If Drop says the firewall keeps phones out, press **Let phones in**.
3. Point the phone's camera at the code, and open the link.
4. On the phone, press the file to keep it.

<!-- try: drop | Open Drop -->

To send something back, choose files on the same page on the phone. They land in Downloads. The page closes after ten
minutes, or when you close Drop.

> [!WARNING]
> On a network you do not trust, others may be able to read what Drop sends. Connect your phone, or use LocalSend.

## Connect your phone

Connect a phone that is yours. It uses KDE Connect, a free app, over your own Wi-Fi:

1. On the phone, install KDE Connect from Google Play, F-Droid or the App Store, and open it.
2. Put the phone on the same Wi-Fi as this computer.
3. In the Palette, type `phone` and choose **Connect your phone**.
4. If the Core asks to install KDE Connect and to let it through the firewall, agree and type your password.
5. Check that the phone and the Core show the same code, and press Enter.
6. On the phone, tap **Accept**.
7. On Android, allow KDE Connect to read notifications, texts and files when it asks.

<!-- try: connect phone | Connect your phone -->

An iPhone does not share its notifications, texts or photos with a computer. Sending files and the clipboard works.

## Use the Phone app

In the Palette, type `phone` and open **Phone**. It has these sections:

| Section | What you can do |
|---|---|
| **Messages** | Read your texts, and answer them |
| **Notifications** | See what the phone shows, and dismiss it |
| **Photos** | Copy pictures from the phone's camera |
| **Send** | Send files or the clipboard to the phone |

The window also shows the phone's battery and signal. Turn on **Share clipboard both ways** to copy on one device and
paste on the other.

### Copy photos from an Android phone

The pictures go to a folder in Pictures with the phone's name:

1. In **Phone**, open **Photos**.
2. If it asks for one more tool, press **Install sshfs** and type your password.
3. Click the pictures you want.
4. Press **Copy to Pictures**.

## Find a lost phone

The phone rings loudly, even when it is silent. An iPhone rings only while KDE Connect is open on it.
To ring a phone you connected:

1. In the Palette, type `find my phone`.
2. Choose **Find my phone**.

<!-- try: find my phone | Find my phone -->

## Send files to people nearby

LocalSend is a free app for Mac, Windows, Android and iPhone. The other person needs it open, on the same network.
To send files:

1. In Files, right-click the files and choose **Send to…**.
2. The first time, press Enter to get LocalSend.
3. In LocalSend, choose who gets the files.

To receive files, type `airdrop` in the Palette and choose **Receive from nearby**. The Core says the name that others
see, and tells you when something arrives. Receiving stops when you close LocalSend or log out.

<!-- try: airdrop | Send or receive nearby -->

## Make photos and videos smaller to send

Many people cannot open an iPhone's HEIC photos, and videos are often too big for mail. This makes smaller copies in
formats that open everywhere:

1. In Files, select the photos or videos, and right-click them.
2. Choose **Make smaller to send**. The copies appear beside the originals, with `(small)` in their names.

The first time, the Core asks to install what it needs.

## Disconnect a phone for good

The phone has to be paired again after this:

1. In the Palette, type `forget phone`.
2. Choose **Forget** with the phone's name, and confirm.

## Learn more

- [Use Files](files-and-drives.md): find, move and restore files.
- [Keep messages away while you work](focus.md): also the ones from your phone.
- [Send files between your own devices from anywhere](vpn-and-firewall.md): with Tailscale.
