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

inside = call("GET", f"betaGroups/{group['id']}/betaTesters")["data"]
if not inside:
    known = find("betaTesters", email=owner["username"])
    if known:
        quietly("POST", f"betaGroups/{group['id']}/relationships/betaTesters",
                {"data": [{"type": "betaTesters", "id": known[0]["id"]}]})
    else:
        call("POST", "betaTesters", {"data": {
            "type": "betaTesters",
            "attributes": {"email": owner["username"], "firstName": owner["firstName"], "lastName": owner["lastName"]},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}}}})
    inside = call("GET", f"betaGroups/{group['id']}/betaTesters")["data"]
print("Testers:", len(inside), [t["attributes"].get("state") for t in inside])
for build in find("builds", app=app):
    print("Build", build["attributes"]["version"], build["attributes"]["processingState"],
          call("GET", f"builds/{build['id']}/buildBetaDetail")["data"]["attributes"])
