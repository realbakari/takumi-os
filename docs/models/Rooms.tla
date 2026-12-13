------------------------------- MODULE Rooms -------------------------------
(***************************************************************************)
(* How Takumi stages, starts, accepts and falls back between rooms, with   *)
(* the power cut at any step. docs/models/README.md says what this models  *)
(* and what it leaves out; docs/atomic-rooms.md is the design it checks.   *)
(*                                                                         *)
(* A room is a number, given in the order rooms are made, as room names    *)
(* sort by when they were made. Each bash line that writes something that *)
(* outlives a power cut (a subvolume, a state file, a file on the boot     *)
(* partition, an EFI variable, a marker in the home) is one step, so a     *)
(* power cut can fall between any two of them.                             *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS
  MaxRoom,      \* rooms made in one run of the model, the first included
  MaxMig,       \* migrations the newest room can ship
  Keep,         \* good rooms takumi room prune keeps (TAKUMI_ROOMS_KEEP)
  NeedsPacman,  \* migrations that install a package, and so need pacman's lock free
  KernelSync,   \* TRUE: pacman in the running room, with 95-takumi-room-kernel.hook
  Hibernate     \* TRUE: hibernation, with default/systemd/system-sleep/takumi-rooms

None   == 0
Fail   == 99    \* "landed": the start after a failed try did not come up
NoMark == 98    \* "hibMark": /run/takumi/hibernating was not written

Rooms == 1..MaxRoom
Max(S) == CHOOSE x \in S : \A y \in S : y <= x
Min(S) == CHOOSE x \in S : \A y \in S : x <= y

VARIABLES
  \* On the disk: what a power cut keeps.
  rooms,      \* @rooms/<room> subvolumes that exist
  status,     \* /var/lib/takumi/state/<room> status=; "none" when there is no state file
  entry,      \* the room's entry and kernel on the ESP: "none", "ok", or "broken" (names a file that is
              \* missing, half copied or of another version)
  works,      \* the room's desktop comes up when it starts (what an upgrade may break)
  point,      \* point=yes: a restore point
  ships,      \* the migrations the room's Takumi ships: 1..ships[r]
  lock,       \* the room's own /var/lib/pacman/db.lck
  nextId,     \* the next room's name
  done,       \* ~/.local/state/takumi/migrations/<name> markers; the home is shared by every room
  \* EFI variables.
  dflt,       \* LoaderEntryDefault (bootctl set-default)
  oneshot,    \* LoaderEntryOneShot (bootctl set-oneshot); systemd-boot clears it when it reads it
  \* The machine and what is in memory.
  power,      \* "off", "on", or "asleep" (hibernated: memory is on the disk)
  running,    \* the room that started, or None
  desktop,    \* /run/takumi/desktop-ready
  cmd,        \* the command or service running: "idle", "health", "accept", "prune", "update", "use",
              \* "sync", "point", "hib"
  step,       \* the line of that command it is at
  arg,        \* the room it acts on
  ret,        \* where the shared parts (writing an entry, deleting a room) go back to
  fail,       \* where writing an entry goes when a copy fails
  doomed,     \* the rooms takumi room prune chose to delete
  hibMark,    \* /run/takumi/hibernating: the room staged during this start, None, or NoMark
  stagedNow,  \* the room staged during this start (what waiting() finds by its staged= time)
  mig,        \* the migration takumi migrate is at, 0 when it is not running
  migStep,    \* "run" it, or "mark" it done
  loggedIn,   \* takumi migrate ran at this start's login
  \* Ghosts: not in the system, here to state the properties.
  lastGood,   \* the room set as the default by takumi room accept or takumi room use
  wasTry,     \* this start is a one-shot try that has not been accepted yet
  tryFailed,  \* the last one-shot try ended before it was accepted
  landed,     \* the room the start after a failed try came up in (Fail if none did), else None;
              \* cleared when the default moves
  hibRoom,    \* the room that hibernated
  wokeElsewhere \* a wake from hibernation started another room

