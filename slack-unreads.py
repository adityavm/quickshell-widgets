#!/usr/bin/python3
"""Unread Slack conversations, for the Glance widget.

Prints one JSON object:

    {"ok": true, "channels": [{"name", "kind", "count"}], "more": n,
     "checked": n, "total": n, "stale": bool}
    {"ok": false, "error": "..."}
    {"ok": false, "noToken": true, ...}    no token stored: the glance hides Slack

The token is a Slack user token (xoxp-...) kept in the login Keychain under
the service named by `slack-keychain` in ~/.config/widgets/glance.conf (see
slack-token.sh). It is read with /usr/bin/security and only used in this
process: never printed, logged, passed as an argument or written to disk.

Only DMs and group DMs are watched. Slack has no "what is unread" call for
user tokens, so each one is asked for on its own (conversations.info), and the
Slack app's Dock badge (DMs and mentions, read locally) decides when:
  badge gone       everything counts as read; no API calls
  badge unchanged  nothing new; no API calls
  badge down       re-check the DMs showing as unread
  badge up         also sweep the rest, most recently active first, up to
                   BUDGET calls a run, until the badge is accounted for
Without a badge to go by (Slack not running, or slack-badge: off) it sweeps
the least recently checked, BUDGET a run. Results are cached in
~/.cache/quickshell-glance-slack.json; the DM list is re-read every LIST_TTL
seconds, and only on runs that call the API.

    slack-unreads.py           the unread conversations
    slack-unreads.py --check   test the token and list its scopes
"""

import concurrent.futures as cf
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

HOME = os.path.expanduser("~")
CONF = os.path.join(HOME, ".config/widgets/glance.conf")
CACHE = os.path.join(HOME, ".cache/quickshell-glance-slack.json")

BUDGET = 40         # conversations.info calls per run
CHECK_TTL = 90      # seconds before a conversation is checked again
LIST_TTL = 15 * 60  # seconds before the conversation list is re-read
USER_TTL = 24 * 3600
THREADS = 6

NEEDED = ["im:read", "mpim:read", "users:read"]
HISTORY = ["im:history", "mpim:history"]


class RateLimited(Exception):
    def __init__(self, retry):
        super().__init__("rate limited")
        self.retry = retry


class ApiError(Exception):
    pass


def conf():
    out = {"slack-keychain": "slack-glance", "slack-max": "6", "slack-ignore": "",
           "slack-badge": "on"}
    try:
        with open(CONF) as f:
            for line in f:
                line = line.split("#", 1)[0].strip()
                if ":" in line:
                    k, v = line.split(":", 1)
                    out[k.strip()] = v.strip().strip("\"'")
    except FileNotFoundError:
        pass
    return out


def token(service):
    r = subprocess.run(["/usr/bin/security", "find-generic-password", "-s", service, "-w"],
                       capture_output=True, text=True)
    t = r.stdout.strip()
    return t if r.returncode == 0 and t else None


def dock_badge():
    """The Slack app's Dock badge as a number (0 for none, or a bare dot for
    unread channels), or None if Slack isn't running."""
    r = subprocess.run(["/usr/bin/lsappinfo", "info", "-only", "StatusLabel", "Slack"],
                       capture_output=True, text=True)
    if r.returncode != 0 or "ASN:" not in r.stdout:
        return None
    m = re.search(r'"label"="([^"]*)"', r.stdout)
    return int(m.group(1)) if m and m.group(1).isdigit() else 0


# A bot token (xoxb-) sees only the bot's own conversations, not your unreads.
BOT_TOKEN = "bot token (xoxb-): needs the User OAuth Token (xoxp-)"


def api(tok, method, headers=False, **params):
    url = "https://slack.com/api/" + method + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + tok})
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            data = json.load(r)
            hdrs = dict(r.headers)
    except urllib.error.HTTPError as e:
        if e.code == 429:
            raise RateLimited(int(e.headers.get("Retry-After", "30")))
        raise ApiError("http %d" % e.code)
    except urllib.error.URLError as e:
        raise ApiError("offline (%s)" % e.reason)
    if not data.get("ok"):
        if data.get("error") == "ratelimited":
            raise RateLimited(30)
        raise ApiError(data.get("error", "unknown error"))
    return (data, hdrs) if headers else data


def load_cache():
    try:
        with open(CACHE) as f:
            return json.load(f)
    except (FileNotFoundError, ValueError):
        return {}


def save_cache(cache):
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(cache, f)
    os.replace(tmp, CACHE)


