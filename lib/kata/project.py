"""Kata project snapshots. Parse source, never import or run it here."""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile

SOURCE = {".qml", ".js"}
DATA = {".json", ".csv", ".txt", ".md", ".png", ".jpg", ".jpeg", ".webp"}
TEXT = {".json", ".csv", ".txt", ".md"}
MAX_SOURCE = 512 * 1024
MAX_DATA = 32 * 1024 * 1024
MAX_FILES = 96
FIELDS = set("""id name title label text type value description items data children
    rows columns chapters verses books number key group category tags date time
    start end status count amount price unit created updated author year pages
    width height image path url x y color latitude longitude""".split())


def require(condition):
    if not condition:
        raise ValueError("invalid project")


def unique(pairs):
    obj = dict(pairs)
    require(len(obj) == len(pairs))
    return obj


def parse(raw):
    return json.loads(raw, object_pairs_hook=unique, parse_constant=lambda _: require(False))


def path_check(name, allowed):
    require(isinstance(name, str) and len(name) <= 200)
    parts = name.split("/")
    require(len(parts) <= 8 and all(
        re.fullmatch(r"[\w][\w. -]{0,95}", part) and not part.endswith((" ", "."))
        for part in parts))
    require(parts[0].lower() not in ("takumi", "project.json"))
    require(PurePosixPath(name).suffix.lower() in allowed)


def read(path, limit):
    # Never block on a named pipe or follow an app-supplied symlink.
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as stream:
        require(stat.S_ISREG(os.fstat(stream.fileno()).st_mode))
        raw = stream.read(limit + 1)
        require(len(raw) <= limit)
        return raw


def validate(files):
    require(len(files) <= MAX_FILES and len(files) == len({p.casefold() for p in files}))
    for code, maximum in [(True, MAX_SOURCE), (False, MAX_DATA)]:
        require(sum(len(raw) for p, raw in files.items() if is_source(p) == code) <= maximum)


def is_source(path):
    return PurePosixPath(path).suffix.lower() in SOURCE


def snapshot(folder):
    # QML and JS are project source. Only declared assets or literal resource
    # references in older projects are carried over. Never sweep up runtime data.
    require(not folder.is_symlink())
    meta = parse(read(folder / "project.json", 65536))
    files = {}
    for root, dirs, names in os.walk(folder, onerror=raise_error):
        dirs[:] = [d for d in dirs if not d.startswith(".") and d != "Takumi"]
        for d in dirs:
            require(not (Path(root) / d).is_symlink())
        for name in names:
            # A local module descriptor or precompiled unit could load code
            # unseen by the source reviewer.
            require(name != "qmldir" and Path(name).suffix.lower() not in (".mjs", ".qmlc", ".jsc"))
            if name.startswith(".") or not is_source(name):
                continue
            path = Path(root) / name
            key = path.relative_to(folder).as_posix()
            path_check(key, SOURCE)
            files[key] = read(path, 200000)
            validate(files)
    require("Main.qml" in files)
    assets = meta.get("assets")
    legacy = assets is None
    if legacy:
        assets = set()
        for key, raw in files.items():
            for name in re.findall(r"""Qt\.resolvedUrl\(\s*["']([^'"]+)["']\s*\)""", raw.decode()):
                if Path(name).suffix.lower() in DATA:
                    assets.add(str(PurePosixPath(key).parent / name))
    require(isinstance(assets, (list, set)) and len(assets) <= MAX_FILES)
    for key in assets:
        path_check(key, DATA)
        path = folder / key
        require(not any(p.is_symlink() for p in path.parents if p != folder and folder in p.parents))
        if legacy and not os.path.lexists(path):
            continue
        files[key] = read(path, MAX_DATA)
        validate(files)
    return files, meta


