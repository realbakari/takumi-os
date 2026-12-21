# Music

The songs in your Music folder, by album and artist, played by [mpv](https://mpv.io/manual/stable/). A song
plays on its own, so it keeps playing with the window closed, and its volume is in the Audio Deck as "Music"
([deck.md](deck.md)). Music and [Radio](radio.md) take turns: one starting stops the other.
With [mpv-mpris](https://github.com/hoyon/mpv-mpris) (in the desktop's packages) mpv speaks MPRIS, so the
media keys play, pause and skip it and the Core shows it as what is playing, as for any player.

## What it does

```
takumi music                          what is playing
takumi music <words…>                 play the album, artist or song the words name
takumi music play [--shuffle] [--album <id> [--from <n>] | --artist <name> | file… | words…]
                                      play; nothing named plays everything, shuffled, or plays on when paused
takumi music pause                    pause, or play on
takumi music next                     the next song
takumi music back                     the song from its start, or the one before in its first three seconds
takumi music seek <seconds>           jump to a whole second while playing or paused
takumi music repeat [off|all|one]     repeat what plays, or the one song; nothing named, the next of the three
takumi music queue next <file…>       play songs straight after this one, in order, keeping what plays
takumi music queue add <file…>        put songs at the end of what plays
takumi music queue remove <place>     take out the song at a place in what plays (0 first), never the one playing
takumi music stop                     stop
takumi music list [--json]            read what changed, then the albums (the window reads --json)
takumi music folder                   open the Music folder in Files, made first if it is not there yet
takumi music open [file…]             open Music and play the selected local audio files, in order
takumi music now                      what the window reads every second, as JSON (hidden)
```

Words find, in this order, an album by its name (the whole name first, then part of it), an artist, then a
song, which plays on through the rest of its album. "Play music", "Pause music", "Next song" and "Previous
song" are Palette rows too.

| Command | Exit |
|---|---|
| `play` | 0 playing · 1 mpv missing, or nothing matched · 2 usage · 3 no songs in the Music folder |
| `pause`, `back`, `seek` | 0 · 1 nothing is playing · 2 usage |
| `next` | 0 · 1 nothing is playing, or this is the last song · 2 usage |
| `repeat` | 0 · 1 nothing is playing · 2 usage |
| `queue` | 0 · 1 nothing is playing, or no song at that place · 2 usage · 4 a file is not there |
| `list` | 0 · 1 ffprobe is missing and nothing was read before · 2 usage |
| `folder` | 0 · 1 the folder could not be made · 2 usage · 3 no app opens folders |

## Opening a download

Music is the initial audio player. Opening files from Downloads queues them in selection order
without copying them to the Music folder. A missing or unreadable file or a line break in a name
rejects the selection before playback changes. For files outside the index, Music shows the filename
without its extension. Opening Music without files leaves playback alone.

Existing homes move from the previous four stock Celluloid audio associations only when that
set is unchanged. A customised audio selection is left alone. Choose another player through
`takumi app default music`. Video still opens in Celluloid.

## The library

Every song in the Music folder (`xdg-user-dir MUSIC`, else `~/Music`) and the folders in it, except hidden
ones: MP3, FLAC, M4A, AAC, Ogg, Opus, WAV, AIFF, WMA, APE and MKA. Saved sounds (`takumi video save
--sound`) and voice memos (`takumi voice memo`) land there too, so they show as albums of their own.

A song is read once, by [ffprobe](https://ffmpeg.org/ffprobe.html): its title, artist, album artist, album,
track, disc, year and length, from its tags in any case and in its container or its stream. It is read again
only when its file's time or size changes; a song gone leaves the library. Looking again is one pass of jq
over the index and the folder, so opening Music after the first time reads nothing but what is new. The
first time, on a big library, takes a while, and the window says so.

A song without tags takes its name from its file ("03 - Blue in Green.flac" is "Blue in Green", track 3), its
album from its folder and its artist from the folder above (Artist/Album/song). An album is its album
artist, else its artist, and its name; an album whose songs have different artists and no album artist is
"Various artists".

An album's picture is the image in its folder called cover, folder, front or album (JPEG, PNG or WebP), else
the picture inside its first song, made once into a 480 pixel square JPEG in the cache by ffmpeg. An album
with neither is drawn as headphones in faint ink on a faint tile, and is not looked at again. Nothing leaves this
computer.

## The window

One sentence in the window's bar, beside its name: "38 albums · 412 songs · 26 h 3 min", or, while one
plays, "So What by Miles Davis" (the song alone when its file names no artist).

**What plays**, on the left: its album's picture, the song's name large, who and from what album, a hairline
that fills in the accent as the song goes (grey while paused) with where it is and how long it is in figures
that keep their width, then Back, Pause, Next, Stop and Repeat, "Song 2 of 5 · shuffled", and the next five
songs. Repeat goes from off to all of it ("Repeating all") to the one song ("Repeating this song") and off
again, in the accent while it repeats; it holds for what plays, and a new album starts with it off. Each of
the next five songs has a cross, under the pointer or on the keys' focus, that takes it out of what plays.
On the last song Next rests and the line under it says "Last song", unless it repeats all of it; `takumi
music next` there says "This is the last song" and exits 1.
Playing but heard nowhere, it says so in amber under the track, as Radio does, with **Open the Audio Deck**:
"Nothing can be heard: this computer has no speakers or headphones to play on" when mpv plays on no output
PipeWire has (or on PipeWire's Dummy Output, its stand-in when it found no sound card), or "Nothing can be
heard: Music is muted in the Audio Deck" when Music's own stream is muted or at nothing.
Click or drag the track to preview a position and release to seek. A song change during
a drag cancels the seek. With the track focused, the left and right arrows move five seconds
and Home and End go to the beginning or the last full second. Seeking preserves pause.
With nothing playing there is no empty picture: the album played last (else the one added last) is one
tile with its name and artist, and **Play** that album and **Shuffle everything** under it, then a line saying
the music keeps playing with the window closed. Pressing the tile opens its songs. The album played last is
kept in `~/.local/state/takumi/music/last-album` by `takumi music play`.

**Your albums**, on the right: a line to type on (Ctrl+F), then every album as its picture, its name and its
artist and year, by artist, then year. Typing keeps the albums whose name, artist or a song matches; Enter
opens the one left. The album playing has its name in the accent, after the accent's dot; keyboard focus is
the shell's focus ring around a picture or a song, so it never reads as "playing". Pressing an album
opens its songs: its picture, name, artist, year, how many songs and how long, Play and Shuffle, then its
songs by disc and track, their numbers and lengths in figures. A song pressed plays the album from there;
the playing one is marked with the accent's dot and its name in the accent, and pressing it pauses. While
something plays, a song under the pointer, or the one the keys chose, offers **Play next**, which puts it
straight after the song playing and keeps the rest; Shift+Enter does the same from the keys. Esc or
"‹ All albums", a Tab stop of its own, goes back.

Refresh or Ctrl+R reads the library again without stopping playback. An album still in the library
stays open. The selected song follows its file if the order changes. A failed read keeps the previous
albums and offers Try again. Down from search moves into the results. Arrow keys move through albums
and songs. Enter opens the album or starts the selected song, and toggles pause on the playing song.

With no songs in the Music folder, the page says so in place of both: Music plays the songs in your Music
folder, by album and artist, from their tags; copy songs or whole albums into it and they show here; and
"Open the Music folder" runs `takumi music folder`. While it is empty the folder is looked at again every
five seconds, so songs copied in show without reopening the window.

A narrow window puts what plays above the albums, without the picture and what comes next. Space pauses;
Ctrl+W closes the window and leaves the music playing.

## How it plays

`takumi music play` writes the queue, a path a line, to `$XDG_RUNTIME_DIR/takumi/music/queue.txt` and starts
mpv on its own with `--playlist` and `--playlist-start`, `--shuffle` when asked, `--audio-client-name=Music`
and its JSON IPC on `$XDG_RUNTIME_DIR/takumi/music/mpv.sock`. Pause, next, back and what plays are mpv
commands and properties over that socket (`pause`, `playlist-next` with `strict`, `playlist-prev`, `seek`,
`time-pos`, `duration`, `playlist-pos`, `playlist`, `loop-playlist` and `loop-file` for repeat, `loadfile` with
`append` then `playlist-move` for play next, `playlist-remove`, and `current-ao`, `ao-mute` and `ao-volume` for whether
it can be heard, with `wpctl inspect` for the Dummy Output), several in one connection, each answered by its
`request_id`. `takumi music now` says it as `quiet`: "" heard, "nowhere" or "muted".

## Testing

`test/music` runs on any machine with jq and python3, against a fake ffprobe that reads a song's tags from a
file beside it, a fake ffmpeg that makes pictures and a fake mpv that answers on its socket: tags in any case
and in the stream, names from files and folders, hidden folders and other files left out, pictures from the
folder and from the song, a second look that reads only what changed, an album, an artist, a song and a file
played, everything shuffled, pause, next, back and stop, next refused on the last song, repeat off, all and
one, songs played next in order, added at the end and taken out (never the one playing), quiet as nowhere
(another output, or the Dummy Output through a fake wpctl) and as muted, the album played last kept, the
list's words ("1 song", "18 min"), the radio stopped when music starts, and that the
window runs nothing but takumi and uses only the shell's sizes and colours.

## Not yet

- Playlists of your own, and a song's place remembered across a restart.
