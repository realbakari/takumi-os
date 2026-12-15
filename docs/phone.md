# Phone

Phone is your phone beside you, in a window of its own: its texts, its
notifications and its camera here, files and the clipboard both ways, and a
ring when it is lost. It works through KDE Connect, on your own network, with
nothing in between. Pairing and the Core's phone rows are in
[sharing.md](sharing.md#your-phone); this page is the window and the commands
behind it.

## The window

`takumi phone open` (the app named **Phone**, or "phone", "my phone",
"texts", "ring my phone" in the Palette) opens `shell/apps/phone.qml`, a
Quickshell window of its own. Open already, it comes to the front on the
section asked for.

**Not paired yet**, the whole window is one page: what pairing gives, three
steps (install KDE Connect on the phone, the same Wi-Fi, check the code and tap
Accept), and one prominent **Pair a phone**. It runs `takumi phone pair` as a
conversation inside the window (the same lines the Core reads, `lib/core.sh`):
the first time it installs KDE Connect, and the password is asked in the Core.
When the phone answers, the code both screens show is the one large number on
the page, in a fixed-width face, with **The codes match** and **They differ**.
The page sits in the middle of the window; in a short window it starts at the
top and scrolls.

**KDE Connect not running** (paired before, its service enabled, but stopped),
the window says "KDE Connect is not running" with **Start it**, which starts
`takumi-phone.service` (`systemctl --user start`), instead of offering to pair
a phone that is already paired.

**Paired**, the phone is on the left:

- its name, and **Connected** or **Not connected** (the page beside it says how
  to bring it back: open KDE Connect on it, on the same Wi-Fi);
- the battery as the one large number, the % dimmer beside it; amber only when
  it is at 20% or under and not charging;
- its mobile network and bars, when the phone reports them (Android);
- the sections: **Messages**, **Notifications**, **Photos**, **Send**, with a
  count where one helps (unread conversations, notifications);
- **Ring my phone**, and **Share clipboard both ways**;
- **Forget Pixel 8…**, asked twice.

The section open fills the right. The rail scrolls when the window is too
short for it, the foot under the sections. The window's bar says the phone's
own readings while it is connected: "Pixel 8 · 82% · 2 unread".

**Narrow** (under 900 points wide), the rail becomes one row on top: the name,
whether it is here and its battery, then the sections as their marks with their
counts (when the marks leave no room the name goes first, then the dot; the
battery stays), and **This phone**, which opens the rest of the rail (the battery and
signal, Ring my phone, the clipboard switch, Forget) as a page of its own.
Messages shows the conversations or the one open, one at a time: a
conversation pressed opens it, and **‹ Conversations** or Esc goes back. It
does the same whenever its page is too narrow for both side by side.

| Section | Does |
|---|---|
| Messages | the phone's text conversations, newest first, names from the contacts it shared; the one open beside them, and a field to answer it. The phone sends the answer through its own SIM. |
| Notifications | what the phone shows now, newest first, with Dismiss (off the phone too) and Dismiss all; one the phone keeps (a call) says so. New ones still come into the Core as they arrive, window open or not. |
| Photos | the camera, newest first, 60 at a time; pick some, then **Copy to Pictures**: they go into Pictures › Pixel 8, and a name already there gets " (2)", so a copy never replaces a file. |
| Send | drop files on it, **Choose files…**, or send the files you copied in Files; **Send the clipboard** sends copied text, ready to paste there. |

Whatever the phone cannot do says why, in the place the thing would be, never
as a button that does nothing: not connected; turned off for this phone in KDE
Connect (with **Turn on texts** and the like); or not offered by the phone at
all (an iPhone never shares its texts, notifications or folders with a
computer; an Android phone shares texts once KDE Connect may read SMS there).

Unsent replies stay in memory with their conversation, including when the
phone refuses a send. A successful send clears the matching draft unless it
has since been edited. Changing phones discards the drafts and pending
previews, and ignores late conversation, notification and photo reads from
the previous device.

Keys: `Ctrl+1` to `Ctrl+4` the sections; Up and Down move between
conversations or notifications at once (nothing glides for a key pressed
often); Enter goes to the answer field, and sends from it; Esc leaves it, and
in a narrow page goes back to the conversations;
Delete dismisses a notification; in Photos the arrows move, Space picks and
Enter copies; `Ctrl+W` closes.

What a verb said shows under the page for a few seconds, red only when it went
wrong.

## Commands

```
takumi phone open [messages|notifications|photos|send|ring] [--to phone]   the window (hidden; its row is the app)
takumi phone texts                         the window, on Messages; "texts" in the Palette
takumi phone texts --json [--refresh] [conversation]   the conversations, or one conversation's messages
takumi phone reply <conversation> <message...>   answer it; the phone sends it (risk 1)
takumi phone notifications [--json] [--dismiss <id>|--dismiss-all]
takumi phone photos [--json] [--setup]     the camera; --setup installs sshfs (a conversation)
takumi phone copy <file...>                into Pictures › <phone>, never over a file
takumi phone clipboard both-ways [on|off]  each copy across as you copy, or not
takumi phone feature <name> [on|off]       texts, notifications, photos, ring, send, clipboard (hidden)
takumi phone send --copied                 the files copied in Files, a path a line
takumi phone status --json                 + network, signal, features, clipboardBoth; {"daemon":"down"} when KDE Connect is set up but not running
```

Every one takes `--to <phone>` when more than one is paired. Exit statuses:
`texts`, `notifications`, `photos` and `reply` give 0 · 1 the phone did not
answer · 2 usage or no phone paired · 3 not connected · 4 the phone does not
share it (said why); `photos` also 5 sshfs is not installed; `copy` 0 · 1 one
or more did not copy · 2 usage or a file is not there.

`takumi phone texts --json` prints `{thread, who, addresses, last, time, mine,
read, failed, attachments}` a line; with a conversation's number, `{uid, body,
time, mine, failed, from, attachments}`, oldest first. `status --json` adds
`features`: for each of texts, notifications, photos, ring, send and
clipboard, `ok`, `off` (turned off here), `no` (the phone does not offer it)
or `unknown` (not connected).

## How it works

`lib/phone.sh`, read after `lib/share.sh`, talks to `kdeconnectd` over D-Bus
with `busctl --user --auto-start=no`, so nothing starts it behind
`takumi-phone.service`'s back. The interfaces are KDE Connect's own
([kdeconnect-kde](https://invent.kde.org/network/kdeconnect-kde)):

- **What the phone offers**: the device's `loadedPlugins()` (running now) and
  its `supportedPlugins` property (what the phone said it can do). A feature
  is a plugin: `kdeconnect_sms`, `kdeconnect_notifications`,
  `kdeconnect_sftp`, `kdeconnect_findmyphone`, `kdeconnect_share`,
  `kdeconnect_clipboard`; `setPluginEnabled` turns one on or off.
- **The signal**: the `connectivity_report` plugin's `cellularNetworkType`
  and `cellularNetworkStrength` (0 to 4).
- **Texts**: the device's `org.kde.kdeconnect.device.conversations`
  interface. `activeConversations()` is the newest message of each
  conversation the daemon holds; `requestAllConversationThreads()` asks the
  phone for them again. One conversation's messages come only as
  `conversationUpdated` signals after `requestConversation(id, 0, 40)`, so
  `phone_thread` listens with `busctl monitor` while it asks, until
  `conversationLoaded` or six seconds. A message is a struct: event, body,
  addresses, date (ms), type (1 received, 2 sent, 5 failed), read, thread,
  uid, sub id, attachments. Answers go through `replyToConversation`; a daemon
  without it sends to the conversation's one number with `kdeconnect-cli
  --send-sms`. Names come from the vCards the contacts plugin keeps in
  `~/.local/share/kpeoplevcard/kdeconnect-<phone>/`, matched on a number's
  last nine digits.
- **Notifications**: the notifications plugin's `activeNotifications()`, and
  each one's object (`…/notifications/<id>`): `appName`, `title`, `text`,
  `ticker`, `dismissable`, and `dismiss()`.
- **Photos**: the SFTP plugin's `mountAndWait()`, `mountPoint()` and
  `getDirectories()`; the folder it names "Camera pictures", else
  `DCIM/Camera` under the mount. The mount is sshfs, which `takumi phone
  photos --setup` installs from Arch (`pacman -S sshfs`, the password in the
  Core) when it is missing. Copies are written beside the photo as a hidden
  part file first, then moved to a free name with `mv -n`, and keep the
  photo's time (`touch -r`).
- **The clipboard both ways**: the clipboard plugin sends each copy as it is
  made unless `autoShare=false` under `[General]` in
  `~/.config/kdeconnect/<phone>/kdeconnect_clipboard/config`; the plugin reads
  it as it starts, so changing it starts the plugin again. Off, copies stay
  here until sent; what the phone itself sends is the phone's choice.

The window reads `takumi phone status --json` every five seconds, the open
conversation every four, and the notifications every four while the phone
shares them; Photos reads the camera when it opens. `takumi phone open <section>`
writes `$XDG_RUNTIME_DIR/takumi-phone.section` ("section time phone"), which
the window watches. Only `texts` of the phone's commands is in the Palette's
command rows (`commands/palette/index`): "texts" reaches no other phone row.

## Files

```
shell/apps/phone.qml, shell/apps/Phone/          /usr/share/takumi/shell/apps/   the window
default/applications/takumi-phone.desktop       /usr/share/applications/        its app entry: the Palette row "Phone"
default/app-faces/takumi-phone.svg              /usr/share/takumi/app-faces/    its icon
lib/phone.sh                                    /usr/share/takumi/lib/          the work
~/Pictures/<phone>/                             photos copied from the phone
~/.config/kdeconnect/<phone>/kdeconnect_clipboard/config   the clipboard both ways (KDE Connect's own file)
$XDG_RUNTIME_DIR/takumi-phone.section           the section a takumi phone open asked for
```

## Not done

- **Calls.** KDE Connect can say who is calling and mute the music; the Core
  shows the call as the phone's notification, and Phone has no call page.
- **Pictures in texts.** A text with a picture says so; the picture stays on
  the phone.
- **Starting a new conversation.** Answers go to conversations the phone has.
- **An iPhone's texts, notifications and folders.** iOS does not let KDE
  Connect share them; Phone says so in each section.

## Testing

`test/phone` runs on any machine against a fake KDE Connect: `kdeconnect-cli`,
and `busctl` answering for the daemon, a device, its plugins, its texts (as
`activeConversations` and as the signals `busctl monitor` prints), its
notifications and its SFTP mount. It checks the features each phone offers and
why it cannot, texts newest first and one conversation heard on the bus, names
from the phone's contacts, answering (and the older daemon's way),
notifications listed and dismissed, the camera newest first, copies that never
replace a file, the clipboard's setting, the sections `open` writes, the
Palette's rows, and the window's own files: its entry, its icon, its title,
its folder's imports, and red and amber only where they belong.

What needs a real phone, on a running Takumi: pairing from the window with the
code on both screens; the busctl shapes of a real conversation and its
signals; names from real contacts; an answer arriving; dismissing; the SFTP
mount and its camera folder on a real Android phone; thumbnails over Wi-Fi;
the clipboard both ways; an iPhone's sections saying why.
