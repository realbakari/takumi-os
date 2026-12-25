pragma Singleton
// Every size, alpha and duration in the shell. Nothing else holds a pixel number. See docs/shell.md.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: style

    // Base type size. ~/.config/takumi/shell.toml: [ui] font_size = 13
    property real fontBase: 13
    readonly property real fontScale: fontBase / 13
    // Sizes scale with the font, so a larger text size gives a roomier shell, not a cramped one.
    function space(px) { return Math.max(1, Math.round(px * fontScale)); }
    function spaceReal(px) { return px * fontScale; }

    // Type. One family for the interface, one for data and code. The sizes follow a ramp (micro 12, caption 13, body
    // 14, a row's title 15, a title 18, a heading and the field 20, the one large size 28), never under 12 and never bold: weight 600
    // carries emphasis, in sentence case, as Windows' type ramp does for legibility
    // (https://learn.microsoft.com/windows/apps/design/signature-experiences/typography).
    property string uiFamily: "Inter"            // words: a font. shell.toml font_ui (takumi font set ui)
    property string monoFamily: "JetBrains Mono" // words: a font. shell.toml font_mono
    readonly property string cjkFamily:  "Noto Sans CJK JP"   // words: a font. The emblem's one glyph
    readonly property int micro:    space(12)     // small labels: kinds, sections, keys, scales, counts in a pill
    readonly property int caption:  space(13)     // a row's second line, meta, hints: read, so a step above micro
    readonly property int body:     space(14)
    readonly property int subtitle: space(15)     // a row's title
    readonly property int title:    space(18)     // a card's title, a window's name
    readonly property int heading:  space(20)     // a surface's name: Quick settings, a page of setup; what you type into the Palette
    readonly property int display:  space(28)     // the one large size: the number that matters
    readonly property real microTracking: 0.028   // em, for small labels
    readonly property real bodyTracking: -0.008
    readonly property real headingTracking: -0.022 // em, titles at 20 px and above
    readonly property int skyClock: space(92)
    readonly property int skyDial: space(284)
    readonly property real displayTracking: -0.055 // em, for the lock clock
    // tracking(px): the letter spacing, in em, that Inter is drawn for at that size, from its dynamic metrics
    // (https://rsms.me/inter/dynmetrics/): about 0 at 12, −0.006 at 14, −0.009 at 15, −0.017 at 20, −0.021 at 28.
    // Each size gets its own, so a heading is as tight as a heading and a caption as open as a caption.
    function tracking(px) { return -0.0223 + 0.185 * Math.exp(-0.1745 * px / Math.max(0.5, fontScale)); }
    // Inter's display cut, drawn for large sizes, for the one large size and above; another font keeps its own.
    function familyFor(px) { return px >= display && uiFamily === "Inter" ? "Inter Display" : uiFamily; }

    // Spacing steps. Gaps come from this scale; 8 is the default, 20 and 28 only between regions.
    readonly property int stepHair:       space(2)
    readonly property int stepTight:      space(4)
    readonly property int hintPast:       stepHair * 2              // where a field's hint begins: past the caret, with as much again between them
    readonly property int stepSnug:       space(6)
    readonly property int stepItem:       space(8)    // the default gap
    readonly property int stepGroup:      space(12)
    readonly property int stepBlock:      space(16)
    readonly property int stepRegion:     space(20)   // between regions only
    readonly property int stepRegionWide: space(28)

    // Geometry.
    readonly property int niriGap:        10          // unscaled niri layout gap (defaults.kdl)
    readonly property int gap:            space(10)   // niri's layout gap; the Core floats by this much
    readonly property int hairline:       1
    readonly property int barHeight:      space(46)   // an app window's bar, its page header: as tall as a GTK header
    readonly property int coreHeight:     space(52)   // the Core at rest: a capsule, its radius half of this
    readonly property int coreRadius:     space(26)
    readonly property int coreOpenRadius: space(24)   // concentric outer curve; nested radii subtract their inset
    readonly property int coreOpenWidth:  space(640)
    readonly property int coreOpenMin:    space(200)
    readonly property int coreOpenMax:    space(500)
    readonly property int keysWidth:      space(680)  // the native shortcut cheat sheet
    readonly property int fadeEdge:       space(26)   // soft top fade on scrolling lists
    readonly property int corePadLeft:    space(10)   // the emblem sits as far from the edge as from top and bottom
    readonly property int corePadRight:   space(18)
    readonly property int faceSpacing:    space(16)
    readonly property int field:          space(56)   // the Palette's query, the password field: what you type is the subject
    readonly property int fieldHeight:    space(40)   // a line an app types on (Parts/TypeBox.qml)
    readonly property int fieldCompact:   space(32)   // beside other controls
    readonly property int fieldTall:      space(48)   // the one line a page is for, in larger type
    readonly property int fieldRadius:    space(14)   // concentric with coreOpenRadius (24) at 10 px inset
    readonly property int planRow:        space(36)
    readonly property int threadRow:      space(24)   // a step a conversation has taken, above its row
    readonly property int threadSteps:    5           // as many as the thread keeps; older ones leave
    readonly property int threadNode:     space(7)
    readonly property int rowHeight:      space(44)
    readonly property int rowHeightCompact: space(38) // a row while browsing: its title alone
    readonly property int rowGap:         space(2)
    readonly property int sectionHeight:  space(26)   // a group's name over its rows in the Palette
    readonly property int rowRadius:      space(12)   // concentric with coreOpenRadius (24) at 12 px inset
    readonly property int buttonRadius:   space(10)   // every text button (Parts/AppAction.qml); capsules are the Core's
    readonly property int iconSlot:       space(30)
    readonly property int appCell:        space(76)  // an app tile on the empty Palette: its icon, its name, the same room over and under,
    readonly property int appCellFull:    space(96)  // and in the grid of every app, where a long name has two lines
    readonly property int appIcon:        space(44)
    readonly property int appColumns:     6
    // Another maker's icon on Takumi's plate (Parts/AppIcon.qml): the plate's margin and corner, the same box as
    // Takumi's own tiles (default/app-faces/tile.svg: 4 and 15 on the 64 grid), and how far in the maker's
    // canvas sits, as shares of the icon's box: two thirds of it, about the 80% keyline of the plate once the
    // maker's own margins are counted; a little more under plateSmall, where every pixel of the logo counts.
    readonly property real platePad:      0.0625
    readonly property real plateRadius:   0.234
    readonly property real plateInset:    0.17
    readonly property real plateInsetSmall: 0.12
    readonly property int plateSmall:     32
    readonly property int themeColumns:   3           // maximum columns in the theme gallery
    readonly property int themeChip:      space(8)
    readonly property int themePill:      space(26)   // one filter: its word and its count
    readonly property int emojiColumns:   9           // visual Emoji picker grid
    readonly property int emojiCell:      space(62)
    readonly property int emojiGlyph:     space(26)
    readonly property int previewSlotWidth: space(50)
    readonly property int slotRadius:     space(8)
    readonly property int checkBox:       space(18)   // the one check box (Parts/CheckBox.qml)
    readonly property int menuPad:        space(6)    // inside the one menu card (Parts/Popover.qml)
    readonly property int menuRadius:     space(14)   // concentric with slotRadius rows at menuPad
    function concentric(outer, inset) { return Math.max(space(4), outer - inset); }
    readonly property int icon:           space(18)
    readonly property int iconSmall:      space(15)
    readonly property int emblemSmall:    space(16)
    readonly property int emblemCore:     space(32)   // in the Core at rest
    // The Core at rest: its type, icons, and the place a window's title and a song have. The place stays as wide
    // whatever they say, so a page that renames itself never moves the Core; each has a least it is worth showing at.
    readonly property int restText:       space(14)
    readonly property int restTime:       space(15)
    readonly property int restLogo:       space(24)   // an agent's own icon there, on its plate
    readonly property int restTag:        space(72)   // a word before a reading's figure: a city, an agent
    readonly property int restSmall:      space(12)
    readonly property int restIcon:       space(18)
    readonly property int restAppIcon:    space(30)
    readonly property int restSlot:       space(26)   // a workspace's number
    readonly property int restTitle:      space(200)
    readonly property int restMedia:      space(180)
    readonly property int restName:       space(150)  // an app's own name, and the app that records you
    readonly property int restWorking:    space(240)  // what a command or Hands is doing now
    readonly property int restLeast:      space(56)
    readonly property int besideSong:     space(120)  // the song's name at the end of a notice (Core/Beside.qml)
    readonly property int besideWide:     space(900)  // a screen this wide has room for that name; one of besideLeast, for the marks and the time
    readonly property int besideLeast:    space(560)
    readonly property int restMark:       space(32)   // a window's mark on the strip: its slot
    readonly property int restMarkIcon:   space(16)   // and the app's icon in it, smaller than the app you are in
    readonly property int restMarkFace:   space(30)   // the same icon on its plate (Parts/AppIcon.qml): the logo has room to breathe
    readonly property int restMarks:      7           // marks the capsule holds before the rest are counted at its ends
    readonly property int switchCellWidth:  space(136) // a window Super+Tab goes through (Core/Switcher.qml): its icon, its name, what is in it
    readonly property int switchCellHeight: space(132)
    readonly property int switchIcon:     space(60)
    readonly property int menuWidth:      space(280)  // a window's menu above its mark
    readonly property int menuRow:        space(36)
    readonly property real workZoom:      0.22       // niri's overview zoom: the same number as in defaults.kdl (Core/Work.qml)
    readonly property int workNames:      space(236)  // the names beside the workspaces
    readonly property int workCard:       space(360)  // an agent's steps, on the other side
    readonly property int workTop:        space(32)   // over the headline
    readonly property real workDim:       0.62        // the ground over the Sky while your work shows
    readonly property int handleHeight:   space(36)   // a floating window's handle, in the gap above it (Core/Handle.qml)
    readonly property int handleControl:  space(24)   // its controls: inset 6 px, so their curve matches the bar's
    readonly property int handleWords:    space(220)
    readonly property int messageRow:     space(52)   // a message: its title and first line
    readonly property int emblemLock:     space(34)   // on setup's pages
    readonly property real emblemRadius:  0.28   // of its size
    readonly property real emblemGlyph:   0.74   // the glyph's height as a share of the tile
    readonly property int lockAvatar:     space(68)   // circular profile picture on the Lock and login screen
    readonly property int lockLine:       space(360)  // the line the password is typed on: as long as the start screen's
    readonly property int lockSlot:       space(44)   // the room on it, for the dots and the word
    readonly property int lockEdge:       space(28)   // what stands at the screen's edges, from them
    readonly property int lockDots:       12          // as many dots as the field holds beside its arrow; a longer password shows no more
    readonly property int cardHeight:     space(196)  // a card in the open Core (sharing Wi-Fi)
    readonly property int approvalWidth:  space(520)  // the Core asking for your password
    readonly property int qrTile:         space(168)
    readonly property int qrRadius:       space(14)
    // Quick settings and Today, the Core's other two open shapes, and the word above the Core at rest.
    readonly property int deckWidth:      space(440)  // every panel: Quick settings and the ones that grow from it, Everything today
    readonly property int deckHead:       space(34)   // a panel's first line (Core/DeckHead.qml)
    readonly property int deckButton:     space(28)   // its way back and its buttons (Core/DeckButton.qml)
    readonly property int todayWidth:     space(372)  // Today, as wide as a month asks
    readonly property int canvasHeight:   space(168)  // the screens' map in the Display deck: room to drag one round another
    readonly property int historyHeight:  space(64)   // the battery's last day in Quick settings
    readonly property int solarHeight:    space(132)  // the day's arc in Today: its heading, the arc, the two times under it
    readonly property int solarPath:      space(74)   // the arc alone: the sun's path over and under the horizon
    readonly property int solarOrb:       space(11)
    readonly property int parallaxStep:   space(18)   // Strip-coupled Sky midground shift per column
    readonly property int parallaxMax:    space(42)
    readonly property int switchColumns:  4           // Quick settings' switches: two rows of four discs
    readonly property int switchDisc:     space(48)
    readonly property int switchCell:     space(86)   // the disc, its name and what it is doing
    readonly property int tileRadius:     space(14)   // harmonised concentrically inside coreOpenRadius (24)
    readonly property int tileGap:        space(8)
    readonly property int iconDisc:       space(34)   // the round field a switch's icon sits in
    readonly property int levelHeight:    space(34)   // the sound and brightness levels
    readonly property int dayCell:        space(32)   // a day in Today's month
    readonly property int peekWidth:      space(560)  // the word above a mark, at most
    readonly property int peekHeight:     space(28)
    readonly property int coreSurface:    space(640)  // the Core's surface: fits Quick + Brightness + NowPlaying without clipping
    // The setup disc's screen (shell/setup.qml): the glass the questions sit in, its type, its lists.
    readonly property int setupWidth:     space(600)
    readonly property int setupPad:       space(36)
    readonly property int setupRadius:    space(26)
    readonly property int setupTitle:     display     // one large size per screen
    readonly property int setupList:      space(276)  // six rows of choices
    readonly property int setupButton:    space(44)
    readonly property int setupCode:      space(28)   // the recovery code's digits
    readonly property int setupBar:       space(6)    // the install's progress line
    readonly property int setupDot:       space(6)    // the questions, as dots under the glass

    // Alphas: the foreground over the surface. One set serves light and dark.
    readonly property real coreFill:      0.94    // at rest, over the sky
    readonly property real coreFillOpen:  0.985   // open over windows: their edges must not show through
    // With a GPU, niri blurs what is behind the Core (ext-background-effect, through Quickshell's
    // BackgroundEffect), so the body can be glass: the blur keeps words readable over any window.
    // Adaptive tint raises opacity on light themes: their ink is the softer, so at rest over a black sky
    // (blur keeps the average) the faintest theme, kanagawa-lotus, still reads its words at 4.5:1 at 0.88.
    property string glassTint: "adaptive"         // shell.toml: glass_tint = "adaptive" | "tinted" | "clear"
    readonly property real glassFill:     0.72
    readonly property real glassFillOpen: 0.84
    function glassAlpha(open, lightMode) {
        if (glassTint === "tinted") return open ? (lightMode ? 0.94 : 0.91) : (lightMode ? 0.92 : 0.82);
        if (glassTint === "clear")  return open ? (lightMode ? 0.82 : 0.74) : (lightMode ? 0.68 : 0.60);
        return open ? (lightMode ? 0.90 : glassFillOpen) : (lightMode ? 0.88 : glassFill);
    }
    // The time of day in the glass (Core.qml, Look/Sky.js tone()): the body takes this much of the phase's light,
    // amber at dawn, cold under the moon, held at the surface's own brightness so every ink level keeps its
    // contrast. Taken once per palette applied, never per frame. Only where the Core is glass: the high-contrast
    // themes and glass off keep their plain surface. No rim follows the sun: the material has no sheen.
    readonly property real skyTint:       0.10
    // Washes stay faint, 4 to 10%: a highlight seen from across the room is too strong.
    readonly property real fillField:     0.06
    // Keyboard focus (Parts/FocusRing.qml): 2 px of the accent, 2 px outside the control.
    readonly property int focusGap: 2
    readonly property int focusWidth: 2
    readonly property real fillHover:     0.05
    readonly property real fillSelected:  0.10    // of the accent
    readonly property real fillCurrent:   0.09    // the Palette's current row, of the foreground (its rail is the accent)
    readonly property real fillSlotCurrent: 0.10  // the selected row's icon slot, of the accent
    readonly property real fillPressed:   0.10    // the press also scales, so it needs no stronger wash
    readonly property real markRest:      0.72    // the icon of a window you are not in, on the strip's marks
    readonly property real lineHair:      Theme.lineHair
    readonly property real lineHighlight: 0.07
    // Text over the background and the surface: secondary, the small labels, hints. Each theme and phase
    // fits them (theme_roles, lib/theme.sh) so every level reads at 4.5:1; micro is set apart by its size and
    // weight, so it shares dim's alpha.
    readonly property real textDim:       Theme.textDim
    readonly property real textMicro:     Theme.textDim
    readonly property real textFaint:     Theme.textFaint
    readonly property real textAway:      Theme.highContrast ? Theme.textFaint : 0.26   // a day of the month before or after: there, but not this month
    readonly property real scrim:         0.30
    readonly property real shadow:        0.45
    readonly property real signalOff:     0.22   // the unlit arcs of the Wi-Fi mark
    // Hairline strengths (top, the rest; lit is of the accent) and the aura. No sheen: surfaces are flat.
    readonly property real rimTop:        0.24
    readonly property real rimMid:        0.17
    readonly property real rimLit:        0.60
    readonly property real auraAlpha:     0.26
    readonly property real lockGlass:     0.55   // the Lock's buttons and portrait over the sky
    readonly property real fillTile:      0.055  // a switch that is off
    readonly property real fillTileOn:    0.17   // a switch that is on, of the accent
    readonly property real fillSelection: 0.35   // words chosen in a field, of the accent
    readonly property real shade:         0.09   // the innermost ring of the shadow drawn without a GPU

    // One mark per control in the Core, and one switch (docs/design-language.md, "One mark per control").
    // A resting control there is drawn by its fill alone, with no hairline: the line is kept for the surface, for
    // on or chosen, for danger and for focus. A light ground needs more fill than a dark one for the shape to
    // hold (5.5% of a soft ink on paper all but vanishes), so the resting fill has a light value of its own.
    readonly property real fillRest:      Theme.mode === "light" ? 0.12 : 0.08
    readonly property int switchWidth:    space(40)   // Parts/Switch.qml: every on/off that is not a Quick settings disc
    readonly property int switchHeight:   space(22)   // its knob is 18, inset 2

    // The boot splash (default/plymouth/takumi, drawn by install/plymouth/render.qml): the login screen's
    // first picture repeats it, so these stay the splash's colours whatever the theme.
    readonly property color bootNight:    "#0b0f14"
    readonly property color bootInk:      "#e6edf3"   // the splash's words
    readonly property color bootGlass:    "#111821"   // the mark's tile
    readonly property color bootAccent:   "#5ad7ff"

    // Motion explains a change, then gets out of the way. Things that arrive decelerate in 167 ms (easeEnter),
    // things already on screen travel point to point in 167 to 333 ms (easeMove), and leaving is about 20%
    // quicker than arriving, also decelerating (easeExit): nothing in the shell eases in. Hover, press and
    // selection tints take 120 ms (recolor); a press scales to 0.975 in the same time. The Core's change of
    // shape keeps a little spring (about 2% overshoot): the one deliberate flourish.
    // Reduce motion removes movement, scaling, pulses and loops (duration(), press, continuousMotion) and keeps
    // changes of opacity and colour (gentle(): fade, recolor, retint), which carry meaning.
    property bool systemReduceMotion: false
    property bool appReduceMotion: false
    property bool reduceMotion: systemReduceMotion || appReduceMotion
    // A held key can outlive the action it started and reach a different prompt.
    function repeatedAction(event) {
        return event.isAutoRepeat && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Escape);
    }
    function duration(ms) { return reduceMotion ? 0 : ms; }   // movement and scale
    function gentle(ms) { return ms; }                         // opacity and colour: kept with reduce motion
    // A VM without 3D draws every frame on the CPU (takumi session start and takumi greeter say so): then
    // nothing moves for long (no twinkling, breathing or sweeping) and no glow is drawn; the short motions
    // stay. See docs/vm.md.
    readonly property bool softwareDrawing: Quickshell.env("TAKUMI_DRAWING") === "software"
    readonly property bool continuousMotion: !reduceMotion && !softwareDrawing
    readonly property bool glow: !softwareDrawing
    readonly property int enter:      duration(167)
    readonly property int exit:       duration(133)   // ~20% quicker than enter
    readonly property int fade:       gentle(83)      // opacity alone
    readonly property int recolor:    settled ? gentle(120) : 0     // a hover, press or selection tint
    // False for the first moments of a shell or a window, while the theme's colours come in: what is drawn then is
    // drawn in them at once, rather than fading over from the colours the theme file starts with.
    property bool settled: false
    property Timer settling: Timer { interval: 600; running: true; onTriggered: style.settled = true }
    readonly property int quick:      duration(120)   // a press's scale, small moves under the pointer
    readonly property int swap:       duration(220)   // a label, glyph or chip changing in place
    readonly property int fold:       duration(260)   // a section opening or closing
    readonly property int morph:      duration(333)
    readonly property int slide:      duration(333)
    readonly property int retint:     gentle(1500)    // a theme or phase change: no sudden brightness jump
    readonly property int pulse:      1600         // one half of an ambient pulse, tied to a real state; one per screen
    readonly property int breathe:    pulse        // one half of a busy row's breath
    readonly property int sweep:      1100         // the field's progress line, one pass
    readonly property int answerGuard: 600          // a new question ignores Enter this long (not shortened by reduced motion)
    readonly property int glide:      duration(167) // the selection moving from row to row
    readonly property int arrive:     duration(820) // the splash's tile rising onto the login screen
    readonly property int stagger:    0            // rows arrive with the surface: the Palette opens many times a day
    readonly property int noticeHold: 1800         // the shortest a notice stays
    // holdFor(words): a notice stays as long as it takes to read, a second and a quarter-second a word, between
    // noticeHold and six seconds. "Copied" goes quickly; a sentence that says what failed stays to be read.
    function holdFor(words) {
        const n = String(words || "").trim().split(/\s+/).filter(w => w !== "").length;
        return Math.max(noticeHold, Math.min(6000, 1000 + 250 * n));
    }
    readonly property int peekDwell:  160          // resting on a mark this long brings its word
    // A fade that reduced motion keeps: it explains a change and moves nothing (a menu, a reply field).
    readonly property int calmFade:   gentle(140)
    readonly property real popFrom:   0.96         // a menu grows from its trigger from this scale (never from 0)
    readonly property int switchDwell: 120         // Super+Tab held this long shows the windows; let go sooner it only goes to the last one
    readonly property int previewDwell: 210        // a theme on the Palette's list or gallery shows on the screen once it has been selected this long
    readonly property int handleSettle: 120        // fallback when the screen edge clamps the requested position
    readonly property int menuLinger: 700          // a window's menu stays this long after the pointer leaves it
    readonly property int codeStay:   60000        // a one-time code stays in sight this long: on its message, then in the Core at rest
    readonly property int codeCopied: 1200         // "Copied" stands where the code was pressed this long
    readonly property int codeKeep:   600000       // a one-time code is offered for copying ten minutes, then it has done its work
    readonly property int keptAlive:  30           // messages kept answerable after their notice left (Sources/Notices.qml)
    readonly property real press:     reduceMotion ? 1 : 0.975
    readonly property var easeEnter:  [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
    readonly property var easeMove:   [0.55, 0.55, 0.0, 1.0, 1.0, 1.0]
    readonly property var easeExit:   [0.23, 1.0, 0.32, 1.0, 1.0, 1.0]
    readonly property var easeOut:    easeEnter
    readonly property var spring:     [0.3, 1.25, 0.4, 1.0, 1.0, 1.0]

    // Where the Core rests: the bottom centre, or the top centre (shell.toml: core_place = "top", takumi switch
    // capsule). At the top everything it opens grows down from it, the field nearest the capsule.
    property bool coreTop: false
    // What an empty strip shows: your day as the Horizon (Sky/Horizon.qml), or the clock alone (shell.toml:
    // sky_day = "clock", takumi switch horizon).
    property bool skyHorizon: true
    // Super+O shows your work: every workspace with its name, what the agent in it is doing and what waits for you
    // (Core/Work.qml), or niri's overview alone (shell.toml: overview = "plain", takumi switch work).
    property bool workView: true
    // The whole screen for the windows (shell.toml: core_tucked = true, takumi window full): the Core keeps out of
    // sight and keeps no room, and comes back only to say something or when Super+Space opens it.
    property bool coreTucked: false

    // Preview sends ordinary searches to the chosen model. Require explicit opt-in.
    property bool intentPreview: false

    // The readings kept in the Core at rest, by key, three at most (shell.toml: readings = [...], takumi core keep).
    property var readings: []
    // ~/.config/takumi/clock.toml + /etc/localtime, watched: shared 12h / 24h setting and live TZ refresh
    // for Rest, LockFace and Today so every clock in the shell agrees immediately.
    property string lockClock: "light"
    function lockFamily(kind) { return kind === "digital" ? monoFamily : uiFamily; }
    function lockWeight(kind) { return kind === "digital" ? Font.Medium : kind === "bold" ? Font.DemiBold : Font.Light; }
    property string clockFormat: ""
    property int tzRevision: 0
    readonly property bool twelveHour: clockFormat !== "" ? clockFormat === "12h"
        : Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().includes("ap")
    function formatTime(d, seconds) {
        void tzRevision;
        if (!d) return "";
        const h = d.getHours(), pad = n => (n < 10 ? "0" : "") + n;
        const rest = ":" + pad(d.getMinutes()) + (seconds ? ":" + pad(d.getSeconds()) : "");
        return twelveHour ? ((h + 11) % 12 + 1) + rest + (h < 12 ? "\u00a0AM" : "\u00a0PM") : pad(h) + rest;   // never two lines
    }
    function formatLockTime(d) {
        void tzRevision;
        if (!d) return "";
        const h = d.getHours(), m = d.getMinutes();
        const pad = n => (n < 10 ? "0" : "") + n;
        return twelveHour ? (((h + 11) % 12 + 1) + ":" + pad(m)) : (pad(h) + ":" + pad(m));
    }
    function formatMeridiem(d) {
        void tzRevision;
        if (!d || !twelveHour) return "";
        return d.getHours() < 12 ? "AM" : "PM";
    }
    property FileView clockConfig: FileView {
        path: Quickshell.env("TAKUMI_CLOCK_FILE") || Quickshell.env("HOME") + "/.config/takumi/clock.toml"
        watchChanges: true
        printErrors: false
        blockLoading: true
        Component.onCompleted: text()
        onFileChanged: reload()
        onLoaded: {
            const m = text().match(/^format\s*=\s*"(12h|24h)"/m);
            style.clockFormat = m ? m[1] : "";
            const face = text().match(/^face\s*=\s*"(light|bold|digital)"/m);
            style.lockClock = face ? face[1] : "light";
        }
    }
    property FileView tzWatch: FileView {
        path: "/etc/localtime"
        watchChanges: true
        printErrors: false
        onFileChanged: { Date.timeZoneUpdated(); style.tzRevision++; }
    }

    // Qt's software renderer can paint Shape strokes outside a scrolled
    // viewport. Cull only the clipped glyphs, keeping the text and controls
    // in the ordinary scene graph at every display scale.
    function insideViewport(item) {
        let top = 0;
        for (let node = item; node && node.parent; node = node.parent) {
            top += node.y;
            if (node.parent.clip && (top < 0 || top + item.height > node.parent.height)) return false;
        }
        return true;
    }

    // ~/.config/takumi/shell.toml, watched (the login screen has a copy of a few of its lines, lib/greeter.sh).
    property FileView config: FileView {
        path: Quickshell.env("TAKUMI_SHELL_FILE") || Quickshell.env("HOME") + "/.config/takumi/shell.toml"
        watchChanges: true
        printErrors: false
        // Read here and now (blockLoading, and text() asked for at once), so the first frame has your text size and your
        // fonts: nothing jumps as a window opens. An icon resized between its first two frames is also one Qt's curve
        // renderer never draws (docs/shell.md, Motion).
        blockLoading: true
        Component.onCompleted: text()
        onFileChanged: reload()
        onLoaded: style.apply(text())
        onLoadFailed: style.intentPreview = false
    }
    function apply(text) {
        try {
            const fs = text.match(/^font_size\s*=\s*([\d.]+)/m);
            if (fs) fontBase = Math.max(10, Math.min(20, Number(fs[1])));
            const rm = text.match(/^reduce_motion\s*=\s*(true|false)/m);
            if (rm) systemReduceMotion = rm[1] === "true";
            const fu = text.match(/^font_ui\s*=\s*"([^"]+)"/m); uiFamily = fu ? fu[1] : "Inter";   // words: a font
            const fm = text.match(/^font_mono\s*=\s*"([^"]+)"/m); monoFamily = fm ? fm[1] : "JetBrains Mono";   // words: a font
            const ip = text.match(/^intent_preview\s*=\s*(true|false)/m);
            intentPreview = !!ip && ip[1] === "true";
            const gt = text.match(/^glass_tint\s*=\s*"(adaptive|tinted|clear)"/m);
            glassTint = gt ? gt[1] : "adaptive";
            const cp = text.match(/^core_place\s*=\s*"(top|bottom)"/m);
            coreTop = !!cp && cp[1] === "top";
            const sd = text.match(/^sky_day\s*=\s*"(horizon|clock)"/m);
            skyHorizon = !sd || sd[1] === "horizon";
            const ov = text.match(/^overview\s*=\s*"(work|plain)"/m);
            workView = !ov || ov[1] === "work";
            const ct = text.match(/^core_tucked\s*=\s*(true|false)/m);
            coreTucked = !!ct && ct[1] === "true";
            const rd = text.match(/^readings\s*=\s*\[(.*)\]/m), keep = rd ? (rd[1].match(/"[^"]*"/g) ?? []).map(s => s.slice(1, -1)).slice(0, 3) : [];
            if (keep.join("\n") !== readings.join("\n")) readings = keep;
        } catch (e) { console.warn("shell.toml:", e); }
    }
}
