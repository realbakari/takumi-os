# Vault

Vault keeps your logins and the sign-in codes a second step asks for, makes
new passwords, and seals a copy of it all into one file. It is a window of its
own (`shell/apps/vault.qml`, opened by `takumi vault open` or the Palette's
**Vault** row), and every part of it is a command.

## What it does

**Logins.** A login is a name, who you are there, a password, and if you like
its address, a note and its sign-in code's key. In the window a login opens in
place: the password is dots until you press **Show** (and goes back to dots
after 20 seconds), and each line has a **Copy**. Taking a login out asks first
and is not undone.

The window keeps the same margin as every Takumi app, 28 pixels on each side,
with the four pages named in its bar: **Logins**, **Codes**, **New
password** and **Backup** (Ctrl+1 to 4). In a form each line keeps its name
above it. Feedback has its own line beneath
the bar, kept in place when there is nothing to say, so the page never moves as
a notice comes and goes. The Backup page and both entry forms scroll when the window is short. Sign-in keys are masked while editing. Leaving a form
clears its secret fields and associated site and account details, including when
switching from manual code entry to scanning a QR code. Switching tabs or leaving the window hides revealed
passwords and backup keys, including a reply that has not arrived yet.
While Vault saves a login or code, its form waits for confirmation. A failed
save leaves the fields intact and shows the reason below the bar.

**Codes.** The six digits (or eight, if the site says so) an authenticator app
would show: [RFC 6238](https://www.rfc-editor.org/rfc/rfc6238), SHA-1, SHA-256
or SHA-512, any period. Add one by pasting the key under a site's QR code, its
`otpauth://` address, or with **Read its QR code on the screen**, which lets
you drag over the code (`slurp`, `grim`, `zbarimg`). Pressing a row copies its
code; the ring is how long it lasts. A code whose key is gone, or makes no
code, says so on its row instead of waiting for digits. The cross that takes a
code out shows on the row in use. A code Vault already keeps (the same key,
made into codes the same way) is not kept twice.

**New password.** 20 characters unless you say (8 to 64), each drawn evenly
from the kernel's random bytes; the page says how many guesses that is.

**Backup.** `takumi vault export` writes every login and code, passwords and
keys too, into one file sealed with [age](https://github.com/FiloSottile/age).
See "The sealed copy" below.

**From the Palette.** Type a login's name: "Copy Example Bank's password" and,
when it has one, "Copy Example Bank's code" (`commands/palette/vault`). The
rows hold names only; the secret is read when you choose one.

**From Ask or an agent.** After approval, `takumi vault request login example.org`
opens the filtered login list. Use `code Example` to view matching sign-in
codes or `new` to open the generator. Only a service name belongs in the
request. It can appear in history. The agent receives a window status and
cannot tell which records matched. You choose what to copy in Vault. A
request leaves an unsaved login or code intact and reports that the editor
is busy. A search match does not establish a site's identity.

## Where secrets are

| What | Where |
|---|---|
| The list: names, addresses, notes, a code's site and account | `~/.config/takumi/vault/vault.json`, mode 600 |
| Each password, each code's key, the copy's key | the login keyring, through `secret-tool` (`service takumi-vault`, `id`, `kind`) |
| The same, when no keyring answers | `~/.config/takumi/vault/secrets/<id>.<kind>`, mode 600; the window says so |

The list never holds a secret. A secret never appears in a command's
arguments, where any program on the computer could read it: it goes in and out
on standard input and output, and `test/vault` checks every argument the
commands pass. A copied password or code is marked sensitive, so the clipboard
history does not keep it, and is cleared after 30 seconds if it is still what
the clipboard holds.

The first Vault kept one file, secrets and all, at
`~/.local/share/takumi/vault.json`. That folder is Takumi's own checkout, which
an update replaces. Any command that reads the list moves that file: each
secret to the keyring first, then the list to its new place, and only then is
the old file removed.

## The sealed copy

```
takumi vault export [file]     one sealed file; "Takumi Vault <date>.age" in Documents unless you say
takumi vault key               makes the key when there is none; never prints it
takumi vault key show          prints the key, one line, to write down
takumi vault key use           takes a key on standard input, on the computer a copy is going to
takumi vault import <file>     joins a copy to this Vault; an entry both have becomes the copy's
takumi vault import --key-on-stdin <file>
                               the same, opened with another computer's key given on standard input
```

The copy is sealed to a key made on this computer and kept in the keyring.
age's keys are post-quantum: a hybrid of ML-KEM-768
([FIPS 203](https://csrc.nist.gov/pubs/fips/203/final)) and X25519, so the
copy stays shut both to today's computers and to a quantum computer of later
years. That matters for a copy more than for anything else in Vault: a sealed
file can be taken today and kept until it can be opened.

Everything else in Vault is protected by symmetric encryption only (the
keyring's, and the disk's, which is always encrypted), and a quantum computer
does not break that; it only halves the strength of the key, which is why
256-bit keys are used. There is no key exchange anywhere in Vault except the
copy's, so the copy is the one place the post-quantum change reaches.

Nothing readable touches the disk while a copy is made or opened. To move to
another computer: carry the file, run `takumi vault key use` there and type
the key, then `takumi vault import`. To bring in a copy made elsewhere without
giving up this computer's own key, give its key to `import --key-on-stdin`
instead: it opens that copy only, and this computer's key, which opens its own
copies, stays as it was. The window's **Bring it in** does that when a key is
typed beside the file.

## The commands

`takumi vault generate [length] [--no-symbols]` is the only one meant for the
Palette ("Make a password"). The rest are what the window runs: `list` (JSON,
no secrets), `codes` (the codes now, and how long each lasts), `show`, `copy`,
`save` and `add-code` (JSON on standard input), `remove`, `scan`, `clip`,
`open [logins|codes|new|copy]`.

## What it leaves out

- **SSH keys.** The first Vault listed them; `ssh-agent` and the keyring
  already keep them, and a second list could only disagree with the first.
- **Word passphrases.** The first Vault drew from 89 words, about 32 bits for
  five of them. A random password of 20 characters is about 128.
- **A lock of its own.** Vault opens when you are signed in, as the keyring
  does. The lock screen is the lock.
- **Sync.** A sealed copy is carried by hand. Nothing is sent anywhere.

## Tests

`test/vault` runs the commands against a fake keyring, clipboard and age: what
is kept and changed, RFC 6238's test values, the clipboard's mark and clearing,
the move from the old file, a copy out and back, the file fallback, and that
no secret is in any argument.
