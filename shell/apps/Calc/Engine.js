.pragma library
// Pure-JS math, variable, unit-conversion, base-conversion and inline-graph engine for Calculator.
// Safe recursive-descent parser (no eval). Runs identically in QML and Node.

var CONSTANTS = {
    pi: Math.PI,
    e: Math.E,
    tau: Math.PI * 2,
    phi: (1 + Math.sqrt(5)) / 2
};

// Unit groups: every unit maps to its group's base unit; n is how an answer writes it (MB, °F, km/h), whatever
// case it was typed in. Temperature is handled specially for affine offsets.
var UNITS = {
    // Length -> meters
    mm:  { g: "len", f: 0.001, n: "mm" },
    cm:  { g: "len", f: 0.01, n: "cm" },
    m:   { g: "len", f: 1, n: "m" },
    km:  { g: "len", f: 1000, n: "km" },
    in:  { g: "len", f: 0.0254, n: "in" },
    ft:  { g: "len", f: 0.3048, n: "ft" },
    yd:  { g: "len", f: 0.9144, n: "yd" },
    mi:  { g: "len", f: 1609.344, n: "mi" },
    nm:  { g: "len", f: 1852, n: "nmi" },
    // Mass -> grams
    mg:  { g: "mass", f: 0.001, n: "mg" },
    g:   { g: "mass", f: 1, n: "g" },
    kg:  { g: "mass", f: 1000, n: "kg" },
    oz:  { g: "mass", f: 28.349523125, n: "oz" },
    lb:  { g: "mass", f: 453.59237, n: "lb" },
    lbs: { g: "mass", f: 453.59237, n: "lb" },
    // Data -> bytes (decimal & binary)
    b:   { g: "data", f: 1, n: "B" },
    kb:  { g: "data", f: 1e3, n: "kB" },
    mb:  { g: "data", f: 1e6, n: "MB" },
    gb:  { g: "data", f: 1e9, n: "GB" },
    tb:  { g: "data", f: 1e12, n: "TB" },
    kib: { g: "data", f: 1024, n: "KiB" },
    mib: { g: "data", f: 1048576, n: "MiB" },
    gib: { g: "data", f: 1073741824, n: "GiB" },
    tib: { g: "data", f: 1099511627776, n: "TiB" },
    // Time -> seconds
    ms:  { g: "time", f: 0.001, n: "ms" },
    s:   { g: "time", f: 1, n: "s" },
    sec: { g: "time", f: 1, n: "s" },
    min: { g: "time", f: 60, n: "min" },
    h:   { g: "time", f: 3600, n: "h" },
    hr:  { g: "time", f: 3600, n: "h" },
    d:   { g: "time", f: 86400, n: "d" },
    day: { g: "time", f: 86400, n: "d" },
    wk:  { g: "time", f: 604800, n: "wk" },
    // Speed -> m/s
    mps: { g: "spd", f: 1, n: "m/s" },
    kph: { g: "spd", f: 1000 / 3600, n: "km/h" },
    kmh: { g: "spd", f: 1000 / 3600, n: "km/h" },
    mph: { g: "spd", f: 1609.344 / 3600, n: "mph" },
    kt:  { g: "spd", f: 1852 / 3600, n: "kn" },
    // Volume -> milliliters
    ml:  { g: "vol", f: 1, n: "mL" },
    l:   { g: "vol", f: 1000, n: "L" },
    cup: { g: "vol", f: 236.5882365, n: "cup" },
    floz:{ g: "vol", f: 29.5735295625, n: "fl oz" },
    gal: { g: "vol", f: 3785.411784, n: "gal" },
    // Angle -> radians
    rad: { g: "ang", f: 1, n: "rad" },
    deg: { g: "ang", f: Math.PI / 180, n: "°" },
    // Temperature (affine)
    c:   { g: "temp", f: 1, n: "°C" },
    f:   { g: "temp", f: 1, n: "°F" },
    k:   { g: "temp", f: 1, n: "K" }
};

