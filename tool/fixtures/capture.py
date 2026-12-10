"""Read-only capture of the responses BitPocket asks for. Prints structure only."""
import base64, json, os, re, sys, urllib.parse, urllib.request, urllib.error
REPO = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "raw")
os.makedirs(OUT, exist_ok=True)
AUTH = base64.b64encode(f'{os.environ["BITPOCKET_SPIKE_EMAIL"]}:{os.environ["BITPOCKET_SPIKE_TOKEN"]}'.encode()).decode()
API = "https://api.bitbucket.org/2.0/"
count = 0

def const(path, name):
    src = open(os.path.join(REPO, path), encoding="utf-8").read()
    m = re.search(r"const " + name + r" =\s*((?:'[^']*'\s*)+);", src)
    body = m.group(1)
    parts = re.findall(r"'([^']*)'", body)
    out = "".join(parts)
    for ref in re.findall(r"\$(\w+)", out):
        out = out.replace("$" + ref, const(path, ref))
    return out

PR = "lib/features/pull_requests/data/"
F = {
  "summary": const(PR + "pull_request_dtos.dart", "pullRequestSummaryFields"),
  "review": const(PR + "pull_request_dtos.dart", "pullRequestReviewFields"),
  "status": const(PR + "pull_request_dtos.dart", "buildStatusFields"),
  "detail": const(PR + "pull_request_detail_dtos.dart", "pullRequestDetailFields"),
  "activity": const(PR + "pull_request_detail_dtos.dart", "activityFields"),
  "merge": const(PR + "pull_request_detail_dtos.dart", "branchMergeFields"),
  "diffstat": const(PR + "diff_dtos.dart", "diffstatFields"),
  "comments": const(PR + "diff_dtos.dart", "commentFields"),
  "repos": const("lib/features/repositories/data/repository_dtos.dart", "repositoryFields"),
}