disk  == <<rooms, status, entry, works, point, ships, lock, nextId, done>>
efi   == <<dflt, oneshot>>
proc  == <<cmd, step, arg, ret, fail, doomed, hibMark, stagedNow>>
login == <<mig, migStep, loggedIn>>
ghost == <<lastGood, wasTry, tryFailed, landed, hibRoom, wokeElsewhere>>
vars  == <<disk, efi, power, running, desktop, proc, login, ghost>>

Init ==
  /\ rooms = {1}
  /\ status = [r \in Rooms |-> IF r = 1 THEN "good" ELSE "none"]
  /\ entry = [r \in Rooms |-> IF r = 1 THEN "ok" ELSE "none"]
  /\ works = [r \in Rooms |-> r = 1]
  /\ point = [r \in Rooms |-> FALSE]
  /\ ships = [r \in Rooms |-> IF r = 1 THEN 1 ELSE 0]
  /\ lock = [r \in Rooms |-> FALSE]
  /\ nextId = 2
  /\ done = {}
  /\ dflt = 1 /\ oneshot = None
  /\ power = "off" /\ running = None /\ desktop = FALSE
  /\ cmd = "idle" /\ step = "begin" /\ arg = None /\ ret = "-" /\ fail = "-"
  /\ doomed = {} /\ hibMark = NoMark /\ stagedNow = None
  /\ mig = 0 /\ migStep = "run" /\ loggedIn = FALSE
  /\ lastGood = 1 /\ wasTry = FALSE /\ tryFailed = FALSE /\ landed = None
  /\ hibRoom = None /\ wokeElsewhere = FALSE

(***************************************************************************)
(* systemd-boot. The one-shot entry if there is one, else the default; an  *)
(* entry that is not there falls through to the first entry it sorts,      *)
(* which for Takumi's (sort-key takumi, version <room>) is the newest.     *)
(***************************************************************************)
HasEntry(r) == entry[r] # "none"
Entries == {r \in Rooms : HasEntry(r)}
DefaultPick == IF dflt # None /\ HasEntry(dflt) THEN dflt
               ELSE IF Entries # {} THEN Max(Entries) ELSE None
IsTry == oneshot # None /\ HasEntry(oneshot)
Pick == IF IsTry THEN oneshot ELSE DefaultPick
\* An update's try: the one-shot names a staged room (the hibernation hook's one-shot names the room in use).
Trying == IsTry /\ status[oneshot] = "staged"
\* The kernel loads and the room's subvolume mounts.
Starts(t) == t # None /\ entry[t] = "ok" /\ t \in rooms

\* The machine starts room t (or fails to), with nothing in memory.
Fresh(t, try) ==
  /\ IF Starts(t)
       THEN /\ power' = "on" /\ running' = t
            \* takumi-room-health.service runs at every start.
            /\ cmd' = "health"
            /\ wasTry' = try /\ tryFailed' = FALSE
       ELSE /\ power' = "off" /\ running' = None /\ cmd' = "idle"
            /\ wasTry' = FALSE /\ tryFailed' = (tryFailed \/ try)
  /\ landed' = IF tryFailed /\ ~try THEN (IF Starts(t) THEN t ELSE Fail) ELSE None
  /\ desktop' = FALSE /\ step' = IF Starts(t) THEN "sweep" ELSE "begin"
  /\ arg' = None /\ ret' = "-" /\ fail' = "-"
  /\ doomed' = {} /\ hibMark' = NoMark /\ stagedNow' = None
  /\ mig' = 0 /\ migStep' = "run" /\ loggedIn' = FALSE

PowerOn ==
  /\ power = "off"
  /\ oneshot' = None
  /\ Fresh(Pick, Trying)
  /\ UNCHANGED <<disk, dflt, lastGood, hibRoom, wokeElsewhere>>

\* A power cut, or systemctl reboot: memory is gone, the disk and EFI variables stay.
Down ==
  /\ power = "on"
  /\ power' = "off" /\ running' = None /\ desktop' = FALSE
  /\ cmd' = "idle" /\ step' = "begin" /\ arg' = None /\ ret' = "-" /\ fail' = "-"
  /\ doomed' = {} /\ hibMark' = NoMark /\ stagedNow' = None
  /\ mig' = 0 /\ migStep' = "run" /\ loggedIn' = FALSE
  /\ tryFailed' = (tryFailed \/ wasTry) /\ wasTry' = FALSE
  /\ UNCHANGED <<disk, efi, lastGood, landed, hibRoom, wokeElsewhere>>