function convertUnit(val, fromU, toU) {
    var a = UNITS[fromU], b = UNITS[toU];
    if (!a || !b || a.g !== b.g) return null;
    if (a.g === "temp") {
        var c = fromU === "c" ? val : (fromU === "f" ? (val - 32) * 5 / 9 : val - 273.15);
        return toU === "c" ? c : (toU === "f" ? c * 9 / 5 + 32 : c + 273.15);
    }
    return val * a.f / b.f;
}

function factorial(n) {
    if (n < 0 || n > 170 || Math.floor(n) !== n) return NaN;
    var r = 1;
    for (var i = 2; i <= n; i++) r *= i;
    return r;
}

// Angles in degrees or in radians: the sheet's own setting, passed to evaluateSheet and sampleGraph and kept here
// while they run. sin, cos and tan read their angle in it; asin, acos and atan answer in it.
var degrees = false;
function toRad(a) { return degrees ? a * Math.PI / 180 : a; }
function fromRad(a) { return degrees ? a * 180 / Math.PI : a; }
// The functions that take or give an angle, so the window can say which way angles are read when a line uses one.
var ANGLED = { sin: true, cos: true, tan: true, asin: true, acos: true, atan: true };

var FUNCS = {
    sin: function (a) { var r = Math.sin(toRad(a)); return Math.abs(r) < 1e-15 ? 0 : r; },
    cos: function (a) { var r = Math.cos(toRad(a)); return Math.abs(r) < 1e-15 ? 0 : r; },
    tan: function (a) { if (degrees && Math.abs(a % 180) === 90) return NaN; var r = Math.tan(toRad(a)); return Math.abs(r) < 1e-15 ? 0 : r; },
    asin: function (v) { return fromRad(Math.asin(v)); },
    acos: function (v) { return fromRad(Math.acos(v)); },
    atan: function (v) { return fromRad(Math.atan(v)); },
    sinh: Math.sinh,
    cosh: Math.cosh,
    tanh: Math.tanh,
    sqrt: Math.sqrt,
    cbrt: Math.cbrt,
    abs: Math.abs,
    ln: Math.log,
    log: Math.log10,
    log2: Math.log2,
    exp: Math.exp,
    floor: Math.floor,
    ceil: Math.ceil,
    round: Math.round,
    fact: factorial,
    min: Math.min,
    max: Math.max,
    pow: Math.pow
};