def raise_error(error):
    raise error


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def inspect(info):
    files, meta = snapshot(Path(info["folder"]))
    rows = []
    seen = hashlib.sha256()
    controls = Path(info["folder"]) / "Takumi"
    if controls.is_symlink():
        seen.update(os.fsencode(controls.resolve()))
    else:
        require(not controls.exists())
    for name, data in sorted(files.items(), key=lambda kv: (kv[0] != "Main.qml", kv[0])):
        code = is_source(name)
        seen.update(name.encode() + b"\0" + hashlib.sha256(data).digest())
        row = dict(path=name, bytes=len(data), kind="source" if code else "asset",
                   change=meta.get("changes", {}).get(name, "kept"))
        if code:
            row["text"] = data.decode()
        rows.append(row)
    return dict(info, files=rows, seen=seen.hexdigest(), removed=meta.get("removed", []))


def shape(value, depth=0):
    # Structure only. Never put sample values or arbitrary dictionary keys in the request.
    if depth == 5:
        return "…"
    if isinstance(value, list):
        return [shape(value[0], depth + 1)] if value else []
    if isinstance(value, dict):
        return {k: shape(v, depth + 1) for k, v in list(value.items())[:10] if k in FIELDS}
    return "boolean" if isinstance(value, bool) else "number" if isinstance(value, (float, int)) else "string" if isinstance(value, str) else "null"


def prepare(work, source, attachments):
    request = parse((work / "request").read_bytes())
    files = snapshot(Path(source).parent)[0] if source else {}
    baseline = {p: digest(data) for p, data in files.items()}
    seen = set()
    for attachment in attachments:
        path = Path(attachment)
        path_check(path.name, DATA)
        require(path.name not in seen)
        seen.add(path.name)
        files[path.name] = read(path, MAX_DATA)
        validate(files)
    # Freeze the files the user chose before asking the assistant. Changes in
    # the original while the response is pending cannot enter the new copy.
    frozen = work / "files"
    frozen.mkdir()
    for name, raw in sorted(files.items()):
        dest = frozen / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(raw)
        if name == "Main.qml":
            request["source"] = raw.decode()
        elif is_source(name):
            request.setdefault("files", {})[name] = raw.decode()
        else:
            item = {"path": name, "bytes": len(raw)}
            if name.lower().endswith(".json"):
                try:
                    structure = shape(json.loads(raw))
                    if len(json.dumps(structure)) <= 2000:
                        item["shape"] = structure
                except (ValueError, RecursionError):
                    pass
            request.setdefault("assets", []).append(item)
    (work / "baseline").write_text(json.dumps(baseline))
    (work / "request").write_text(json.dumps(request, ensure_ascii=False))


def exchange(work, seen=None, reply=None):
    # The exported packet has exactly the provider's input. Bind the review
    # token to local bytes too, even when the JSON shape and length match.
    packet = dict(system=(work / "system.txt").read_text(),
                  request=parse((work / "request").read_bytes()))
    files = work / "files"
    manifest = {str(p.relative_to(files)): digest(p.read_bytes())
                for p in files.rglob("*") if p.is_file()}
    token = digest(json.dumps([packet, manifest], sort_keys=True).encode())
    if reply is None:
        print(json.dumps(dict(packet, seen=token), ensure_ascii=False))
        return
    if seen != token:
        sys.exit(6)
    answer = read(Path(reply), 2097152).decode()
    require("\0" not in answer and answer.lstrip().startswith("{"))
    print(answer)


def response(work):
    draft = (work / "draft").read_text()
    if not draft.lstrip().startswith("{"):
        title = re.match(r"// Title: ([^\r\n]+)", draft)
        return dict(title=title[1] if title else "", files={"Main.qml": draft})
    obj = parse(draft)
    require(isinstance(obj, dict) and set(obj) <= {"files", "title", "remove"})
    require(isinstance(obj.get("title", ""), str) and isinstance(obj.get("files"), dict))
    require(isinstance(obj.get("remove", []), list))
    return obj