def get(path, query=None, name=None, text=False):
    global count
    count += 1
    url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
    req = urllib.request.Request(url, headers={"Authorization": "Basic " + AUTH, "User-Agent": "capture"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode("utf-8")
            headers = dict(r.headers)
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, "for", name or path.split("/")[-1])
        return None, {}
    data = raw if text else json.loads(raw)
    if name:
        with open(os.path.join(OUT, name + (".diff" if text else ".json")), "w", encoding="utf-8") as f:
            f.write(raw if text else json.dumps(data, indent=1))
    return data, headers

def capture_pull_requests():
    user, headers = get("user", name="user")
    me = user["uuid"]
    print("scopes:", headers.get("x-oauth-scopes") or headers.get("X-OAuth-Scopes"))
    ws, _ = get("user/workspaces", {"pagelen": 100}, "user_workspaces")
    slugs = [w["workspace"]["slug"] for w in ws["values"]]
    print("workspaces:", len(slugs))
    best = None; closed = {}
    repos_all = []
    for i, slug in enumerate(slugs):
        repos, _ = get(f"repositories/{slug}", {"pagelen": 100, "fields": F["repos"]}, f"repositories_{i}")
        repos_all += [r["full_name"] for r in repos["values"]]
        get(f"workspaces/{slug}/pullrequests/{urllib.parse.quote(me)}", {"state": "OPEN", "pagelen": 50, "fields": F["review"]}, f"authored_{i}")
    print("repositories (first pages):", len(repos_all))
    scan = {"MERGED": None, "DECLINED": None}
    for full in repos_all[:25]:
        lst, _ = get(f"repositories/{full}/pullrequests", {"state": "OPEN", "pagelen": 50, "fields": "values.id,values.comment_count"})
        for pr in (lst or {}).get("values", []):
            if best is None or pr["comment_count"] > best[2]:
                best = (full, pr["id"], pr["comment_count"])
        for state in scan:
            if scan[state] and scan[state][2] > 0: continue
            lst, _ = get(f"repositories/{full}/pullrequests", {"state": state, "pagelen": 10, "sort": "-updated_on", "fields": "values.id,values.comment_count"})
            for pr in (lst or {}).get("values", []):
                if scan[state] is None or pr["comment_count"] > scan[state][2]:
                    scan[state] = (full, pr["id"], pr["comment_count"])
        if best and best[2] > 0 and all(v and v[2] > 0 for v in scan.values()): break
    print("open PR chosen has comments:", best and best[2], "| merged:", scan["MERGED"] and scan["MERGED"][2], "| declined:", scan["DECLINED"] and scan["DECLINED"][2])
    targets = {"open": best, "merged": scan["MERGED"], "declined": scan["DECLINED"]}
    json.dump(targets, open(os.path.join(OUT, "_targets.json"), "w"))
    for label, t in targets.items():
        if not t: continue
        full, pid, _ = t
        base = f"repositories/{full}/pullrequests/{pid}"
        detail, _ = get(base, {"fields": F["detail"]}, f"detail_{label}")
        get(base, None, f"detail_{label}_full")
        get(base + "/activity", {"pagelen": 50, "fields": F["activity"]}, f"activity_{label}")
        get(base + "/comments", {"pagelen": 100, "fields": F["comments"]}, f"comments_{label}")
        get(base + "/comments", {"pagelen": 100}, f"comments_{label}_full")
        get(base + "/statuses", {"pagelen": 100, "fields": F["status"]}, f"statuses_{label}")
        ds, _ = get(base + "/diffstat", {"pagelen": 500, "fields": F["diffstat"]}, f"diffstat_{label}")
        if label == "open":
            get(f"repositories/{full}/pullrequests", {"state": "OPEN", "pagelen": 50, "sort": "-updated_on", "fields": F["summary"]}, "open_list")
            get(f"repositories/{full}/pullrequests", {"q": f'state="OPEN" AND reviewers.uuid="{me}"', "pagelen": 50, "fields": F["review"]}, "reviewing")
            dest = detail["destination"]["branch"]["name"]
            get(f"repositories/{full}/refs/branches/{urllib.parse.quote(dest, safe='')}", {"fields": F["merge"]}, "branch_merge")
            get(f"repositories/{full}/refs/branches/{urllib.parse.quote(dest, safe='')}", {"fields": "target.hash"}, "branch_tip")
            files = [f for f in (ds or {}).get("values", []) if f.get("new")]
            if files:
                small = min(files, key=lambda f: f.get("lines_added", 0) + f.get("lines_removed", 0) or 10**6)
                get(base + "/diff", {"path": small["new"]["path"]}, "file_diff", text=True)
    return repos_all

def capture_pipelines(repos_all):
    P = "lib/features/pipelines/data/pipeline_dtos.dart"
    for full in repos_all:
        runs, _ = get(f"repositories/{full}/pipelines", {"sort": "-created_on", "pagelen": 20, "fields": const(P, "pipelineRunsFields")}, "pipelines")
        if not (runs or {}).get("values"): continue
        uuid = urllib.parse.quote(runs["values"][0]["uuid"])
        get(f"repositories/{full}/pipelines/{uuid}", {"fields": const(P, "pipelineRunFields")}, "pipeline")
        get(f"repositories/{full}/pipelines/{uuid}/steps", {"pagelen": 100, "fields": const(P, "pipelineStepsFields")}, "steps")
        print("pipelines captured:", len(runs["values"]), "runs")
        return
    print("no repository with pipeline runs")


def capture_commits(repos_all):
    C = "lib/features/commits/data/commit_dtos.dart"
    D = "lib/features/pull_requests/data/diff_dtos.dart"
    full = repos_all[0]
    commits, _ = get(f"repositories/{full}/commits", {"pagelen": 30, "fields": const(C, "commitsFields")}, "commits")
    get(f"repositories/{full}/refs/branches", {"pagelen": 100, "sort": "-target.date", "fields": const(C, "branchesFields")}, "branches")
    h = commits["values"][0]["hash"]
    get(f"repositories/{full}/commit/{h}", {"fields": const(C, "commitFields")}, "commit")
    get(f"repositories/{full}/diffstat/{h}", {"pagelen": 500, "fields": const(D, "diffstatFields")}, "diffstat_commit")
    print("commits captured:", len(commits["values"]))

def repository_names():
    ws, _ = get("user/workspaces", {"pagelen": 100})
    names = []
    for w in ws["values"]:
        repos, _ = get(f"repositories/{w['workspace']['slug']}", {"pagelen": 100, "fields": "values.full_name"})
        names += [r["full_name"] for r in repos["values"]]
    return names

if "--only-commits" in sys.argv:
    capture_commits(repository_names())
elif "--only-pipelines" in sys.argv:
    ws, _ = get("user/workspaces", {"pagelen": 100})
    repos_all = []
    for w in ws["values"]:
        repos, _ = get(f"repositories/{w['workspace']['slug']}", {"pagelen": 100, "fields": "values.full_name"})
        repos_all += [r["full_name"] for r in repos["values"]]
    capture_pipelines(repos_all)
else:
    names = capture_pull_requests()
    capture_pipelines(names)
    capture_commits(names)
print("requests made:", count)