def list_conversations(tok):
    convs, cursor = {}, ""
    while True:
        params = {"types": "mpim,im",
                  "exclude_archived": "true", "limit": 200}
        if cursor:
            params["cursor"] = cursor
        data = api(tok, "users.conversations", **params)
        for c in data.get("channels", []):
            if c.get("is_user_deleted"):
                continue
            kind = "im" if c.get("is_im") else "group"
            convs[c["id"]] = {"kind": kind, "name": c.get("name") or "", "user": c.get("user") or ""}
        cursor = data.get("response_metadata", {}).get("next_cursor", "")
        if not cursor:
            return convs


# Messages Slack's own unread count leaves out.
QUIET = {"channel_join", "channel_leave", "huddle_thread", "bot_add", "bot_remove"}


def unread_count(tok, cid, me):
    """(unread, latest): messages since your read marker (last_read), not
    counting your own or the QUIET kinds, and when the newest one was sent.
    A closed DM, or one never opened (marker 0), counts as none."""
    ch = api(tok, "conversations.info", channel=cid).get("channel", {})
    try:
        latest = float((ch.get("latest") or {}).get("ts") or ch.get("last_read") or 0)
    except ValueError:
        latest = 0
    # A closed DM keeps its old count but isn't shown; a new message reopens it.
    if ch.get("is_open") is False:
        return 0, latest
    if "unread_count_display" in ch:
        return ch["unread_count_display"], latest
    try:
        last = float(ch.get("last_read") or 0)
    except ValueError:
        last = 0
    if last <= 0:
        return 0, latest
    hist = api(tok, "conversations.history", channel=cid, oldest=ch["last_read"], limit=100)
    return sum(1 for m in hist.get("messages", [])
               if m.get("subtype") not in QUIET and not m.get("hidden") and m.get("user") != me), latest


def user_name(tok, uid):
    u = api(tok, "users.info", user=uid).get("user", {})
    p = u.get("profile", {})
    return p.get("display_name") or p.get("real_name") or u.get("name") or uid


def check():
    c = conf()
    tok = token(c["slack-keychain"])
    if not tok:
        print("No token in the Keychain under %r. Run: slack-token.sh set" % c["slack-keychain"])
        return 1
    if tok.startswith("xoxb-"):
        print("This is a %s. Store that with: slack-token.sh set" % BOT_TOKEN)
        return 1
    try:
        data, hdrs = api(tok, "auth.test", headers=True)
    except (ApiError, RateLimited) as e:
        print("The token did not work: %s" % e)
        return 1
    scopes = {s.strip() for s in (hdrs.get("X-OAuth-Scopes") or hdrs.get("x-oauth-scopes") or "").split(",") if s.strip()}
    print("ok: %s, as %s" % (data.get("team"), data.get("user")))
    print("scopes: %s" % (", ".join(sorted(scopes)) or "(not reported)"))
    missing = [s for s in NEEDED if s not in scopes]
    if scopes and missing:
        print("missing (needed): %s" % ", ".join(missing))
    hist = [s for s in HISTORY if s not in scopes]
    if scopes and hist:
        print("missing (needed only if conversations.info gives no unread counts): %s" % ", ".join(hist))
    return 0