function tokenize(src) {
    var s = src
        .replace(/×/g, "*")
        .replace(/÷/g, "/")
        .replace(/−/g, "-")
        .replace(/π/g, "pi")
        .replace(/√\(/g, "sqrt(")
        .replace(/√([0-9.]+)/g, "sqrt($1)");
    // brackets: what each open bracket is, "f" after a function's name (its commas part its numbers) or "(".
    var tokens = [], i = 0, n = s.length, brackets = [];
    var grouped = /^[0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]+)?(?![0-9,]|\.[0-9])/;
    while (i < n) {
        var ch = s[i];
        if (ch === " " || ch === "\t") { i++; continue; }
        // A number grouped in thousands, as an answer is shown: "1,234,567.5". Inside a function's brackets a comma
        // parts its numbers instead: max(1,234) is two.
        if (/[0-9]/.test(ch) && brackets[brackets.length - 1] !== "f") {
            var g = s.slice(i).match(grouped);
            if (g && (i === 0 || !/[0-9.a-zA-Z_]/.test(s[i - 1]))) {
                tokens.push({ t: "num", v: Number(g[0].replace(/,/g, "")) });
                i += g[0].length; continue;
            }
        }
        // Hex / binary / octal literals
        if (ch === "0" && i + 1 < n && (s[i + 1] === "x" || s[i + 1] === "X")) {
            var j = i + 2;
            while (j < n && /[0-9a-fA-F_]/.test(s[j])) j++;
            tokens.push({ t: "num", v: parseInt(s.slice(i + 2, j).replace(/_/g, ""), 16) });
            i = j; continue;
        }
        if (ch === "0" && i + 1 < n && (s[i + 1] === "b" || s[i + 1] === "B")) {
            var jb = i + 2;
            while (jb < n && /[01_]/.test(s[jb])) jb++;
            tokens.push({ t: "num", v: parseInt(s.slice(i + 2, jb).replace(/_/g, ""), 2) });
            i = jb; continue;
        }
        if (ch === "0" && i + 1 < n && (s[i + 1] === "o" || s[i + 1] === "O")) {
            var jo = i + 2;
            while (jo < n && /[0-7_]/.test(s[jo])) jo++;
            tokens.push({ t: "num", v: parseInt(s.slice(i + 2, jo).replace(/_/g, ""), 8) });
            i = jo; continue;
        }
        if (/[0-9.]/.test(ch)) {
            var k = i;
            while (k < n && /[0-9._]/.test(s[k])) k++;
            if (k < n && (s[k] === "e" || s[k] === "E") && k + 1 < n && /[0-9+-]/.test(s[k + 1])) {
                k++;
                if (s[k] === "+" || s[k] === "-") k++;
                while (k < n && /[0-9]/.test(s[k])) k++;
            }
            var raw = s.slice(i, k).replace(/_/g, "");
            var num = Number(raw);
            if (isNaN(num)) return null;
            tokens.push({ t: "num", v: num });
            i = k; continue;
        }
        if (/[a-zA-Z_]/.test(ch)) {
            var m = i;
            while (m < n && /[a-zA-Z0-9_]/.test(s[m])) m++;
            tokens.push({ t: "id", v: s.slice(i, m).toLowerCase() });
            i = m; continue;
        }
        if ("+-*/^()%!,".indexOf(ch) >= 0) {
            if (ch === "(") brackets.push(tokens.length && tokens[tokens.length - 1].t === "id" && FUNCS[tokens[tokens.length - 1].v] ? "f" : "(");
            else if (ch === ")") brackets.pop();
            tokens.push({ t: "op", v: ch });
            i++; continue;
        }
        return null;
    }
    return tokens;
}

// Why the last parse gave no number, as a sentence for the row with its {placeholders} still in it, and what fills
// them (whyArgs): the window says it through Words.tr(why, whyArgs). "" when it did, or when nothing was asked.
var why = "";
var whyArgs = {};

