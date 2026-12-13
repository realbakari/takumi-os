.pragma library
// Pure-JS math, variable, unit-conversion, base-conversion and inline-graph engine for Calculator.
// Safe recursive-descent parser (no eval). Runs identically in QML and Node.

var CONSTANTS = {
    pi: Math.PI,
    e: Math.E,
    tau: Math.PI * 2,
    phi: (1 + Math.sqrt(5)) / 2
};

// Unit groups: every unit maps to its group's base unit.
// Temperature is handled specially for affine offsets.
var UNITS = {
    // Length -> meters
    mm:  { g: "len", f: 0.001 },
    cm:  { g: "len", f: 0.01 },
    m:   { g: "len", f: 1 },
    km:  { g: "len", f: 1000 },
    in:  { g: "len", f: 0.0254 },
    ft:  { g: "len", f: 0.3048 },
    yd:  { g: "len", f: 0.9144 },
    mi:  { g: "len", f: 1609.344 },
    nm:  { g: "len", f: 1852 },
    // Mass -> grams
    mg:  { g: "mass", f: 0.001 },
    g:   { g: "mass", f: 1 },
    kg:  { g: "mass", f: 1000 },
    oz:  { g: "mass", f: 28.349523125 },
    lb:  { g: "mass", f: 453.59237 },
    lbs: { g: "mass", f: 453.59237 },
    // Data -> bytes (decimal & binary)
    b:   { g: "data", f: 1 },
    kb:  { g: "data", f: 1e3 },
    mb:  { g: "data", f: 1e6 },
    gb:  { g: "data", f: 1e9 },
    tb:  { g: "data", f: 1e12 },
    kib: { g: "data", f: 1024 },
    mib: { g: "data", f: 1048576 },
    gib: { g: "data", f: 1073741824 },
    tib: { g: "data", f: 1099511627776 },
    // Time -> seconds
    ms:  { g: "time", f: 0.001 },
    s:   { g: "time", f: 1 },
    sec: { g: "time", f: 1 },
    min: { g: "time", f: 60 },
    h:   { g: "time", f: 3600 },
    hr:  { g: "time", f: 3600 },
    d:   { g: "time", f: 86400 },
    day: { g: "time", f: 86400 },
    wk:  { g: "time", f: 604800 },
    // Speed -> m/s
    mps: { g: "spd", f: 1 },
    kph: { g: "spd", f: 1000 / 3600 },
    kmh: { g: "spd", f: 1000 / 3600 },
    mph: { g: "spd", f: 1609.344 / 3600 },
    kt:  { g: "spd", f: 1852 / 3600 },
    // Volume -> milliliters
    ml:  { g: "vol", f: 1 },
    l:   { g: "vol", f: 1000 },
    cup: { g: "vol", f: 236.5882365 },
    floz:{ g: "vol", f: 29.5735295625 },
    gal: { g: "vol", f: 3785.411784 },
    // Angle -> radians
    rad: { g: "ang", f: 1 },
    deg: { g: "ang", f: Math.PI / 180 },
    // Temperature (affine)
    c:   { g: "temp", f: 1 },
    f:   { g: "temp", f: 1 },
    k:   { g: "temp", f: 1 }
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

var FUNCS = {
    sin: Math.sin,
    cos: Math.cos,
    tan: Math.tan,
    asin: Math.asin,
    acos: Math.acos,
    atan: Math.atan,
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
    var tokens = [], i = 0, n = s.length;
    while (i < n) {
        var ch = s[i];
        if (ch === " " || ch === "\t") { i++; continue; }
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
            tokens.push({ t: "op", v: ch });
            i++; continue;
        }
        return null;
    }
    return tokens;
}

// Why the last parse gave no number, as a sentence for the row: "" when it did, or when nothing was asked.
var why = "";

