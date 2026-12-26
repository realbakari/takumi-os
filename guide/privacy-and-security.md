# Passwords, locking and privacy

Lock the screen, change your password, unlock with a finger, and control which apps use the camera and your location.

<!-- words: security lock password fingerprint finger encryption recovery code secure boot camera location permissions tracking keyring profile picture yubikey -->

`Super` is the Windows key, or Command on a Mac keyboard. The Palette is the search that opens with `Super+Space`, and
the Core is the bar at the bottom of the screen. To see how this computer is protected, type `security` in the Palette.

## Lock the screen

Press `Super+L`. To unlock, type your password and press Enter.

The screen also locks by itself when you are away, and before the computer sleeps. You can
[choose after how many minutes](power-and-battery.md#choose-when-the-screen-locks).

After ten wrong passwords in a row, wait two minutes before you try again.

## Change your password

One password opens the disk, the login screen, the lock screen and your saved app passwords. To change it:

1. In the Palette, type `password` and choose **Change your password**.
2. Type the password you have now.
3. Type the new one twice. It needs at least six characters.

<!-- try: change your password | Change your password -->

Your recovery code stays the same.

## Unlock with your finger

This needs a fingerprint reader:

1. In the Palette, type `fingerprint` and choose **Unlock with your finger**.
2. Touch the reader, lift your finger, and repeat until the drawing is full.
3. Type your password when the Core asks for it.

<!-- try: fingerprint | Set up your finger -->

Your finger now opens the lock screen and approves changes that apps ask for. After the computer starts, and for
Takumi's own changes, you still type your password.

To add another finger, choose the row again. To remove them all, choose **Stop unlocking with your finger**.

## Get a new recovery code

The disk is encrypted, so nobody can read it without your password. The recovery code from the installation opens it if
you forget the password. If you lost the code:

1. In the Palette, type `recovery code` and choose **New recovery code**.
2. Follow the Core, and write the new code down.
3. Keep it away from the computer.

<!-- try: recovery code | New recovery code -->

## Control which apps use the camera and your location

An app asks in the Core the first time it wants the camera, your location or a screenshot. To change an answer later:

1. In the Palette, type `permissions`. Each row says what an app may do.
2. Choose a row to forget the answer. The app asks again the next time.

<!-- try: permissions | See app permissions -->

Apps can use the microphone without asking. While one does, the Core shows a microphone with the app's name. Click it to
mute the microphone. A camera shows the same way.

> [!NOTE]
> An app that opens the camera directly, without asking the system, does not show. Most browsers ask.

## Know when to type your password

The Core asks for your password when something changes the system, such as an update, a new printer or the firewall. It
says what needs it. If you did not start that change, press `Esc`.

An app can also ask for your saved passwords once after a start. The keyring that holds them opens when you unlock the
screen with your password.

## Know what others see when you share your screen

While a call shows your screen, the Core shows **Sharing**. Messages wait until you stop, except urgent ones. Password
managers show as a black area, and codes to scan stay hidden until you press Enter. To change what is shared or stop,
click **Sharing**.

## Know what Takumi sends over the internet

Takumi does not report what you do. It uses the internet for these things:

- **Updates:** once a day it asks what is new, but not on a connection you pay for by the amount.
- **Networks:** it checks whether a Wi-Fi network has a sign-in page.
- **The assistant:** what you ask goes to the service you chose. [Ask Takumi](the-assistant.md) says what is sent.
- **Weather and automatic time zone:** off until you turn them on.
- **Backups to a cloud:** encrypted before they leave this computer.

Dictation is written down on this computer, and the recording never leaves it.

## Turn on Secure Boot

With Secure Boot, the computer starts only systems signed with its own keys:

1. In the Palette, type `secure boot` and choose **Turn on Secure Boot**.
2. If the Core asks to restart into the firmware settings, press Enter.
3. There, under Secure Boot, choose **Reset to Setup Mode** or **Clear All Keys**, and keep Secure Boot on.
4. Start Takumi, and choose **Turn on Secure Boot** again.
5. Press `Shift+Enter` to make the keys, and type your password.
6. Restart when the Core asks.

If Takumi does not start afterwards, turn Secure Boot off in the firmware settings. Your files are not touched.

> [!WARNING]
> If Windows is on this computer too, have its BitLocker recovery key ready. Windows can ask for it once.

## Learn more

- [Choose what others can reach](vpn-and-firewall.md): the firewall, and a VPN.
- [Back up your files](backups.md): for when the computer is lost or broken.
- [Make it yours](making-it-yours.md): the look of your desktop.
