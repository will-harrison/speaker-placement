"""One time: an internal TestFlight group that gets every build, holding only the account's owner."""

import json

from testflight_notes import BUNDLE_ID, call, find


def quietly(*request):
    try:
        return call(*request)
    except json.JSONDecodeError:  # Apple answers 204 with no body
        return {}


app = next(a["id"] for a in find("apps", bundleId=BUNDLE_ID) if a["attributes"]["bundleId"] == BUNDLE_ID)
owners = [u["attributes"] for u in call("GET", "users?limit=200")["data"] if "ACCOUNT_HOLDER" in u["attributes"]["roles"]]
assert len(owners) == 1, f"{len(owners)} account holders"
owner = owners[0]
for private in (owner["username"], owner["firstName"], owner["lastName"]):
    print(f"::add-mask::{private}")  # the log is public

group = next((g for g in find("betaGroups", app=app) if g["attributes"]["isInternalGroup"]), None)
if not group:
    group = call("POST", "betaGroups", {"data": {
        "type": "betaGroups",
        "attributes": {"name": "Internal", "isInternalGroup": True, "hasAccessToAllBuilds": True},
        "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]
print("Group:", {k: group["attributes"].get(k) for k in ("name", "isInternalGroup", "hasAccessToAllBuilds")})

def show(testers):
    return [{k: t["attributes"].get(k) for k in ("inviteType", "state")} | {"id": t["id"][:8]} for t in testers]


def attempt(what, *request):
    try:
        quietly(*request)
        print(what, "worked")
        return True
    except SystemExit as error:
        print(what, "failed:", error)


for build in find("builds", app=app):
    print("Build", build["attributes"]["version"], build["attributes"]["processingState"],
          call("GET", f"builds/{build['id']}/buildBetaDetail")["data"]["attributes"])
known = find("betaTesters", email=owner["username"])
print("Known:", show(known))
others = [g for g in call("GET", "betaGroups?limit=50")["data"] if g["attributes"]["isInternalGroup"]]
for other in others:
    testers = call("GET", f"betaGroups/{other['id']}/betaTesters")["data"]
    print("Internal group", other["attributes"]["name"], show(testers))
    known += [t for t in testers if t["attributes"].get("email", "").lower() == owner["username"].lower()]
inside = call("GET", f"betaGroups/{group['id']}/betaTesters")["data"]
ids = {t["id"] for t in known}
if not inside:
    attempt("Creating", "POST", "betaTesters", {"data": {
        "type": "betaTesters",
        "attributes": {"email": owner["username"], "firstName": owner["firstName"], "lastName": owner["lastName"]},
        "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}}}}) or any(
            attempt(f"Adding {i[:8]}", "POST", f"betaTesters/{i}/relationships/betaGroups",
                    {"data": [{"type": "betaGroups", "id": group["id"]}]}) for i in ids)
    inside = call("GET", f"betaGroups/{group['id']}/betaTesters")["data"]
print("Testers:", len(inside), show(inside))