function parseTokens(tokens, scope) {
    why = "";
    if (!tokens || tokens.length === 0) return NaN;
    var pos = 0;
    function fail(reason) { if (!why) why = reason; return NaN; }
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
            return fail(FUNCS[name] ? name + " needs a number in brackets" : "No number is called " + name);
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
// Returns { ok, error, value, formatted, unit, assign, graphable, expr }; error says why a line has no answer.
function evaluateLine(rawLine, scope) {
    var line = String(rawLine || "").trim();
    if (!line || line.indexOf("//") === 0 || line.indexOf("#") === 0) {
        return { ok: false, error: "", value: NaN, formatted: "", unit: "", assign: "", graphable: false, expr: "" };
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

    // Unit conversion: "<expr> <fromUnit> in|to <toUnit>"
    var unitMatch = line.match(/^(.+?)\s+([a-zA-Z]+)\s+(?:in|to)\s+([a-zA-Z]+)$/i);
    if (unitMatch) {
        var fromU = unitMatch[2].toLowerCase();
        var toU = unitMatch[3].toLowerCase();
        if (UNITS[fromU] && UNITS[toU] && UNITS[fromU].g !== UNITS[toU].g) {
            return { ok: false, error: fromU + " and " + toU + " measure different things", value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line };
        }
        if (UNITS[fromU] && UNITS[toU]) {
            var baseTokens = tokenize(unitMatch[1]);
            var baseVal = parseTokens(baseTokens, scope);
            if (isFinite(baseVal)) {
                var conv = convertUnit(baseVal, fromU, toU);
                if (conv !== null && isFinite(conv)) {
                    if (assign) scope[assign] = conv;
                    scope.ans = conv;
                    return {
                        ok: true,
                        value: conv,
                        formatted: formatNumber(conv) + " " + toU,
                        unit: toU,
                        assign: assign,
                        graphable: false,
                        expr: line
                    };
                }
            }
        }
    }

    // Check if expression uses free variable 'x' (not assigned in scope) for inline graphing
    var tokens = tokenize(line);
    if (!tokens) return { ok: false, error: "This does not read as a sum", value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line };

    var usesX = false;
    for (var i = 0; i < tokens.length; i++) {
        if (tokens[i].t === "id" && tokens[i].v === "x") { usesX = true; break; }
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
                value: NaN,
                formatted: "f(x)",
                unit: "",
                assign: assign,
                graphable: true,
                expr: line
            };
        }
        // Not a curve either: the reason is the one found with x standing for a number.
        return { ok: false, error: why || "No answer", value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line };
    }

    var val = parseTokens(tokens, scope);
    if (!isFinite(val)) return { ok: false, error: why || "No answer", value: NaN, formatted: "", unit: "", assign: assign, graphable: false, expr: line };
    if (assign) scope[assign] = val;
    scope.ans = val;
    return {
        ok: true,
        value: val,
        formatted: formatNumber(val),
        unit: "",
        assign: assign,
        graphable: false,
        expr: line
    };
}

// Evaluate an array of line strings in sequence, cascading variables & ans.
function evaluateSheet(lines) {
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
function sampleGraph(expr, scope, xMin, xMax, count) {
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
    var m = body.match(/(^|[^a-zA-Z0-9_.])(-?(?:\d+\.\d+|\.\d+|\d+))/);
    if (!m || !steps) return line;
    var start = m.index + m[1].length;
    var numStr = m[2];
    if (/^-?0[xbo]/i.test(body.slice(start)) || body[start + numStr.length] === "_") return line;
    // The minus in "rent-2" belongs to the expression, not the number.
    if (numStr[0] === "-" && /[a-zA-Z0-9_)]\s*$/.test(body.slice(0, start))) {
        start++;
        numStr = numStr.slice(1);
    }
    var val = Number(numStr);
    if (!isFinite(val)) return line;
    var dot = numStr.indexOf(".");
    var places = dot >= 0 ? numStr.length - dot - 1 : 0;
    var scale = Math.pow(10, places);
    var ticks = Math.round(val * scale) + steps * (!places && Math.abs(val) >= 1000 ? 10 : 1);
    if (!Number.isSafeInteger(ticks)) return line;
    var nextVal = (ticks / scale).toFixed(places);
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