def check_code(stage, files):
    require("Main.qml" in files and re.search(rb"(?m)^\s*import\s+Quickshell(?:\s|$)", files["Main.qml"]))
    formatter = "/usr/lib/qt6/bin/qmlformat"
    if not os.access(formatter, os.X_OK):
        formatter = shutil.which("qmlformat")
    require(formatter)
    for name, raw in files.items():
        if not is_source(name):
            continue
        require(raw.strip() and b"\0" not in raw)
        for imp in re.findall(r"""(?m)^\s*\.?import\s+["']([^"']+)["']""", raw.decode()):
            target = os.path.normpath(str(PurePosixPath(name).parent / imp))
            require(not target.startswith(("/", "../")) and target != "..")
            require(target == "." or target in files or any(p.startswith(target + "/") for p in files)
                    or (target.startswith("Takumi/") and (stage / target).is_dir()))
        subprocess.run([formatter, str(stage / name)], check=True, timeout=10,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def publish(work, target, title, base):
    draft = response(work)
    baseline = parse((work / "baseline").read_bytes())
    root = work / "files"
    files = {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob("*") if p.is_file()}
    changes = draft["files"]
    removed = draft.get("remove", [])
    require(changes or removed)
    for key in removed:
        path_check(key, SOURCE)
        require(key in files and key not in changes and key != "Main.qml")
        del files[key]
    for key, content in changes.items():
        path_check(key, SOURCE | TEXT)
        require(isinstance(content, str) and "\0" not in content)
        data = content.encode()
        require(len(data) <= 200000)
        if not is_source(key):
            require(key not in files)  # Local assets may only be replaced by their owner.
            if key.lower().endswith(".json"):
                parse(content)
        files[key] = data
    validate(files)
    # A local QML type is often used without an import. Catch the common
    # dangling delegate when a revision retires a component but keeps a caller.
    for key in removed:
        if key.lower().endswith(".qml"):
            stem = Path(key).stem
            if not any(Path(p).stem == stem and p.endswith(".qml") for p in files):
                use = rb"(?m)^\s*(?:[\w.]+\s*:\s*)?(?:\w+\.)?" + re.escape(stem.encode()) + rb"\s*\{"
                require(not any(re.search(use, raw) for p, raw in files.items() if p.endswith(".qml")))
    meta = dict(name=title, generated=True, removed=removed,
                assets=[key for key in files if not is_source(key)],
                changes={p: "added" if p not in baseline else "kept" if baseline[p] == digest(raw)
                         else "changed" for p, raw in files.items()})
    stage_project(target, base, files, meta, validate_source=True)


def stage_project(target, base, files, meta, *, validate_source):
    target.parent.mkdir(parents=True, exist_ok=True)
    require(not target.parent.is_symlink() and not os.path.lexists(target))
    # Stage on the destination filesystem. Discovery never sees half a project.
    stage = Path(tempfile.mkdtemp(prefix=".draft-", dir=target.parent))
    try:
        for name, raw in files.items():
            dest = stage / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            with dest.open("xb") as out:
                out.write(raw)
        (stage / "Takumi").symlink_to(base / "shell/apps")
        (stage / "project.json").write_text(json.dumps(meta, ensure_ascii=False))
        if validate_source:
            check_code(stage, files)
        require(not os.path.lexists(target))
        stage.rename(target)
    finally:
        if stage.exists():
            shutil.rmtree(stage)
    print(target / "Main.qml")


def main(action, *args):
    if action == "template":
        base = Path(args[0])
        files, meta = snapshot(base / "default/kata/folio")
        meta["name"] = args[2]
        stage_project(Path(args[1]), base, files, meta, validate_source=False)
    elif action == "prepare":
        prepare(Path(args[0]), args[1], args[2:])
    elif action == "exchange":
        exchange(Path(args[0]), *args[1:])
    elif action == "title":
        title = response(Path(args[0])).get("title", "").strip()
        require(not re.search(r'[\x00-\x1f\x7f"]', title))
        print(title[:48])
    elif action == "publish":
        # Let the staging directory's finally block run on cancellation.
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
        publish(Path(args[0]), Path(args[1]), args[2], Path(args[3]))
    elif action == "inspect":
        print(json.dumps(inspect(json.load(sys.stdin)), ensure_ascii=False))
    else:
        raise ValueError()


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (ValueError, TypeError, AttributeError, OSError, RecursionError, subprocess.SubprocessError):
        sys.exit(5)
