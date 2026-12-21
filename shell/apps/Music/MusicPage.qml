// Music's one page. One sentence in the window's bar, beside the name. On the left, what plays: its album's
// picture, the song, who and from what, where it is in the song (a hairline that fills, and the two times), the
// four verbs, and what comes next; heard nowhere, it says so in amber with the way to the Audio Deck. Nothing
// playing, the album played last (else the newest) is one tile with Play and Shuffle everything. On the right, a
// line to type on over your albums, each its picture, name and artist; pressing one opens its songs, Esc or "All
// albums" goes back. A song pressed plays its album from there. A narrow window puts what plays above the albums,
// without the picture and what comes next. With no songs at all, one block says where songs come from and opens
// the Music folder. Every mark is a reading (MusicModel.qml). See docs/music.md.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    property var open: null                  // the album whose songs show, or null for every album
    property string words: ""                // what was typed: albums by name, artist or song
    readonly property bool wide: width >= Sizes.stackBelow
    readonly property var now: store ? store.now : ({ playing: false })
    readonly property var song: store ? store.song : null
    // The Music folder has no songs (read, not still reading): the page says where songs come from instead.
    readonly property bool bare: store !== null && !store.reading && store.albums.length === 0

    function find() { if (!bare) { input.forceActiveFocus(); input.selectAll(); } }
    function showAlbum(a, path, takeFocus) {
        open = a;
        if (!a) { if (takeFocus && !bare) grid.forceActiveFocus(); return; }
        const i = a.songs.findIndex(s => s.p === path);
        list.currentIndex = Math.max(0, i);
        if (takeFocus) list.forceActiveFocus();
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }
    function browse(index) {
        if (index < 0 || index >= shown.length) return;
        grid.currentIndex = index;
        showAlbum(shown[index], song ? song.p : "", true);
    }
    function back() {
        if (!open) return;
        const i = shown.findIndex(a => a.id === open.id);
        open = null;
        if (i >= 0) grid.currentIndex = i;
        grid.forceActiveFocus();
    }
    // Play this song straight after the one playing, keeping what plays; with nothing playing, play it.
    function playNext(i) {
        if (!open || i < 0 || i >= open.songs.length) return;
        store.act(["queue", "next", open.songs[i].p]);
    }
    function playTrack(i) {
        if (!open || i < 0 || i >= open.songs.length) return;
        list.currentIndex = i;
        list.forceActiveFocus();
        if (song && song.p === open.songs[i].p) store.act(["pause"]);
        else store.playAlbum(open.id, i);
    }
    Connections {
        target: page.store
        function onAlbumsChanged() {
            if (!page.open) return;
            const path = page.open.songs[list.currentIndex]?.p ?? "";
            const current = page.store.albums.find(a => a.id === page.open.id);
            page.showAlbum(current ?? null, path, list.activeFocus);
        }
    }
    readonly property var shown: {
        if (!store) return [];
        const q = words.trim().toLowerCase();
        if (q === "") return store.albums;
        return store.albums.filter(a => a.title.toLowerCase().includes(q) || (a.artist || "").toLowerCase().includes(q)
                                      || a.songs.some(s => s.t.toLowerCase().includes(q)));
    }
    function said() {
        if (!store) return "";
        if (store.libraryFailed) return Words.tr("Could not read your Music folder");
        if (store.reading && store.albums.length > 0) return Words.tr("Refreshing albums");
        if (song) return (song.a ? Words.tr("{song} by {artist}", { song: song.t, artist: song.a }) : song.t) + (now.paused ? " · " + Words.tr("paused") : "");
        if (store.reading && store.albums.length === 0) return Words.tr("Reading your Music folder");
        if (store.albums.length === 0) return Words.tr("No songs yet");
        return [Words.n(store.albums.length, "{n} album", "{n} albums"), Words.n(store.songs, "{n} song", "{n} songs"), store.span(store.seconds)].join(" · ");
    }

    component Head: Label { micro: true; dim: Style.textMicro }
    component Note: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }
    component Verb: Pressable {
        id: verb
        property string words: ""
        property bool lit: false
        property real widest: page.width
        width: Math.min(verbWords.implicitWidth + Style.stepGroup * 2, widest)
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        raised: true
        selected: lit
        opacity: enabled ? 1 : Style.textFaint
        accessibleName: words
        activeFocusOnTab: true
        FocusRing {}
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
        Label {
            id: verbWords
            anchors.centerIn: parent
            width: Math.min(implicitWidth, verb.width - Style.stepGroup * 2)
            text: verb.words
            font.pixelSize: Style.caption
            color: verb.lit ? Theme.accent : Theme.foreground
            elide: Text.ElideRight
        }
    }
    // An album's picture, or, when it has none, headphones in faint ink on a faint tile (the mark the Core's
    // Now playing shows without a picture): two fifths of the tile, never past 48, so a large tile stays quiet.
    component Cover: Rectangle {
        id: cover
        property string source: ""
        radius: Style.rowRadius
        color: Theme.tint(Style.fillTile)
        clip: true
        Icon {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            name: "headphones"
            size: Math.min(Style.space(48), Math.max(Style.iconSmall, Math.round(Math.min(cover.width, cover.height) * 0.4)))
            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
        }
        Image {
            id: art
            anchors.fill: parent
            visible: status === Image.Ready
            source: cover.source !== "" ? "file://" + cover.source : ""
            sourceSize.width: width
            sourceSize.height: height
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
        }
    }

    // --- The name, the sentence (said()) and Refresh are the window's bar (music.qml) ---
    readonly property Component barActions: Component {
        Verb {
            words: page.store && page.store.libraryFailed ? Words.tr("Try again") : Words.tr("Refresh")
            enabled: page.store !== null && !page.store.reading
            opacity: enabled ? 1 : Style.textDim
            onClicked: page.store.look()
        }
    }

    // --- What plays ---
    Column {
        id: playing
        visible: !page.bare || page.song !== null
        anchors { left: parent.left; top: parent.top }
        width: page.wide ? Math.round((page.width - Style.stepRegionWide) * Sizes.playingShare) : page.width
        spacing: Style.stepGroup

        Cover {
            visible: page.wide && page.song !== null
            width: Math.min(parent.width, Sizes.cover)
            height: width
            source: page.song ? page.song.cover : ""
        }
        Head { text: !page.song ? Words.tr("Nothing playing") : page.now.paused ? Words.tr("Paused") : Words.tr("Playing") }
        Column {
            visible: page.song !== null
            width: parent.width
            spacing: Style.stepHair
            Label {
                width: parent.width
                text: page.song ? page.song.t : ""
                font.pixelSize: Style.display
                tracked: false; font.letterSpacing: Style.display * Style.headingTracking
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Label {
                width: parent.width
                font.pixelSize: Style.body
                dim: Style.textDim
                elide: Text.ElideRight
                text: page.song ? [page.song.a, page.song.b].filter(t => t !== "").join(" · ") : ""
            }
        }
        // Nothing plays: the album played last (else the newest), one press from playing again.
        Pressable {
            id: again
            readonly property var a: page.store ? page.store.again : null
            visible: page.song === null && a !== null
            width: parent.width
            height: againRow.implicitHeight
            color: "transparent"
            radius: Style.rowRadius
            accessibleName: a ? a.title : ""
            onClicked: page.showAlbum(a, "", true)
            Row {
                id: againRow
                width: parent.width
                spacing: Style.stepGroup
                Cover {
                    id: againCover
                    width: page.wide ? Sizes.tile : Sizes.row
                    height: width
                    source: again.a ? again.a.cover : ""
                    opacity: again.pressed ? 0.85 : 1
                }
                // Beside the picture's foot when wide, its middle when narrow. Placed by y, not by anchors: trading
                // a centre anchor for a bottom one holds both for a moment, which fixes the column's height at the
                // wide picture's and leaves that gap under a narrow window's row.
                Column {
                    y: page.wide ? parent.height - height : Math.round((parent.height - height) / 2)
                    width: parent.width - againCover.width - Style.stepGroup
                    spacing: Style.stepHair
                    Label {
                        width: parent.width
                        text: again.a ? again.a.title : ""
                        font.pixelSize: Style.body
                        font.weight: Font.Medium
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Label {
                        width: parent.width
                        text: again.a ? [again.a.artist, again.a.id === page.store.last ? Words.tr("played last") : Words.tr("added last")].filter(t => t !== "").join(" · ") : ""
                        font.pixelSize: Style.caption
                        dim: Style.textFaint
                        elide: Text.ElideRight
                    }
                }
            }
        }
        SeekBar {
            visible: page.song !== null
            width: parent.width
            store: page.store
        }
        // Playing but heard nowhere: no speakers or headphones to play on, or Music muted in the Audio Deck. Said in
        // amber, since it waits on you, with the way to the Deck (takumi music now, quiet), as Radio says it.
        Label {
            id: quietLine
            visible: page.song !== null && (page.now.quiet ?? "") !== ""
            width: parent.width
            // The Deck's name is kept on one line.
            text: (page.now.quiet === "nowhere" ? Words.tr("Nothing can be heard: this computer has no speakers or headphones to play on")
                : Words.tr("Nothing can be heard: Music is muted in the Audio Deck")).replace("Audio Deck", "Audio\u00a0Deck")
            font.pixelSize: Style.body
            color: Theme.waitingText
            wrapMode: Text.WordWrap
        }
        Verb {
            visible: quietLine.visible
            words: Words.tr("Open the Audio Deck")
            onClicked: page.store.openDeck()
        }
        Flow {
            width: parent.width
            spacing: Style.stepItem
            Verb { visible: page.song !== null; words: Words.tr("Back"); onClicked: page.store.act(["back"]) }
            Verb { visible: page.song !== null; words: page.now.paused ? Words.tr("Play") : Words.tr("Pause"); onClicked: page.store.act(["pause"]) }
            // The last song has no next: the button rests, and the line under it says why.
            Verb { visible: page.song !== null; enabled: !page.store.lastSong || page.now.repeat === "all"; words: Words.tr("Next"); onClicked: page.store.act(["next"]) }
            Verb { visible: page.song !== null; words: Words.tr("Stop"); onClicked: page.store.act(["stop"]) }
            // Off, all of it, then this one song: lit in the accent while it repeats, as a chosen thing is.
            Verb {
                visible: page.song !== null
                lit: (page.now.repeat ?? "off") !== "off"
                words: page.now.repeat === "one" ? Words.tr("Repeating this song") : page.now.repeat === "all" ? Words.tr("Repeating all") : Words.tr("Repeat")
                onClicked: page.store.act(["repeat"])
            }
            Verb {
                visible: again.visible
                widest: parent.width
                words: again.a ? Words.tr("Play {album}", { album: again.a.title }) : ""
                onClicked: page.store.playAlbum(again.a.id, 0)
            }
            Verb { visible: page.song === null && page.store !== null && page.store.songs > 0; words: Words.tr("Shuffle everything"); onClicked: page.store.act(["play", "--shuffle"]) }
        }
        Note {
            visible: page.song !== null && (page.now.count > 1 || page.store.lastSong)
            width: parent.width
            // Repeating all, the last song comes round to the first, so it is not "Last song".
            text: (page.store.lastSong && page.now.repeat !== "all" ? Words.tr("Last song") : Words.tr("Song {i} of {n}", { i: page.now.place + 1, n: page.now.count }))
                  + (page.now.shuffle ? " · " + Words.tr("shuffled") : "")
        }
        Note {
            visible: page.song === null
            width: parent.width
            text: Words.tr("It keeps playing with this window closed, and its volume is in the Audio Deck as Music.")
        }
        // What comes next.
        Column {
            visible: page.wide && page.song !== null && (page.now.next ?? []).length > 0
            width: parent.width
            spacing: Style.stepTight
            Head { topPadding: Style.stepItem; text: Words.tr("Up next") }
            Repeater {
                model: (page.now.next ?? []).slice(0, Sizes.nextShown)
                // A song to come, and a cross that takes it out: shown under the pointer or on the keys' focus.
                Item {
                    id: coming
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: Math.max(comingName.implicitHeight, Style.iconSlot)
                    HoverHandler { id: comingHover }
                    Label {
                        id: comingName
                        anchors { left: parent.left; right: takeOut.left; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                        text: coming.modelData.t + (coming.modelData.a !== "" && page.song && coming.modelData.a !== page.song.a ? " · " + coming.modelData.a : "")
                        font.pixelSize: Style.body
                        dim: Style.textDim
                        elide: Text.ElideRight
                    }
                    Pressable {
                        id: takeOut
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: Style.iconSlot; height: Style.iconSlot
                        radius: Style.slotRadius
                        keyboard: true
                        opacity: comingHover.hovered || activeFocus ? 1 : 0
                        accessibleName: Words.tr("Take {song} out of what plays next", { song: coming.modelData.t })
                        onClicked: page.store.act(["queue", "remove", String(page.now.place + 1 + coming.index)])
                        Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, takeOut.hovered ? 1 : Style.textDim) }
                    }
                }
            }
        }
    }

    // --- Your albums, or one album's songs ---
    // No songs yet: where they come from, and the way there.
    Column {
        id: noSongs
        visible: page.bare && page.song === null
        anchors.centerIn: parent
        width: Math.min(page.width, Sizes.measure)
        spacing: Style.stepGroup
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: page.store && page.store.libraryFailed ? Words.tr("Your library is unavailable") : Words.tr("Your Music folder has no songs yet")
            font.pixelSize: Style.title
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            bottomPadding: Style.stepTight
            text: page.store && page.store.libraryFailed ? Words.tr("Check that your Music folder is available and try again.") : Words.tr("Music plays the songs in your Music folder, by album and artist, read from their tags. Copy songs or whole albums into it and they show here.")
            font.pixelSize: Style.body
            dim: Style.textDim
            wrapMode: Text.WordWrap
        }
        Verb { anchors.horizontalCenter: parent.horizontalCenter; words: Words.tr("Open the Music folder"); onClicked: page.store.act(["folder"]) }
    }

    // The shelf runs from under what plays (beside it, when wide) to the page's foot, so the line to type on
    // keeps inside the window's margin.
    Item {
        id: shelf
        visible: !page.bare
        anchors.right: parent.right
        y: page.wide ? playing.y : playing.y + playing.height + Style.stepRegion
        width: page.wide ? page.width - playing.width - Style.stepRegionWide : page.width
        height: page.height - y

        // The line to type on.
        Rectangle {
            id: fieldBox
            width: parent.width
            height: Sizes.field
            radius: Style.fieldRadius
            color: Theme.tint(input.activeFocus ? Style.fillSelected : Style.fillHover)
            border.width: Style.hairline
            border.color: input.activeFocus ? Theme.accent : Theme.tint(Style.lineHair)
            Icon { id: lens; anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter } name: "search"; size: Style.icon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Text {
                anchors { left: lens.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                visible: input.text === ""
                text: Words.tr("An album, an artist or a song")
                color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                font.family: Style.uiFamily
                font.pixelSize: Style.body
                elide: Text.ElideRight
            }
            TextInput {
                id: input
                anchors { left: lens.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                clip: true
                color: Theme.foreground
                selectionColor: Theme.accentTint(Style.fillSelected)
                selectedTextColor: Theme.foreground
                selectByMouse: true
                maximumLength: 80
                font.family: Style.uiFamily
                font.pixelSize: Style.body
                onTextChanged: { page.words = text; page.open = null; }
                Accessible.name: Words.tr("Find an album, artist or song")
                onAccepted: {
                    if (page.shown.length === 1) page.browse(0);
                    else if (page.shown.length) grid.forceActiveFocus();
                }
                Keys.onDownPressed: { if (page.open) list.forceActiveFocus(); else if (page.shown.length) grid.forceActiveFocus(); }
                Keys.onEscapePressed: { text = ""; focus = false; }
            }
        }

        Note {
            anchors { left: parent.left; right: parent.right; top: fieldBox.bottom; topMargin: Style.stepRegion }
            visible: page.store !== null && page.shown.length === 0 && page.open === null
            text: !page.store ? ""
                : page.store.reading ? Words.tr("Reading your Music folder. The first time takes a while; after that only new songs are read.")
                : Words.tr("Nothing in your music is called that.")
        }

        // Every album: its picture, its name, its artist.
        GridView {
            id: grid
            visible: page.open === null
            // The focus ring sits outside a picture, so the clipped view reaches out by its room and pads it back.
            anchors { left: parent.left; right: parent.right; top: fieldBox.bottom; topMargin: Style.stepRegion - room; bottom: parent.bottom }
            anchors.leftMargin: -room
            anchors.rightMargin: -gutter
            leftMargin: room
            topMargin: room
            clip: true
            readonly property int room: Style.focusGap
            readonly property int gutter: page.wide ? Style.stepRegion : Style.stepItem
            readonly property int across: Math.max(1, Math.floor((width - room) / (Sizes.tile + gutter)))
            cellWidth: Math.floor((width - room) / across)
            cellHeight: cellWidth - gutter + Style.stepItem + Style.stepHair * 2 + Style.body * 2 + Style.caption * 2
            model: page.shown
            activeFocusOnTab: activeFocus || count > 0
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) page.browse(currentIndex); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) page.browse(currentIndex); }
            boundsBehavior: Flickable.StopAtBounds
            delegate: Pressable {
                id: tile
                required property var modelData
                readonly property bool on: page.song !== null && page.song.k === modelData.id
                width: grid.cellWidth - grid.gutter
                height: grid.cellHeight - Style.stepItem
                color: "transparent"
                radius: Style.rowRadius
                accessibleName: modelData.title + ", " + modelData.artist
                required property int index
                onClicked: page.browse(index)
                Cover {
                    id: art
                    width: parent.width
                    height: width
                    source: tile.modelData.cover
                    opacity: tile.pressed ? 0.85 : 1
                }
                // Focus is the shell's ring around the picture; what plays is its name in the accent and the dot.
                FocusRing { target: art; shown: grid.activeFocus && tile.GridView.isCurrentItem }
                Rectangle {
                    id: onDot
                    visible: tile.on
                    anchors { left: parent.left; verticalCenter: albumName.verticalCenter }
                    width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                    color: Theme.accent
                }
                Label {
                    id: albumName
                    anchors { left: parent.left; leftMargin: tile.on ? Sizes.dot + Style.stepSnug : 0; right: parent.right; top: art.bottom; topMargin: Style.stepItem }
                    text: tile.modelData.title
                    font.pixelSize: Style.body
                    font.weight: Font.Medium
                    color: tile.on ? Theme.accent : Theme.foreground
                    elide: Text.ElideRight
                }
                Label {
                    anchors { left: parent.left; right: parent.right; top: albumName.bottom; topMargin: Style.stepHair }
                    text: [tile.modelData.artist, tile.modelData.year ? String(tile.modelData.year) : ""].filter(t => t !== "").join(" · ")
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                    elide: Text.ElideRight
                }
            }
        }

        // One album: what it is, its verbs, its songs.
        Item {
            id: album
            visible: page.open !== null
            anchors { left: parent.left; right: parent.right; top: fieldBox.bottom; topMargin: Style.stepRegion; bottom: parent.bottom }
            readonly property var a: page.open

            Row {
                id: albumHead
                width: parent.width
                spacing: Style.stepBlock
                Cover {
                    id: small
                    width: Sizes.tile * 0.66
                    height: width
                    source: album.a ? album.a.cover : ""
                }
                Column {
                    width: parent.width - small.width - Style.stepBlock
                    spacing: Style.stepSnug
                    AppAction {
                        id: allAlbums
                        flat: true
                        width: backWords.implicitWidth + Style.stepItem * 2
                        height: backWords.implicitHeight + Style.stepTight * 2
                        accessibleName: backWords.text
                        onClicked: page.back()
                        Label { id: backWords; anchors.centerIn: parent; text: Words.tr("‹ All albums"); font.pixelSize: Style.caption; color: Theme.withAlpha(allAlbums.ink, Style.textDim) }
                    }
                    Label {
                        width: parent.width
                        text: album.a ? album.a.title : ""
                        font.pixelSize: Style.title
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Label {
                        width: parent.width
                        text: album.a ? [album.a.artist, album.a.year ? String(album.a.year) : "", Words.n(album.a.songs.length, "{n} song", "{n} songs"),
                                         page.store.span(album.a.seconds)].filter(t => t !== "").join(" · ") : ""
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                        elide: Text.ElideRight
                    }
                    Row {
                        spacing: Style.stepItem
                        Verb { words: Words.tr("Play"); onClicked: page.store.playAlbum(album.a.id, 0) }
                        Verb { words: Words.tr("Shuffle"); onClicked: page.store.shuffleAlbum(album.a.id) }
                    }
                }
            }

            ListView {
                id: list
                // Room for the focus ring around the first and last rows, inside the clip.
                anchors { left: parent.left; right: parent.right; top: albumHead.bottom; topMargin: Style.stepRegion - room; bottom: parent.bottom }
                anchors.leftMargin: -room
                anchors.rightMargin: -room
                topMargin: room
                bottomMargin: room
                leftMargin: room
                rightMargin: room
                readonly property int room: Style.focusGap
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: album.a ? album.a.songs : []
                activeFocusOnTab: activeFocus || count > 0
                // Shift+Enter plays the selected song next instead, keeping what plays.
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) { if (event.modifiers & Qt.ShiftModifier) page.playNext(currentIndex); else page.playTrack(currentIndex); } }
                Keys.onEnterPressed: event => { if (!event.isAutoRepeat) { if (event.modifiers & Qt.ShiftModifier) page.playNext(currentIndex); else page.playTrack(currentIndex); } }
                delegate: Pressable {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool on: page.song !== null && page.song.p === modelData.p
                    width: list.width - list.room * 2
                    height: Sizes.row
                    radius: Style.rowRadius
                    accessibleName: modelData.t
                    onClicked: page.playTrack(index)
                    // Focus is the shell's ring; what plays is its dot and its name in the accent, nothing more.
                    FocusRing { shown: list.activeFocus && row.ListView.isCurrentItem }
                    // The playing song's mark, else its number.
                    Rectangle {
                        visible: row.on
                        x: Style.stepItem + (Sizes.number - Sizes.dot) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                        color: Theme.accent
                    }
                    Label {
                        id: num
                        visible: !row.on
                        x: Style.stepItem
                        width: Sizes.number
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: row.modelData.n ?? String(row.index + 1)
                        font.pixelSize: Style.micro
                        font.family: Style.monoFamily
                        dim: Style.textFaint
                    }
                    // Play next: shown while something else plays, under the pointer or on the row the keys chose.
                    Pressable {
                        id: soon
                        readonly property bool offered: page.song !== null && !row.on
                        visible: offered && (row.hovered || hovered || (list.activeFocus && row.ListView.isCurrentItem))
                        anchors { right: span.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        width: soonWords.implicitWidth + Style.stepGroup * 2
                        height: Sizes.verb
                        radius: Math.min(height / 2, Style.buttonRadius)
                        raised: true
                        accessibleName: Words.tr("Play {song} next", { song: row.modelData.t })
                        onClicked: page.playNext(row.index)
                        Label { id: soonWords; anchors.centerIn: parent; text: Words.tr("Play next"); font.pixelSize: Style.caption }
                    }
                    Label {
                        anchors { left: parent.left; leftMargin: Style.stepItem * 2 + Sizes.number; right: soon.visible ? soon.left : span.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        text: row.modelData.t + (row.modelData.a !== "" && album.a && row.modelData.a !== album.a.artist ? " · " + row.modelData.a : "")
                        font.pixelSize: Style.body
                        font.weight: row.on ? Font.Medium : Font.Normal
                        color: row.on ? Theme.accent : Theme.foreground
                        elide: Text.ElideRight
                    }
                    Label {
                        id: span
                        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: page.store.clock(row.modelData.s)
                        font.pixelSize: Style.caption
                        font.family: Style.monoFamily
                        dim: Style.textDim
                    }
                }
            }
        }
    }
}
