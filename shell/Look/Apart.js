.pragma library
// Something of yours that the Core opens (an app, a link in a notice), apart from the shell: in a scope of its own in
// app.slice, so systemd-oomd can stop it alone and it counts as an app (docs/tuning.md), and with an app's place in
// the order the kernel stops programs in when the memory is gone (200). What the shell starts would otherwise keep the
// shell's own place (100, takumi-shell.service), and be as hard to stop as the desktop.
// argv(["gio", "open", url]) is the whole command line. Plain JavaScript, checked under node.
function argv(run) {
    return ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "--",
            "sh", "-c", "echo 200 > /proc/self/oom_score_adj; exec \"$@\"", "takumi-apart"].concat(run);
}
