.pragma library
// A note drawn for reading (Read in the window, Ctrl+R): its Markdown as blocks the page lays out one under the
// other, each with its words as Qt's rich text. Drawn here rather than by Qt's own Markdown so that code is in the
// code face whatever fonts the computer has, and a box to tick is a real box at the writing size that can be
// pressed. Plain JavaScript, so test/notes runs the same code under node.
//
//   blocks(text, look) → [{ kind, … }], kind one of:
//     heading { level, html }      the note's first line is one, whether or not it was marked as one
//     lines   { html }             lines of writing, each line end kept as one
//     item    { depth, marker, html }
//     task    { depth, done, at, html }   at: where in the text the box's " " or "x" is, for ticking it
//     quote   { html }
//     code    { text }             fenced; its letters as they are
//     table   { md }               left to Qt's own Markdown
//     rule, gap
//   look: { mono: the code face, code: the colour behind a code span, codeSize: its size in pixels,
//           link: a link's colour (Qt's rich text keeps its own blue whatever linkColor says) }

function escape(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// One line's Markdown as rich text: `code`, **strong**, *emphasis*, ~~struck~~, [links](to) and <https://…>,
// and backslash escapes. Anything else is its letters.
function inline(s, look) {
    const codes = [], escaped = [];
    let t = String(s).replace(/(`+)([^`]|[^`][\s\S]*?[^`])\1(?!`)/g, (all, ticks, body) => {
        codes.push(/^ .* $/.test(body) && body.trim() !== "" ? body.slice(1, -1) : body);
        return "\u0000" + (codes.length - 1) + "\u0000";
    });
    t = t.replace(/\\([!-\/:-@\[-`{-~])/g, (all, c) => { escaped.push(c); return "\u0001" + (escaped.length - 1) + "\u0001"; });
    t = escape(t);
    const link = (to, words) => "<a href=\"" + to + "\">" + (look && look.link ? "<font color=\"" + look.link + "\">" + words + "</font>" : words) + "</a>";
    t = t.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (all, words, to) => link(to, words));
    t = t.replace(/&lt;(https?:\/\/[^\s&]+)&gt;/g, (all, to) => link(to, to));
    t = t.replace(/(\*\*|__)(?=\S)([\s\S]*?\S)\1/g, "<b>$2</b>");
    t = t.replace(/(^|[^\w*])\*(?=[^\s*])([^*]*?[^\s*])?\*(?!\*)/g, (all, before, body) => before + "<i>" + (body === undefined ? "" : body) + "</i>");
    t = t.replace(/(^|[^\w])_(?=[^\s_])([^_]*?[^\s_])?_(?!\w)/g, (all, before, body) => before + "<i>" + (body === undefined ? "" : body) + "</i>");
    t = t.replace(/~~(?=\S)([\s\S]*?\S)~~/g, "<s>$1</s>");
    t = t.replace(/\u0001(\d+)\u0001/g, (all, i) => escape(escaped[Number(i)]));
    const mono = look && look.mono ? look.mono : "monospace", behind = look && look.code ? look.code : "";
    t = t.replace(/\u0000(\d+)\u0000/g, (all, i) => "<span style=\"font-family:'" + escape(mono) + "'" + (behind !== "" ? "; background-color:" + behind : "")
                                                  + (look && look.codeSize ? "; font-size:" + look.codeSize + "px" : "")
                                                  + "\">" + escape(codes[Number(i)]).replace(/ /g, "&nbsp;") + "</span>");
    return t;
}

// How deep an item is set in: two spaces (or a tab) a step, four steps at most.
function depth(lead) {
    const width = String(lead).replace(/\t/g, "    ").length;
    return Math.min(4, Math.floor(width / 2));
}

function blocks(text, look) {
    const lines = String(text).split("\n"), out = [];
    let at = 0, fence = null, lastKind = "";
    const add = b => { out.push(b); lastKind = b.kind; return b; };
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i], start = at;
        at += line.length + 1;
        if (fence !== null) {
            if (/^\s*(```|~~~)/.test(line)) { fence.text = fence.lines.join("\n"); fence = null; }
            else fence.lines.push(line);
            continue;
        }
        if (/^\s*(```|~~~)/.test(line)) { fence = add({ kind: "code", text: "", lines: [] }); continue; }
        if (line.trim() === "") { if (out.length > 0 && lastKind !== "gap") add({ kind: "gap" }); continue; }
        let m = /^\s{0,3}(#{1,6})\s+(.*?)(\s+#+)?\s*$/.exec(line);
        if (m) { add({ kind: "heading", level: m[1].length, html: inline(m[2], look) }); continue; }
        if (i === 0) { add({ kind: "heading", level: 1, html: inline(line.trim(), look) }); continue; }
        if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(line)) { add({ kind: "rule" }); continue; }
        m = /^(\s*)((?:[-*+]|\d{1,9}[.)])\s+\[)( |x|X)\](?:\s+(.*))?$/.exec(line);
        if (m) {
            add({ kind: "task", depth: depth(m[1]), done: m[3] !== " ", at: start + m[1].length + m[2].length, html: inline(m[4] || "", look) });
            continue;
        }
        m = /^(\s*)([-*+]|\d{1,9}[.)])\s+(.*)$/.exec(line);
        if (m) {
            add({ kind: "item", depth: depth(m[1]), marker: /^\d/.test(m[2]) ? m[2].replace(")", ".") : "•", html: inline(m[3], look) });
            continue;
        }
        m = /^\s{0,3}>\s?(.*)$/.exec(line);
        if (m) {
            if (lastKind === "quote") out[out.length - 1].html += "<br>" + inline(m[1], look);
            else add({ kind: "quote", html: inline(m[1], look) });
            continue;
        }
        if (/^\s*\|.*\|\s*$/.test(line)) {
            if (lastKind === "table") out[out.length - 1].md += "\n" + line;
            else add({ kind: "table", md: line });
            continue;
        }
        if (lastKind === "lines") out[out.length - 1].html += "<br>" + inline(line, look);
        else add({ kind: "lines", html: inline(line, look) });
    }
    if (fence !== null) fence.text = fence.lines.join("\n");    // a fence never closed runs to the end
    while (out.length > 0 && out[out.length - 1].kind === "gap") out.pop();
    for (const b of out) delete b.lines;
    return out;
}

// The text with the box at <at> ticked or cleared, or null when <at> is not a box any more.
function ticked(text, at) {
    const t = String(text), c = t.charAt(at);
    if (at < 1 || t.charAt(at - 1) !== "[" || t.charAt(at + 1) !== "]" || (c !== " " && c !== "x" && c !== "X")) return null;
    return t.slice(0, at) + (c === " " ? "x" : " ") + t.slice(at + 1);
}
