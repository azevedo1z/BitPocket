"""Scrubs the raw captures: structure, enums, numbers and dates are kept; every
other string is replaced. Fails if a private string survives."""
import hashlib, json, os, re, sys, urllib.parse
RAW = "raw"; OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
KEEP = {"state", "role", "status", "type", "kind", "created_on", "updated_on", "date",
        "default_merge_strategy", "merge_strategies", "permission", "account_status",
        "ref_type"}
NAMES = ["user", "user_workspaces", ("repositories_0", "repositories"), "open_list", "reviewing",
         ("authored_0", "authored"), "branch_merge", "pipelines", "pipeline", "steps",
         "commits", "commit", "branches"] + [f"{k}_{s}" for k in
         ["detail", "activity", "comments", "diffstat", "statuses"] for s in ["open", "merged", "declined"]]
LIMIT = {"comments": 12, "activity": 12, "diffstat": 6, "open_list": 4, "reviewing": 4,
         "repositories": 4, "authored": 4, "statuses": 4, "pipelines": 6, "steps": 6, "commits": 5, "branches": 5}
counters = {}; mapping = {}; private = set()

def stable(kind, real, make):
    key = (kind, real)
    if key not in mapping:
        counters[kind] = counters.get(kind, 0) + 1
        mapping[key] = make(counters[kind])
    if isinstance(real, str) and len(real) >= 4: private.add(real)
    return mapping[key]

def fake_hash(real):
    return "".join(hashlib.sha256(("h" + real[: i + 1]).encode()).hexdigest()[0] for i in range(len(real)))

def fake_path(real):
    ext = os.path.splitext(real)[1]
    return stable("path", real, lambda n: f"src/file_{n}{ext if re.fullmatch(r'\.[A-Za-z0-9]{1,6}', ext) else ''}")

def fake_full(real):
    return stable("full", real, lambda n: f"acme/repo-{n}")

def href(real, ctx):
    u = urllib.parse.urlsplit(real)
    def seg(s):
        return s
    out = real
    for (kind, r), f in sorted(mapping.items(), key=lambda kv: -len(str(kv[0][1]))):
        if kind in ("full", "path", "uuid", "branch", "slug") and isinstance(r, str):
            for form in {r, urllib.parse.quote(r, safe=""), urllib.parse.quote(r)}:
                out = out.replace(form, urllib.parse.quote(f, safe="/") if form != r else f)
    out = re.sub(r"(?<![0-9a-zA-Z-])[0-9a-f]{7,40}(?![0-9a-zA-Z-])", lambda m: fake_hash(m.group(0)), out)
    return out

def scrub(node, key=None, parent=None):
    if isinstance(node, dict):
        return {k: scrub(v, k, key) for k, v in node.items()}
    if isinstance(node, list):
        return [scrub(v, key, parent) for v in node]
    if not isinstance(node, str) or key in KEEP:
        return node
    if key == "uuid": return stable("uuid", node, lambda n: "{00000000-0000-4000-8000-%012d}" % n)
    if key in ("display_name", "nickname", "username"): return stable("person", node, lambda n: f"User {n}")
    if key == "account_id": return stable("account", node, lambda n: f"account-{n}")
    if key == "hash": private.add(node); return fake_hash(node)
    if key == "path": return fake_path(node)
    if key == "full_name": return fake_full(node)
    if key == "slug": return stable("slug", node, lambda n: "acme" if n == 1 else f"acme-{n}")
    if key in ("ref_name", "source", "destination"): return stable("branch", node, lambda n: f"branch-{n}")
    if key == "name" and parent in ("state", "result", "stage", "trigger"): return node
    if key == "raw" and parent == "author": return stable("authorraw", node, lambda n: f"Author {n} <author{n}@example.com>")
    if key == "name":
        if parent == "branch": return stable("branch", node, lambda n: f"branch-{n}")
        if parent == "workspace": return stable("wsname", node, lambda n: "Acme" if n == 1 else f"Acme {n}")
        return stable("name", node, lambda n: f"Name {n}")
    if key in ("href", "next"): return ("HREF", node)
    if key == "html": private.add(node) if len(node) > 12 else None; return stable("html", node, lambda n: f"<p>Text {n}</p>")
    private.add(node) if len(node) > 12 else None
    return stable("text", node, lambda n: f"Text {n}")

def finish(node):
    if isinstance(node, dict): return {k: finish(v) for k, v in node.items()}
    if isinstance(node, list): return [finish(v) for v in node]
    if isinstance(node, tuple): return href(node[1], None)
    return node

def variety(kind, values):
    limit = LIMIT[kind]
    if len(values) <= limit: return values
    def shape(v):
        if kind == "comments":
            i = v.get("inline") or {}
            return ("parent" in v, bool(i), i.get("to") is not None, i.get("from") is not None, v.get("resolution") is not None, v.get("deleted"))
        if kind == "activity": return tuple(sorted(v.keys()))
        if kind == "pipelines":
            t = v.get("target") or {}
            return (json.dumps(v.get("state"), sort_keys=True), "pullrequest" in t, t.get("ref_type"))
        if kind == "diffstat": return (v.get("status"), v.get("old") is None, v.get("new") is None)
        return ()
    picked, seen = [], set()
    for v in values:
        if shape(v) not in seen: seen.add(shape(v)); picked.append(v)
    for v in values:
        if len(picked) >= limit: break
        if v not in picked: picked.append(v)
    ids = [id(v) for v in picked[:max(limit, len(seen))]]
    kept = [v for v in values if id(v) in ids]
    if kind == "comments":  # keep the parents of kept replies
        have = {v["id"] for v in kept}
        kept += [v for v in values if v["id"] in {k["parent"]["id"] for k in kept if "parent" in k} - have]
        kept.sort(key=lambda v: values.index(v))
    return kept

docs = {}
for entry in NAMES:
    src, dst = entry if isinstance(entry, tuple) else (entry, entry)
    p = os.path.join(RAW, src + ".json")
    if not os.path.exists(p): continue
    data = json.load(open(p, encoding="utf-8"))
    if dst == "user": data["links"] = {}  # personal URLs the app never reads
    kind = dst.split("_")[0] if dst.split("_")[0] in LIMIT else dst
    if isinstance(data.get("values"), list) and kind in LIMIT:
        trimmed = variety(kind, data["values"])
        if len(trimmed) < len(data["values"]) or "next" in data:
            data.pop("next", None)
        data["values"] = trimmed
    docs[dst] = scrub(data)
email = os.environ.get("BITPOCKET_SPIKE_EMAIL", "")
for dst, doc in docs.items():
    text = json.dumps(finish(doc), indent=2, ensure_ascii=False) + "\n"
    low = text.lower()
    leaks = [s for s in private if s.lower() in low and not re.fullmatch(r"(acme.*|User \d+|Text \d+|Name \d+|branch-\d+)", s)]
    if email and email.lower() in low: leaks.append("email")
    if leaks:
        print("LEAK in", dst, len(leaks), "strings; not written"); continue
    open(os.path.join(OUT, dst + ".json"), "w", encoding="utf-8", newline="\n").write(text)
    vals = json.loads(text).get("values")
    print("wrote", dst, "items" if vals is not None else "", len(vals) if vals is not None else "")