Busy(c, s) == power = "on" /\ cmd = c /\ step = s
At(s) == power = "on" /\ step = s
Goto(s) == step' = s /\ UNCHANGED <<cmd, arg, ret, fail, doomed, hibMark, stagedNow>>
ToIdle == cmd' = "idle" /\ step' = "begin" /\ arg' = None /\ ret' = "-" /\ fail' = "-" /\ doomed' = {}
CanStart == power = "on" /\ desktop /\ cmd = "idle"

\* The desktop of a room that is not being judged.
DesktopUp ==
  /\ power = "on" /\ ~desktop /\ cmd = "idle" /\ works[running]
  /\ desktop' = TRUE
  /\ UNCHANGED <<disk, efi, power, running, proc, login, ghost>>

(* takumi room health. First, any other room still staged had its try before this start: failed. *)
(* Then only a room on its first start is judged.                                                *)
HealthSweep ==
  /\ Busy("health", "sweep")
  /\ status' = [r \in Rooms |-> IF r # running /\ status[r] \in {"staged", "accepting"} THEN "failed" ELSE status[r]]
  /\ IF status[running] = "staged"
       THEN /\ step' = "begin" /\ UNCHANGED <<cmd, arg, ret, fail, doomed>>
       ELSE IF status[running] = "accepting"
              THEN /\ cmd' = "accept" /\ step' = "default" /\ UNCHANGED <<arg, ret, fail, doomed>>
              ELSE ToIdle
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop,
                 hibMark, stagedNow, login, ghost>>
HealthUp ==
  /\ Busy("health", "begin") /\ works[running]
  /\ desktop' = TRUE /\ cmd' = "accept" /\ step' = "good"
  /\ UNCHANGED <<disk, efi, power, running, arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
HealthTimeout ==
  /\ Busy("health", "begin")
  /\ status' = [status EXCEPT ![running] = "failed"]
  /\ Goto("reboot")
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
HealthReboot == Busy("health", "reboot") /\ Down

(* takumi room accept *)
AcceptBegin ==
  /\ Busy("accept", "good")
  /\ status' = [status EXCEPT ![running] = "accepting"]
  /\ Goto("default")
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
AcceptDefault ==
  /\ Busy("accept", "default")
  /\ dflt' = running /\ lastGood' = running /\ wasTry' = FALSE /\ landed' = None
  /\ step' = "finish" /\ UNCHANGED cmd
  /\ UNCHANGED <<disk, oneshot, power, running, desktop, arg, ret, fail, doomed, hibMark, stagedNow,
                 login, tryFailed, hibRoom, wokeElsewhere>>

AcceptFinish ==
  /\ Busy("accept", "finish")
  /\ status' = [status EXCEPT ![running] = "good"]
  /\ cmd' = "prune" /\ step' = "plan"
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop,
                 arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>

(* takumi room prune: after an accept, or "Free up space" *)
PruneStart ==
  /\ CanStart
  /\ cmd' = "prune" /\ step' = "plan"
  /\ UNCHANGED <<disk, efi, power, running, desktop, arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
Doomed ==
  LET def  == DefaultPick   \* rooms_default reads bootctl's isDefault
      held == {n \in rooms : n = running \/ n = def \/ status[n] \in {"staged", "building"}}
      cand == {n \in rooms \ held : status[n] \in {"good", "left"}}
      kept == {n \in cand : Cardinality({m \in cand : m > n}) < Keep}
      told == {n \in rooms \ held : status[n] = "failed" /\ n > running}
  IN rooms \ (held \cup kept \cup told)
PrunePlan ==
  /\ Busy("prune", "plan")
  /\ IF Doomed = {}
       THEN ToIdle
       ELSE /\ doomed' = Doomed /\ arg' = Max(Doomed) /\ step' = "d1" /\ ret' = "next"
            /\ UNCHANGED <<cmd, fail>>
  /\ UNCHANGED <<disk, efi, power, running, desktop, hibMark, stagedNow, login, ghost>>