def main():
    c = conf()
    tok = token(c["slack-keychain"])
    if not tok:
        print(json.dumps({"ok": False, "noToken": True, "error": "no token: run slack-token.sh set"}))
        return
    if tok.startswith("xoxb-"):
        print(json.dumps({"ok": False, "error": BOT_TOKEN}))
        return
    now = time.time()
    cache = load_cache()
    convs = {cid: v for cid, v in cache.get("convs", {}).items() if v["kind"] in ("im", "group")}
    users = cache.get("users", {})
    error = ""

    use_badge = c["slack-badge"].lower() not in ("off", "no", "false")
    badge = dock_badge() if use_badge else None
    prev = cache.get("badge")
    # DMs still to check since the badge last went up; "all" until listed.
    pending = cache.get("pending", [])
    if badge is not None and (prev is None or badge > prev):
        pending = "all"
    elif badge is None:
        pending = []
    unread_now = [cid for cid, v in convs.items() if v.get("count")]
    if badge == 0:
        # Nothing on the badge: whatever was unread has been read.
        for v in convs.values():
            v["count"] = 0
        pending, calls = [], False
    elif badge is not None:
        calls = bool(pending) or badge != prev or not convs
    else:
        calls = True

    if not calls:
        pass
    elif now < cache.get("retryAt", 0):
        error = "rate limited"
    else:
        def run(due):
            nonlocal error
            with cf.ThreadPoolExecutor(THREADS) as pool:
                futures = {pool.submit(unread_count, tok, cid, cache["me"]): cid for cid in due}
                for f in cf.as_completed(futures):
                    cid = futures[f]
                    try:
                        convs[cid]["count"], convs[cid]["latest"] = f.result()
                        convs[cid]["checked"] = now
                    except RateLimited as e:
                        cache["retryAt"] = now + e.retry
                        error = "rate limited"
                    except ApiError as e:
                        if str(e) in ("channel_not_found", "not_in_channel", "invalid_ts_oldest"):
                            convs[cid]["count"], convs[cid]["checked"] = 0, now
                        else:
                            error = str(e)
            return [cid for cid in due if convs[cid].get("checked") == now]

        try:
            if now - cache.get("listedAt", 0) > LIST_TTL or not convs:
                fresh = list_conversations(tok)
                for cid, v in fresh.items():
                    old = convs.get(cid, {})
                    for k in ("checked", "count", "latest"):
                        v[k] = old.get(k, 0)
                convs = fresh
                cache["listedAt"] = now

            if not cache.get("me"):
                cache["me"] = api(tok, "auth.test").get("user_id", "")
            first = {"im": 0, "group": 1}
            # Whatever shows as unread is re-checked first, so reading it
            # clears it. If that accounts for the badge, nothing else is.
            run(unread_now)
            if badge is None:
                rest = sorted((cid for cid, v in convs.items()
                               if not v.get("count") and now - v.get("checked", 0) > CHECK_TTL),
                              key=lambda cid: (convs[cid].get("checked", 0), first[convs[cid]["kind"]]))
            else:
                if pending == "all":
                    pending = list(convs)
                pending = [cid for cid in pending if cid in convs and convs[cid].get("checked") != now]
                if sum(v.get("count", 0) for v in convs.values()) >= badge:
                    pending = []
                # The most recently active first: that is where a new message usually is.
                rest = sorted(pending, key=lambda cid: (-convs[cid].get("latest", 0), first[convs[cid]["kind"]]))
            if not error:
                done = set(run(rest[:max(0, BUDGET - len(unread_now))]))
                if badge is not None:
                    pending = [cid for cid in pending if cid not in done]
                    if sum(v.get("count", 0) for v in convs.values()) >= badge:
                        pending = []

            for v in convs.values():
                uid = v.get("user")
                if v["kind"] == "im" and v.get("count") and uid and \
                        now - users.get(uid, {}).get("at", 0) > USER_TTL:
                    users[uid] = {"name": user_name(tok, uid), "at": now}
        except RateLimited as e:
            cache["retryAt"] = now + e.retry
            error = "rate limited"
        except ApiError as e:
            error = str(e)

    cache["convs"], cache["users"] = convs, users
    # A badge change only counts as seen once its checks went through.
    cache["badge"] = prev if error and calls else badge
    cache["pending"] = pending
    save_cache(cache)

    if error and error != "rate limited" and not any(v.get("checked") for v in convs.values()):
        print(json.dumps({"ok": False, "error": error}))
        return

    ignore = {s.strip().lstrip("#").lower() for s in c["slack-ignore"].split(",") if s.strip()}
    order = {"im": 0, "group": 1, "private": 2, "channel": 2}
    unread = []
    for v in convs.values():
        if not v.get("count"):
            continue
        name = users.get(v.get("user"), {}).get("name", "") if v["kind"] == "im" else v["name"]
        if v["kind"] == "group":
            name = name.replace("mpdm-", "").rsplit("-", 1)[0].replace("--", ", ")
        if not name or name.lower() in ignore:
            continue
        unread.append({"name": name, "kind": v["kind"], "count": v["count"]})
    unread.sort(key=lambda u: (order[u["kind"]], -u["count"], u["name"]))
    try:
        limit = max(0, int(c["slack-max"]))
    except ValueError:
        limit = 6
    if badge is None:
        checked = sum(1 for v in convs.values() if v.get("checked"))
    else:
        checked = len(convs) - (len(convs) if pending == "all" else len(pending))
    print(json.dumps({
        "ok": True,
        "channels": unread[:limit],
        "more": max(0, len(unread) - limit),
        "checked": checked,
        "total": len(convs),
        "stale": bool(error),
        "error": error,
    }))


if __name__ == "__main__":
    sys.exit(check() if "--check" in sys.argv[1:] else main())