function parseTokens(tokens, scope) {
    why = ""; whyArgs = {};
    if (!tokens || tokens.length === 0) return NaN;
    var pos = 0;
    function fail(reason, args) { if (!why) { why = reason; whyArgs = args || {}; } return NaN; }
    function peek() { return pos < tokens.length ? tokens[pos] : null; }
    function next() { return tokens[pos++]; }

    function parseExpr() {
        var left = parseTerm();
        while (peek() && peek().t === "op" && (peek().v === "+" || peek().v === "-")) {
            var op = next().v;
            // Handle "100 + 15%" -> 100 * (1 + 0.15)
            var saved = pos;
            var right = parseTerm();
            if (pos > saved && tokens[pos - 1] && tokens[pos - 1].t === "op" && tokens[pos - 1].v === "%") {
                left = op === "+" ? left + left * right : left - left * right;
            } else {
                left = op === "+" ? left + right : left - right;
            }
        }
        return left;
    }

    function parseTerm() {
        var left = parseUnary();
        while (peek()) {
            var tk = peek();
            if (tk.t === "op" && (tk.v === "*" || tk.v === "/" || tk.v === "%")) {
                var op = next().v;
                var right = parseUnary();
                if (op !== "*" && right === 0) fail("Nothing divides by zero");
                left = op === "*" ? left * right : (op === "/" ? left / right : left - right * Math.floor(left / right));
            } else if (tk.t === "id" || (tk.t === "op" && tk.v === "(")) {
                // Implicit multiplication: 2pi, 3(x+1), 2sin(x)
                left = left * parseUnary();
            } else {
                break;
            }
        }
        return left;
    }

    function parsePower() {
        // The sign wraps the power on the left. The exponent itself can be signed.
        var base = parsePostfix();
        if (peek() && peek().t === "op" && peek().v === "^") {
            next();
            return Math.pow(base, parseUnary());
        }
        return base;
    }

    function parseUnary() {
        if (peek() && peek().t === "op" && peek().v === "+") { next(); return parseUnary(); }
        if (peek() && peek().t === "op" && peek().v === "-") { next(); return -parseUnary(); }
        return parsePower();
    }

    function parsePostfix() {
        var v = parsePrimary();
        while (peek() && peek().t === "op" && (peek().v === "%" || peek().v === "!")) {
            // "10 % 3" is what is left of 10 after threes; "10%" and "200 + 10%" are a hundredth.
            var after = pos + 1 < tokens.length ? tokens[pos + 1] : null;
            if (peek().v === "%" && after && (after.t === "num" || after.t === "id" || (after.t === "op" && after.v === "("))) break;
            var op = next().v;
            v = op === "%" ? v / 100 : factorial(v);
        }
        return v;
    }

    function parsePrimary() {
        var tk = peek();
        if (!tk) return fail("Not finished");
        if (tk.t === "num") { next(); return tk.v; }
        if (tk.t === "op" && tk.v === "(") {
            next();
            var inner = parseExpr();
            if (peek() && peek().t === "op" && peek().v === ")") next();
            return inner;
        }
        if (tk.t === "id") {
            next();
            var name = tk.v;
            if (peek() && peek().t === "op" && peek().v === "(" && FUNCS[name]) {
                next();
                var args = [];
                if (!(peek() && peek().t === "op" && peek().v === ")")) {
                    args.push(parseExpr());
                    while (peek() && peek().t === "op" && peek().v === ",") {
                        next();
                        args.push(parseExpr());
                    }
                }
                if (peek() && peek().t === "op" && peek().v === ")") next();
                return FUNCS[name].apply(null, args);
            }
            if (scope && Object.prototype.hasOwnProperty.call(scope, name)) return scope[name];
            if (Object.prototype.hasOwnProperty.call(CONSTANTS, name)) return CONSTANTS[name];
            return fail(FUNCS[name] ? "{name} needs a number in brackets" : "No number is called {name}", { name: name });
        }
        return fail("Not finished");
    }

    var res = parseExpr();
    if (pos !== tokens.length) return fail("This does not read as a sum");
    if (!why && res !== res) why = "No real number answers this";
    if (!why && !isFinite(res)) why = "Too large to say";
    return res;
}

function formatNumber(n) {
    if (typeof n !== "number" || !isFinite(n)) return "";
    if (Object.is(n, -0)) n = 0;
    var abs = Math.abs(n);
    if (abs !== 0 && (abs >= 1e12 || abs < 1e-6)) {
        return n.toExponential(6).replace(/\.?0+e/, "e");
    }
    var rounded = Number(n.toPrecision(12));
    if (Math.abs(rounded - Math.round(rounded)) < 1e-11) rounded = Math.round(rounded);
    var str = String(rounded);
    var parts = str.split(".");
    parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
    return parts.join(".");
}