PruneNext ==
  /\ Busy("prune", "next")
  /\ IF doomed \ {arg} = {}
       THEN ToIdle
       ELSE /\ doomed' = doomed \ {arg} /\ arg' = Max(doomed \ {arg}) /\ step' = "d1"
            /\ UNCHANGED <<cmd, ret, fail>>
  /\ UNCHANGED <<disk, efi, power, running, desktop, hibMark, stagedNow, login, ghost>>

(* rooms_delete: the subvolume, then the entry and the kernel on the ESP, then the state file *)
Del1 ==
  /\ At("d1")
  /\ rooms' = rooms \ {arg}
  /\ Goto("d2")
  /\ UNCHANGED <<status, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
Del2 ==
  /\ At("d2")
  /\ entry' = [entry EXCEPT ![arg] = "none"]
  /\ Goto("d3")
  /\ UNCHANGED <<rooms, status, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
Del3 ==
  /\ At("d3")
  /\ status' = [status EXCEPT ![arg] = "none"] /\ point' = [point EXCEPT ![arg] = FALSE]
  /\ Goto(ret)
  /\ UNCHANGED <<rooms, entry, works, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>

(* rooms_write_entry: the kernel and initramfs copied into the slot (a or b) the entry does not *)
(* name, so the entry is not touched; the new entry written as <entry>.new, which systemd-boot  *)
(* does not read, then renamed over the old one. A copy can fail (the ESP is full, sbctl cannot *)
(* sign): set -e ends it. "broken" is what a copy over the entry's own files would leave; with  *)
(* the slots nothing makes it, and the properties below say so.                                 *)
Write1 ==
  /\ At("w1")
  /\ UNCHANGED entry
  /\ Goto("w2")
  /\ UNCHANGED <<rooms, status, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
Write2 ==
  /\ At("w2")
  /\ \/ Goto("w3")
     \/ /\ step' = fail
        /\ UNCHANGED <<cmd, arg, ret, fail, doomed, hibMark, stagedNow>>
  /\ UNCHANGED <<rooms, status, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
Write3 ==
  /\ At("w3")
  /\ UNCHANGED entry
  /\ Goto("w4")
  /\ UNCHANGED <<rooms, status, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
Write4 ==
  /\ At("w4")
  /\ entry' = [entry EXCEPT ![arg] = "ok"]
  /\ Goto(ret)
  /\ UNCHANGED <<rooms, status, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>

Discard ==
  /\ At("discard")
  /\ step' = "d1" /\ ret' = "end"
  /\ UNCHANGED <<disk, efi, power, running, desktop, cmd, arg, fail, doomed, hibMark, stagedNow, login, ghost>>
End ==
  /\ At("end")
  /\ ToIdle
  /\ UNCHANGED <<disk, efi, power, running, desktop, hibMark, stagedNow, login, ghost>>

(* takumi update, or takumi update prepare build: snapshot, upgrade, stage *)
UpdateStart ==
  /\ CanStart /\ nextId <= MaxRoom
  \* updates_ready: no room newer than this one is staged already
  /\ ~\E r \in Rooms : r > running /\ status[r] = "staged"
  /\ cmd' = "update" /\ step' = "snap"
  /\ UNCHANGED <<disk, efi, power, running, desktop, arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
Snapshot ==
  /\ Busy("update", "snap")
  /\ rooms' = rooms \cup {nextId}
  /\ works' = [works EXCEPT ![nextId] = works[running]]
  /\ ships' = [ships EXCEPT ![nextId] = ships[running]]
  /\ lock' = [lock EXCEPT ![nextId] = lock[running]]
  /\ nextId' = nextId + 1
  /\ arg' = nextId /\ step' = "building"
  /\ UNCHANGED <<status, entry, point, done, efi, power, running, desktop, cmd, ret, fail, doomed,
                 hibMark, stagedNow, login, ghost>>
Building ==
  /\ Busy("update", "building")
  /\ status' = [status EXCEPT ![arg] = "building"]
  /\ Goto("upgrade")
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop, login, ghost>>
\* takumi room upgrade: the copied lock removed, then pacman in the room. It may fail; if it does not,
\* the room may or may not start a desktop, and may ship one more migration.
Upgrade ==
  /\ Busy("update", "upgrade")
  /\ lock' = [lock EXCEPT ![arg] = FALSE]
  /\ \/ /\ step' = "d1" /\ ret' = "end"
        /\ UNCHANGED <<works, ships, fail>>
     \/ /\ \E w \in BOOLEAN, s \in {ships[arg], IF ships[arg] < MaxMig THEN ships[arg] + 1 ELSE ships[arg]} :
             /\ works' = [works EXCEPT ![arg] = w]
             /\ ships' = [ships EXCEPT ![arg] = s]
        /\ step' = "w1" /\ ret' = "check" /\ fail' = "discard"
  /\ UNCHANGED <<rooms, status, entry, point, nextId, done, efi, power, running, desktop, cmd, arg, doomed,
                 hibMark, stagedNow, login, ghost>>
\* takumi room stage: rooms_bootable, then status=staged, then bootctl set-oneshot.
StageCheck ==
  /\ Busy("update", "check")
  /\ step' = IF entry[arg] = "ok" THEN "staged" ELSE "discard"
  /\ UNCHANGED <<disk, efi, power, running, desktop, cmd, arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
StageStatus ==
  /\ Busy("update", "staged")
  /\ status' = [status EXCEPT ![arg] = "staged"]
  /\ stagedNow' = arg /\ step' = "oneshot"
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop,
                 cmd, arg, ret, fail, doomed, hibMark, login, ghost>>
StageOneshot ==
  /\ Busy("update", "oneshot")
  /\ oneshot' = arg
  /\ ToIdle
  /\ UNCHANGED <<disk, dflt, power, running, desktop, hibMark, stagedNow, login, ghost>>

(* takumi room use <room>, and so takumi rollback: going back by hand to a room that worked *)
UseStart ==
  /\ CanStart
  /\ \E x \in rooms : x # running /\ status[x] \in {"good", "left"} /\ arg' = x
  /\ cmd' = "use" /\ step' = "w1" /\ ret' = "check" /\ fail' = "end"
  /\ UNCHANGED <<disk, efi, power, running, desktop, doomed, hibMark, stagedNow, login, ghost>>
UseCheck ==
  /\ Busy("use", "check")
  /\ step' = IF entry[arg] = "ok" THEN "default" ELSE "end"
  /\ UNCHANGED <<disk, efi, power, running, desktop, cmd, arg, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
UseDefault ==
  /\ Busy("use", "default")
  /\ dflt' = arg /\ lastGood' = arg /\ landed' = None
  /\ Goto("left")
  /\ UNCHANGED <<disk, oneshot, power, running, desktop, login, wasTry, tryFailed, hibRoom, wokeElsewhere>>
UseLeft ==
  /\ Busy("use", "left")
  /\ status' = [status EXCEPT ![running] = "left"]
  /\ ToIdle
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop,
                 hibMark, stagedNow, login, ghost>>

(* pacman in the running room; 95-takumi-room-kernel.hook runs takumi room kernel-sync inside *)
(* the transaction, while pacman holds its lock                                                *)
SyncStart ==
  /\ KernelSync
  /\ power = "on" /\ cmd = "idle" /\ status[running] # "building"
  /\ lock' = [lock EXCEPT ![running] = TRUE]
  /\ cmd' = "sync" /\ arg' = running /\ step' = "w1" /\ ret' = "unlock" /\ fail' = "unlock"
  /\ UNCHANGED <<rooms, status, entry, works, point, ships, nextId, done, efi, power, running, desktop,
                 doomed, hibMark, stagedNow, login, ghost>>
SyncUnlock ==
  /\ Busy("sync", "unlock")
  /\ lock' = [lock EXCEPT ![running] = FALSE]
  /\ ToIdle
  /\ UNCHANGED <<rooms, status, entry, works, point, ships, nextId, done, efi, power, running, desktop,
                 hibMark, stagedNow, login, ghost>>

(* takumi room snapshot: a restore point, good from the start, with no entry until it is used *)
PointStart ==
  /\ CanStart /\ nextId <= MaxRoom
  /\ rooms' = rooms \cup {nextId}
  /\ works' = [works EXCEPT ![nextId] = works[running]]
  /\ ships' = [ships EXCEPT ![nextId] = ships[running]]
  /\ lock' = [lock EXCEPT ![nextId] = lock[running]]
  /\ point' = [point EXCEPT ![nextId] = TRUE]
  /\ nextId' = nextId + 1
  /\ cmd' = "point" /\ arg' = nextId /\ step' = "good"
  /\ UNCHANGED <<status, entry, done, efi, power, running, desktop, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
PointGood ==
  /\ Busy("point", "good")
  /\ status' = [status EXCEPT ![arg] = "good"]
  /\ ToIdle
  /\ UNCHANGED <<rooms, entry, works, point, ships, lock, nextId, done, efi, power, running, desktop,
                 hibMark, stagedNow, login, ghost>>

(* Hibernation, and default/systemd/system-sleep/takumi-rooms around it *)
Waiting == IF stagedNow # None /\ stagedNow # running /\ status[stagedNow] = "staged" THEN stagedNow ELSE None
HibPre ==
  /\ Hibernate /\ CanStart
  /\ cmd' = "hib"
  /\ IF (Waiting = None /\ DefaultPick = running) \/ ~HasEntry(running)
       THEN /\ step' = "sleep" /\ UNCHANGED <<oneshot, arg>>
       ELSE /\ oneshot' = running /\ arg' = Waiting /\ step' = "mark"
  /\ UNCHANGED <<disk, dflt, power, running, desktop, ret, fail, doomed, hibMark, stagedNow, login, ghost>>
HibMark ==
  /\ Busy("hib", "mark")
  /\ hibMark' = arg
  /\ step' = "sleep"
  /\ UNCHANGED <<disk, efi, power, running, desktop, cmd, arg, ret, fail, doomed, stagedNow, login, ghost>>
HibSleep ==
  /\ Busy("hib", "sleep")
  /\ power' = "asleep" /\ hibRoom' = running /\ step' = "post"
  /\ UNCHANGED <<disk, efi, running, desktop, cmd, arg, ret, fail, doomed, hibMark, stagedNow, login,
                 lastGood, wasTry, tryFailed, landed, wokeElsewhere>>
\* Waking is a start through systemd-boot too. The room that hibernated resumes what memory held;
\* any other starts afresh, and what was in memory is lost.
Wake ==
  /\ power = "asleep"
  /\ oneshot' = None
  /\ IF Pick = hibRoom /\ Starts(Pick)
       THEN /\ power' = "on"
            /\ UNCHANGED <<running, desktop, proc, login, wasTry, tryFailed, landed, wokeElsewhere>>
       ELSE /\ Fresh(Pick, Trying)
            /\ wokeElsewhere' = (Pick # hibRoom)
  /\ UNCHANGED <<disk, dflt, lastGood, hibRoom>>
HibPost ==
  /\ Busy("hib", "post")
  /\ oneshot' = IF hibMark = NoMark THEN oneshot ELSE IF hibMark # None THEN hibMark ELSE None
  /\ hibMark' = NoMark
  /\ ToIdle
  /\ UNCHANGED <<disk, dflt, power, running, desktop, stagedNow, login, ghost>>

(***************************************************************************)
(* takumi migrate, at each login (before the desktop is judged): the       *)
(* pending ones strictly in order; one that fails or exits 75 stops the    *)
(* queue until the next login. A migration that installs a package fails   *)
(* while the room's pacman lock is there (it waits a minute, then goes on).*)
(***************************************************************************)
Next1(after) == LET P == {j \in 1..ships[running] : j \notin done /\ j > after}
                IN IF P = {} THEN 0 ELSE Min(P)
MigLogin ==
  /\ power = "on" /\ ~loggedIn
  /\ loggedIn' = TRUE /\ mig' = Next1(0) /\ migStep' = "run"
  /\ UNCHANGED <<disk, efi, power, running, desktop, proc, ghost>>
MigRun ==
  /\ power = "on" /\ mig # 0 /\ migStep = "run"
  /\ \/ /\ ~(mig \in NeedsPacman /\ lock[running])
        /\ migStep' = "mark" /\ UNCHANGED mig
     \/ /\ mig' = 0 /\ UNCHANGED migStep
  /\ UNCHANGED <<disk, efi, power, running, desktop, proc, loggedIn, ghost>>
MigMark ==
  /\ power = "on" /\ mig # 0 /\ migStep = "mark"
  /\ done' = done \cup {mig}
  /\ mig' = LET P == {j \in 1..ships[running] : j \notin done /\ j > mig} IN IF P = {} THEN 0 ELSE Min(P)
  /\ migStep' = "run"
  /\ UNCHANGED <<rooms, status, entry, works, point, ships, lock, nextId, efi, power, running, desktop,
                 proc, loggedIn, ghost>>

Next ==
  \/ PowerOn \/ Down \/ DesktopUp
  \/ HealthSweep \/ HealthUp \/ HealthTimeout \/ HealthReboot
  \/ AcceptBegin \/ AcceptDefault \/ AcceptFinish
  \/ PruneStart \/ PrunePlan \/ PruneNext
  \/ Del1 \/ Del2 \/ Del3
  \/ Write1 \/ Write2 \/ Write3 \/ Write4
  \/ Discard \/ End
  \/ UpdateStart \/ Snapshot \/ Building \/ Upgrade \/ StageCheck \/ StageStatus \/ StageOneshot
  \/ UseStart \/ UseCheck \/ UseDefault \/ UseLeft
  \/ SyncStart \/ SyncUnlock
  \/ PointStart \/ PointGood
  \/ HibPre \/ HibMark \/ HibSleep \/ Wake \/ HibPost
  \/ MigLogin \/ MigRun \/ MigMark

Spec == Init /\ [][Next]_vars

(***************************************************************************)
(* Properties                                                              *)
(***************************************************************************)

\* A room known to work (accepted, a restore point, or one you went back from) starts a desktop.
\* Its entry on the ESP may be half rewritten (a power cut during takumi room use): the kernel is
\* in the room's own /boot, so takumi room use writes the entry again. What must hold is that the
\* room is known to work only when it does, and that its subvolume is there (it is in rooms).
KnownGoodBootable ==
  \A r \in Rooms : status[r] \in {"good", "left"} => r \in rooms /\ works[r]

\* Whatever moment the power goes, the next start without a one-shot is a room that works.
DefaultBoots == dflt \in rooms /\ entry[dflt] = "ok" /\ works[dflt]

\* The room in use, and the default, are never pruned.
InUseNeverPruned == (running # None => running \in rooms) /\ dflt \in rooms

\* After a one-shot try that failed (the desktop did not come up, a hang, a power cut), the next
\* start is the last room that worked, and it comes up.
FailedTryLandsOnLastGood == landed \in {None, lastGood}

\* Waking from hibernation resumes the room that hibernated.
WakesWhereItSlept == ~wokeElsewhere

\* Migrations run in order: one runs only when every one before it is done.
MigrationsInOrder == mig # 0 => \A j \in 1..(mig - 1) : j \in done
\* One that is done never runs again, after a failure or otherwise; done ones are always a prefix.
MigrationsNotRepeated ==
  /\ (mig # 0 /\ migStep = "run") => mig \notin done
  /\ \A i \in done : \A j \in 1..i : j \in done

\* Once a start has swept, a room staged and not running is the one to try at the next start.
\* Otherwise it would stay "staged" with no try coming: updates_ready would keep saying an update is
\* ready, takumi update and takumi update prepare would refuse to build another, and takumi room
\* prune would keep it.
StagedWillBeTried ==
  (power = "on" /\ ~(cmd = "health" /\ step = "sweep")) =>
    \A r \in rooms : (status[r] = "staged" /\ r # running) =>
      (oneshot = r \/ hibMark = r \/ (cmd \in {"update", "hib"} /\ arg = r))

TypeOK ==
  /\ rooms \subseteq Rooms
  /\ status \in [Rooms -> {"none", "building", "staged", "accepting", "good", "failed", "left"}]
  /\ entry \in [Rooms -> {"none", "ok", "broken"}]
  /\ power \in {"off", "on", "asleep"}
  /\ done \subseteq 1..MaxMig
=============================================================================
