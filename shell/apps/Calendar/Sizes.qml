pragma Singleton
// Calendar's own sizes, on the shell's scale (Style.space) and its steps, and the one place a calendar's colour,
// kept by name (docs/calendar.md), becomes the theme's colour of that name. Everything else is Style and Theme.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(780)
    readonly property int wideAbove:    Style.space(860)     // from this width the day sits beside the month, not under it
    readonly property int paneWidth:    Style.space(320)     // the day beside the week or the month, at its widest
    readonly property int paneMin:      Style.space(244)     // and at its narrowest
    readonly property int paneLeast:    Style.space(168)     // under the days, never shorter: the date and a thing on it
    readonly property int columnMax:    Style.space(640)     // the line length the days ahead and the reminders keep to
    readonly property int findMost:     200                  // things found, shown at most (the count says all of them)
    readonly property int pad:          Style.stepRegionWide // the window's margin
    readonly property int foot:         Style.stepItem       // and under the page: the days use what a margin would take
    readonly property int titleRow:     Style.space(40)      // the month's name, and the three words that move it
    readonly property int buttonHeight: Style.space(34)
    readonly property int chipHeight:   Style.space(30)      // one word of a choice
    readonly property int weekdayRow:   Style.space(28)
    readonly property int dayNumber:    Style.space(28)      // the line a day's number is on
    readonly property int itemLine:     Style.space(19)      // one thing on a day, in its cell
    readonly property int dot:          Style.space(7)
    readonly property int rail:         Style.space(3)       // the line of colour down the left of a thing
    readonly property int todayDisc:    Style.space(24)      // today's number, on the accent
    readonly property int weekHead:     Style.space(48)      // a day's name and number over the week
    readonly property int dayWords:     Style.space(96)      // a day of the week this wide has room for the names in it
    readonly property int hour:         Style.space(52)      // an hour of the week
    readonly property int hourGutter:   Style.space(52)      // the hours' own words, left of the week
    readonly property int timeAbove:    Style.space(128)     // a month's cell this wide says when a thing starts
    readonly property int yearFour:     Style.space(880)     // from this width a year is four months across
    readonly property int yearThree:    Style.space(600)     // and from this, three
    readonly property int yearName:     Style.space(34)      // a month's name in the year
    readonly property int yearLineMin:  Style.space(20)      // a week of a month in the year: no shorter,
    readonly property int yearLineMax:  Style.space(28)      // and no taller
    readonly property int rowHeight:    Style.space(44)      // one thing in the days ahead, one reminder
    readonly property int timeColumn:   Style.space(132)     // "09:00 – 10:00" in the days ahead
    readonly property int legendHeight: Style.space(24)
    readonly property int agendaDays:   30
    readonly property int poll:         60000                // the days are read again this often (ms): today moves, reminders ring
    readonly property int hush:         5000                 // what an action said stays this long (ms)

    // A colour by its name in the theme. Your own events ("accent" from the command) are plain ink, so the accent is
    // left to today and to what is pressed; a followed calendar has the name it was given when it was followed.
    function tone(name) {
        return name === "accent" ? Theme.withAlpha(Theme.foreground, Style.textDim) : name === "blue" ? Theme.blue : name === "green" ? Theme.green
             : name === "magenta" ? Theme.magenta : name === "cyan" ? Theme.cyan : name === "yellow" ? Theme.yellow
             : name === "red" ? Theme.red : Theme.muted;
    }
}
