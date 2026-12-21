#!/usr/bin/env python3
"""Writes the access rules and networks of a NetBird account to dokumentation.md.

Only reads, only the paths in main(). Needs Python 3.9 or newer and nothing else.
"""
import argparse
import json
import string
import urllib.request

TEXTS = {
    "de": {
        "rules": "Eingeschaltete Regeln", "off": "Ausgeschaltete Regeln",
        "networks": "Netze und Ressourcen", "routers": "Routing-Peers",
        "routes": "Network Routes", "checks": "Posture-Checks",
        "rule": "Regel", "from": "Von", "to": "Nach", "ports": "Protokoll und Ports",
        "direction": "Richtung", "action": "Wirkung", "network": "Netz",
        "resource": "Ressource", "type": "Typ", "address": "Adresse", "groups": "Gruppen",
        "state": "Status", "peer": "Routing-Peer", "metric": "Metrik",
        "masquerade": "Masquerading", "route": "Route", "access": "Zugriff nur",
        "check": "Posture-Check", "condition": "Bedingung",
        "both": "beide", "one": "eine", "accept": "erlaubt", "drop": "gesperrt",
        "on": "ein", "disabled": "aus", "yes": "ja", "no": "nein", "none": "keine",
        "all": "alle", "as": "als", "min": "mindestens", "allow": "erlaubt", "deny": "gesperrt",
        "place": "Ort", "ranges": "Adressen", "process": "Prozess", "ca": "Zertifikat einer CA",
    },
    "en": {
        "rules": "Enabled rules", "off": "Disabled rules",
        "networks": "Networks and resources", "routers": "Routing peers",
        "routes": "Network routes", "checks": "Posture checks",
        "rule": "Rule", "from": "From", "to": "To", "ports": "Protocol and ports",
        "direction": "Direction", "action": "Effect", "network": "Network",
        "resource": "Resource", "type": "Type", "address": "Address", "groups": "Groups",
        "state": "State", "peer": "Routing peer", "metric": "Metric",
        "masquerade": "Masquerading", "route": "Route", "access": "Access only",
        "check": "Posture check", "condition": "Condition",
        "both": "both", "one": "one", "accept": "allowed", "drop": "blocked",
        "on": "on", "disabled": "off", "yes": "yes", "no": "no", "none": "none",
        "all": "all", "as": "as", "min": "at least", "allow": "allowed", "deny": "blocked",
        "place": "place", "ranges": "addresses", "process": "process", "ca": "certificate of a CA",
    },
}
# Names are plain text in the documentation, never Markdown: every punctuation mark
# gets a backslash, "&" and "<" become entities.
ESCAPES = {ord(mark): "\\" + mark for mark in string.punctuation if mark not in "&;<"}
ESCAPES.update({ord("&"): "&amp;", ord("<"): "&lt;"})


class NoRedirect(urllib.request.HTTPRedirectHandler):
    """The token goes to the given address only, never to where that one points."""

    def redirect_request(self, *args):
        return None


def plain(value):
    return " ".join(str(value).split())[:300].translate(ESCAPES)


def listed(values, none):
    return ", ".join(sorted(plain(value) for value in values)) or none


def table(title, columns, rows, none):
    # Sorted, so that the same state gives the same text and no new version.
    head = ["| " + " | ".join(columns) + " |", "|" + " --- |" * len(columns)]
    lines = sorted("| " + " | ".join(row) + " |" for row in rows)
    return "\n".join(["### " + title, "", *(head + lines if lines else [none])])


def ports_of(rule, groups, t):
    ports = [str(port) for port in rule.get("ports") or []]
    for span in rule.get("port_ranges") or []:
        same = span["start"] == span["end"]
        ports.append(str(span["start"]) if same else f"{span['start']}-{span['end']}")
    text = t["all"] if rule["protocol"] == "all" else plain(rule["protocol"].upper())
    if ports:
        text += " " + ", ".join(plain(port) for port in ports)
    logins = []
    for group, users in (rule.get("authorized_groups") or {}).items():
        name = plain(groups.get(group, group))
        logins.append(f"{name} {t['as']} {listed(users, t['all'])}" if users else name)
    return text + (" (" + "; ".join(sorted(logins)) + ")" if logins else "")


def conditions(checks, t):
    found = []
    for kind, check in checks.items():
        if not check:
            continue
        if kind == "nb_version_check":
            found.append(f"NetBird {t['min']} {plain(check['min_version'])}")
        elif kind == "os_version_check":
            for system, least in check.items():
                if least:
                    version = least.get("min_version") or least.get("min_kernel_version")
                    found.append(f"{plain(system)} {t['min']} {plain(version)}")
        elif kind == "geo_location_check":
            places = [f"{p['country_code']} {p.get('city_name') or ''}" for p in check["locations"]]
            found.append(f"{t['place']} {t[check['action']]}: {listed(places, t['none'])}")
        elif kind == "peer_network_range_check":
            ranges = listed(check["ranges"], t["none"])
            found.append(f"{t['ranges']} {t[check['action']]}: {ranges}")
        elif kind == "process_check":
            for process in check["processes"]:
                paths = [path for path in process.values() if path]
                found.append(f"{t['process']}: {listed(paths, t['none'])}")
        elif kind == "certificate_check":
            found.append(f"{t['ca']} ({len(check['ca_certificates'])})")
        else:
            # Newer than this script: named, so that nothing is left out in silence.
            found.append(plain(kind))
    return "; ".join(sorted(found)) or t["none"]


