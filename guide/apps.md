# Get and manage apps

Install an app by typing its name, choose which app opens your links and files, and remove what you no longer use.
You do all of it in the Palette, the search that opens with `Super+Space`. `Super` is the
Windows key, or Command on a Mac keyboard.

<!-- words: install uninstall app store software download programs flathub flatpak exe default startup autostart -->

## Get an app

<!-- words: install download software app store -->

Many well-known apps are one row away, such as Spotify, Zoom, Slack and VLC:

1. In the Palette, type `get` and the app's name, such as `get spotify`.
   <!-- try: get spotify | Find Spotify -->
2. Choose the row, such as **Get Spotify**, and press Enter. The app downloads while you work, and a message says when
   it is ready.
3. In the Palette, type the app's name and press Enter to open it.

The app is installed for you only, from an app library called Flathub, and needs no password.

## Open an app

In the Palette, type part of the app's name and press Enter. To see every app, type `apps`, or choose **All apps** in
the empty Palette.
<!-- try: apps | See all apps -->

## Get a website as an app

Some services work best as a website in a window of its own. Each of these gets its own icon:

| Type | You can get |
|---|---|
| `get office` | Outlook, Word, Excel, PowerPoint and Teams |
| `get google` | Gmail, Google Calendar, Google Drive and more |
| `get chat` | WhatsApp, Discord (web) and Teams |
| `get assistant` | ChatGPT, Claude, Gemini and more |

These apps open in Chromium, Google Chrome, Brave, Microsoft Edge or Vivaldi, and share that browser's sign-ins. Firefox
cannot do this. If it is your only browser, Takumi offers to get Chromium.

To make an app of any other site, open the Terminal and type `takumi app web` and the address.

## Add an app you downloaded

Some makers offer a file ending in `.tar.gz`, `.tar.xz` or `.AppImage`. First try the app's name in the Palette: an app
from Flathub gets updates, and a download does not. If the app is not there, add the file:

1. Open Files with `Super+E` and go to **Downloads**.
2. Right-click the file and choose **Add to your apps**.
3. In the Palette, type the app's name and press Enter.

You can delete the download afterward. To update the app, add a newer download the same way.

If Takumi says that the file is source code, it is not a finished program: look for another download on the maker's
site. If the file holds more than one program, Takumi names them. In the Terminal, type
`takumi app add <file> --run <program>` with the one you want.

## Choose which app opens what

You can choose the app for each kind of thing, such as web links, mail, PDFs, images and music:

1. In the Palette, type `default`. The rows look like **Browser: Firefox**.
   <!-- try: default | See your default apps -->
2. Choose a kind and press Enter. The Palette lists the apps that can do it.
3. Choose an app and press Enter. It opens that kind from now on.

For mail links, the list also has Gmail, Outlook and Fastmail in your browser.

To use another app for one file only, right-click the file in Files and choose **Open with…**.

## Choose what opens at login

These steps add an app to the ones that open when you log in:

1. In the Palette, type `login` and the app's name, such as `login spotify`.
2. Choose the row, such as **Open Spotify at login**, and press Enter.

To stop one, type `login`, choose its row and press Enter.
<!-- try: login | See what opens at login -->

## Close a stuck app

<!-- words: force quit frozen not responding kill task manager -->

Force an app that no longer answers to quit:

1. Press `Super+Alt+Escape`. The Palette lists the apps that have windows.
   <!-- try: force quit | See the apps you can quit -->
2. Choose **Force quit** or **Restart** beside the app's name and press Enter.
3. Confirm. Work you did not save in that app is lost.

To close every window at once, type `close all` in the Palette and choose **Close all windows**. An app with unsaved
work stays open and asks about it.

## Make browser tabs use less memory

If many tabs slow the computer down, let unused ones rest:

1. In the Palette, type `rest tabs` and choose **Rest browser tabs you are not using**.
   <!-- try: rest tabs | Rest unused tabs -->
2. Type your password. A resting tab loads again when you go back to it.

This works in Chromium, Google Chrome and Brave.

## Remove an app

<!-- words: uninstall delete app -->

You can remove any app you added:

1. In the Palette, type `remove` and the app's name, such as `remove spotify`.
   <!-- try: remove | See the apps you can remove -->
2. Choose the row and press Enter.
3. Read what stays on the computer, then confirm.

The app's settings stay in your home folder, and a web app's sign-ins stay in the browser. The apps that come with
Takumi cannot be removed.

## Learn more

- [Apps that come with Takumi](takumi-apps.md): see what you already have.
- [Run Windows apps and games](windows-apps-and-games.md): use a program made for Windows, or Steam.
- [Files](files-and-drives.md): find and open what you downloaded.