// Evaluate a single line given a mutable scope { varName: value, ans: prevValue }.
// Returns { ok, error, args, value, formatted, unit, assign, graphable, expr, angled }; error says why a line has no
// answer, as a sentence to translate with args filling its placeholders; angled: it uses sin, cos, tan or their
// inverses, so its answer depends on degrees or radians.
function evaluateLine(rawLine, scope) {
    var line = String(rawLine || "").trim();
    if (!line || line.indexOf("//") === 0 || line.indexOf("#") === 0) {
        return { ok: false, error: "", args: {}, value: NaN, formatted: "", unit: "", assign: "", graphable: false, expr: "", angled: false };
    }

    // Strip trailing inline comment
    var commentIdx = line.indexOf("//");
    if (commentIdx >= 0) line = line.slice(0, commentIdx).trim();

    // Assignment: "rent = 2400"
    var assign = "";
    var assignMatch = line.match(/^([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(.+)$/);
    if (assignMatch && !FUNCS[assignMatch[1].toLowerCase()]) {
        assign = assignMatch[1].toLowerCase();
        line = assignMatch[2].trim();
    }

    // Natural sugar: "25% of 480"
    var ofMatch = line.match(/^(.+?)\s*%\s+of\s+(.+)$/i);
    if (ofMatch) {
        line = "(" + ofMatch[1] + ") / 100 * (" + ofMatch[2] + ")";
    }

    var angled = false;
    // Unit conversion: "<expr> <fromUnit> in|to <toUnit>"; "212 °F in °C" reads as "212 f in c".
    // A unit written against its number ("120km", "212°F") needs a figure or a bracket before it: "costs to min" is
    // no number of seconds.
    var unitMatch = line.match(/^(.+?)(\s*)(°?[a-zA-Z]+)\s+(?:in|to)\s+(°?[a-zA-Z]+)$/i);
    if (unitMatch && !unitMatch[2] && !/[0-9.)]$/.test(unitMatch[1]) && unitMatch[3][0] !== "°") unitMatch = null;
    if (unitMatch) {
        var fromU = unitMatch[3].replace(/^°/, "").toLowerCase();
        var toU = unitMatch[4].replace(/^°/, "").toLowerCase();
        if (UNITS[fromU] && UNITS[toU] && UNITS[fromU].g !== UNITS[toU].g) {
            return { ok: false, error: "{from} and {to} measure different things", args: { from: UNITS[fromU].n, to: UNITS[toU].n },
                     value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line, angled: false };
        }
        if (UNITS[fromU] && UNITS[toU]) {
            var baseTokens = tokenize(unitMatch[1]);
            var baseVal = parseTokens(baseTokens, scope);
            if (isFinite(baseVal)) {
                var conv = convertUnit(baseVal, fromU, toU);
                if (conv !== null && isFinite(conv)) {
                    if (assign) scope[assign] = conv;
                    scope.ans = conv;
                    var shown = UNITS[toU].n;
                    return {
                        ok: true,
                        error: "",
                        args: {},
                        value: conv,
                        formatted: formatNumber(conv) + (shown === "°" ? "" : " ") + shown,
                        unit: shown,
                        assign: assign,
                        graphable: false,
                        expr: line,
                        angled: false
                    };
                }
            }
        }
    }

    // Check if expression uses free variable 'x' (not assigned in scope) for inline graphing
    var tokens = tokenize(line);
    if (!tokens) return { ok: false, error: "This does not read as a sum", args: {}, value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line, angled: false };

    var usesX = false;
    for (var i = 0; i < tokens.length; i++) {
        if (tokens[i].t === "id" && tokens[i].v === "x") usesX = true;
        if (tokens[i].t === "id" && ANGLED[tokens[i].v]) angled = true;
    }
    if (usesX && (!scope || !Object.prototype.hasOwnProperty.call(scope, "x"))) {
        // Probe the visible range on both sides of zero. sqrt(-x) and log(-x)
        // are both real curves even though neither has an answer at x = 1.
        var testScope = {};
        for (var k in scope) testScope[k] = scope[k];
        for (var probe = 0; probe <= 40; probe++) {
            testScope.x = probe === 0 ? 0 : (probe % 2 ? 1 : -1) * Math.ceil(probe / 2) / 2;
            if (!isFinite(parseTokens(tokens, testScope))) continue;
            return {
                ok: true,
                error: "",
                args: {},
                value: NaN,
                formatted: "f(x)",
                unit: "",
                assign: assign,
                graphable: true,
                expr: line,
                angled: angled
            };
        }
        // Not a curve either: the reason is the one found with x standing for a number.
        return { ok: false, error: why || "No answer", args: why ? whyArgs : {}, value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line, angled: angled };
    }

    var val = parseTokens(tokens, scope);
    if (!isFinite(val)) return { ok: false, error: why || "No answer", args: why ? whyArgs : {}, value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line, angled: angled };
    if (assign) scope[assign] = val;
    scope.ans = val;
    return {
        ok: true,
        error: "",
        args: {},
        value: val,
        formatted: formatNumber(val),
        unit: "",
        assign: assign,
        graphable: false,
        expr: line,
        angled: angled
    };
}

// Evaluate an array of line strings in sequence, cascading variables & ans. inDegrees: sin(30) is a half.
function evaluateSheet(lines, inDegrees) {
    degrees = !!inDegrees;
    var scope = {};
    var out = [];
    for (var i = 0; i < lines.length; i++) {
        var r = evaluateLine(lines[i], scope);
        r.scopeSnapshot = {};
        for (var k in scope) r.scopeSnapshot[k] = scope[k];
        out.push(r);
    }
    return out;
}

// Sample f(x) across [xMin, xMax] for inline graphing.
function sampleGraph(expr, scope, xMin, xMax, count, inDegrees) {
    degrees = !!inDegrees;
    var tokens = tokenize(expr);
    if (!tokens) return [];
    var pts = [];
    var s = {};
    for (var k in scope) s[k] = scope[k];
    for (var i = 0; i < count; i++) {
        var x = xMin + (xMax - xMin) * (i / (count - 1));
        s.x = x;
        var y = parseTokens(tokens, s);
        pts.push({ x: x, y: isFinite(y) ? y : null });
    }
    return pts;
}

// Scrub the first numeric literal in a line by delta steps (smart step sizing).
function scrubLine(line, steps) {
    // Keep exponents, comments, variable names and base prefixes intact.
    var body = String(line || "").split(/\/\/|#/)[0];
    // A number grouped in thousands ("1,234.50") changes as one and stays grouped.
    var m = body.match(/(^|[^a-zA-Z0-9_.,])(-?(?:\d{1,3}(?:,\d{3})+(?:\.\d+)?(?![\d,])|\d+\.\d+|\.\d+|\d+))/);
    if (!m || !steps) return line;
    var start = m.index + m[1].length;
    var numStr = m[2];
    var commas = numStr.indexOf(",") >= 0;
    if (/^-?0[xbo]/i.test(body.slice(start)) || body[start + numStr.length] === "_") return line;
    // The minus in "rent-2" belongs to the expression, not the number.
    if (numStr[0] === "-" && /[a-zA-Z0-9_)]\s*$/.test(body.slice(0, start))) {
        start++;
        numStr = numStr.slice(1);
    }
    var val = Number(numStr.replace(/,/g, ""));
    if (!isFinite(val)) return line;
    var dot = numStr.indexOf(".");
    var places = dot >= 0 ? numStr.length - dot - 1 : 0;
    var scale = Math.pow(10, places);
    var ticks = Math.round(val * scale) + steps * (!places && Math.abs(val) >= 1000 ? 10 : 1);
    if (!Number.isSafeInteger(ticks)) return line;
    var nextVal = (ticks / scale).toFixed(places);
    if (commas) {
        var halves = nextVal.split(".");
        halves[0] = halves[0].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        nextVal = halves.join(".");
    }
    return line.slice(0, start) + nextVal + line.slice(start + numStr.length);
}

// Alternate representations for the Result Lens.
function representations(val) {
    if (typeof val !== "number" || !isFinite(val)) return null;
    var intVal = Math.round(val);
    var isInt = Number.isSafeInteger(val);
    var sign = val < 0 ? "-" : "";
    return {
        plain: String(Number(val.toPrecision(12))),
        sci: val.toExponential(4),
        hex: isInt ? sign + "0x" + Math.abs(intVal).toString(16).toUpperCase() : "",
        bin: isInt && Math.abs(intVal) <= 0xffff ? sign + "0b" + Math.abs(intVal).toString(2) : "",
        pct: formatNumber(val * 100) + "%"
    };
}