def document(policies, networks, groups, checks, routes, t):
    group_names = {group["id"]: group["name"] for group in groups}
    check_names = {check["id"]: check["name"] for check in checks}
    # Names of single devices appear only where a rule or a router names that device.
    names = {peer["id"]: peer["name"] for group in groups for peer in group["peers"] or []}
    for network in networks:
        names.update((entry["id"], entry["name"]) for entry in network["resources"])

    def ends(rule, many, single):
        found = [group["name"] for group in rule.get(many) or []]
        if rule.get(single):
            found.append(names.get(rule[single]["id"], rule[single]["id"]))
        return listed(found, t["none"])

    def gateway(entry):
        found = [group_names.get(group, group) for group in entry.get("peer_groups") or []]
        if entry.get("peer"):
            found.append(names.get(entry["peer"], entry["peer"]))
        return listed(found, t["none"])

    def switch(entry):
        return t["on"] if entry["enabled"] else t["disabled"]

    enabled, disabled = [], []
    for policy in policies:
        for rule in policy["rules"]:
            name = plain(policy["name"])
            if len(policy["rules"]) > 1:
                name += ": " + plain(rule["name"])
            required = [check_names.get(c, c) for c in policy["source_posture_checks"] or []]
            on = policy["enabled"] and rule["enabled"]
            (enabled if on else disabled).append([
                name,
                ends(rule, "sources", "sourceResource"),
                ends(rule, "destinations", "destinationResource"),
                ports_of(rule, group_names, t),
                t["both"] if rule["bidirectional"] else t["one"],
                t[rule["action"]],
                listed(required, t["none"]),
            ])

    resources, routers = [], []
    for network in networks:
        name = plain(network["name"])
        for entry in network["resources"]:
            members = [group["name"] for group in entry["groups"] or []]
            resources.append([name, plain(entry["name"]), plain(entry["type"]),
                              plain(entry["address"]), listed(members, t["none"]), switch(entry)])
        if not network["resources"]:
            resources.append([name, t["none"], "", "", "", ""])
        for entry in network["routers"]:
            routers.append([name, gateway(entry), plain(entry["metric"]),
                            t["yes"] if entry["masquerade"] else t["no"], switch(entry)])

    def section(title, keys, rows):
        return table(t[title], [t[key] for key in keys], rows, t["none"])

    columns = ("rule", "from", "to", "ports", "direction", "action", "check")
    parts = [
        section("rules", columns, enabled),
        section("off", columns, disabled),
        section("networks", ("network", "resource", "type", "address", "groups", "state"),
                resources),
        section("routers", ("network", "peer", "metric", "masquerade", "state"), routers),
        section("checks", ("check", "condition"),
                [[plain(check["name"]), conditions(check["checks"], t)] for check in checks]),
    ]
    if routes:
        rows = []
        for route in routes:
            target = route.get("domains") or [route.get("network") or ""]
            members = [group_names.get(group, group) for group in route["groups"] or []]
            only = [group_names.get(g, g) for g in route.get("access_control_groups") or []]
            rows.append([plain(route["network_id"]), listed(target, t["none"]), gateway(route),
                         listed(members, t["none"]), listed(only, t["none"]),
                         plain(route["metric"]), t["yes"] if route["masquerade"] else t["no"],
                         switch(route)])
        parts.append(section("routes", ("route", "address", "peer", "groups", "access",
                                        "metric", "masquerade", "state"), rows))
    return "\n\n".join(parts) + "\n"


def main():
    options = argparse.ArgumentParser(description=__doc__)
    options.add_argument("--url", default="https://api.netbird.io")
    options.add_argument("--token-file", default="netbird-token.txt")
    options.add_argument("--output", default="dokumentation.md")
    options.add_argument("--language", choices=sorted(TEXTS), default="de")
    given = options.parse_args()
    if not given.url.startswith("https://"):
        options.error("--url must start with https://")
    with open(given.token_file, encoding="utf-8-sig") as file:
        token = file.read().strip()
    opener = urllib.request.build_opener(NoRedirect)

    def get(path):
        request = urllib.request.Request(given.url.rstrip("/") + "/api/" + path, headers={
            "Authorization": "Token " + token, "Accept": "application/json"})
        with opener.open(request, timeout=60) as answer:
            return json.load(answer) or []

    # Any failure ends the script before the file is written: half an answer would read
    # as if rules had been removed.
    networks = get("networks")
    for network in networks:
        network["resources"] = get(f"networks/{network['id']}/resources")
        network["routers"] = get(f"networks/{network['id']}/routers")
    text = document(get("policies"), networks, get("groups"), get("posture-checks"),
                    get("routes"), TEXTS[given.language])
    with open(given.output, "w", encoding="utf-8", newline="\n") as file:
        file.write(text)


if __name__ == "__main__":
    main()
