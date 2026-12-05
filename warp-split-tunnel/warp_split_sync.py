#!/usr/bin/env python3
"""Sync excluded domains and static CIDRs into Cloudflare WARP IP split tunnels."""

from __future__ import annotations

import argparse
import ipaddress
import json
import re
import socket
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

IPNetwork = ipaddress.IPv4Network | ipaddress.IPv6Network

DEFAULT_DOMAINS_FILE = Path.home() / ".config/warp-split-tunnel/domains.conf"
DEFAULT_CIDRS_FILE = Path.home() / ".config/warp-split-tunnel/cidrs.conf"
DEFAULT_CACHE_FILE = Path.home() / ".local/state/warp-split-tunnel/cache.json"
DEFAULT_TTL_HOURS = 24

_HOSTNAME_RE = re.compile(
    r"^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$"
)


def _strip_comment(line: str) -> str:
    return line.split("#", 1)[0].strip()


def parse_domains_file(path: Path) -> list[str]:
    """Parse domain entries from config file, ignoring blanks/comments."""
    if not path.exists():
        return []
    seen: set[str] = set()
    domains: list[str] = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        entry = _strip_comment(raw).rstrip(".").lower()
        if not entry:
            continue
        if not _HOSTNAME_RE.match(entry):
            print(f"[warn] Ignoring invalid domain entry: {entry!r}", file=sys.stderr)
            continue
        if entry not in seen:
            seen.add(entry)
            domains.append(entry)
    return domains


def parse_cidrs_file(path: Path) -> list[IPNetwork]:
    """Parse static IP/CIDR entries from config file."""
    if not path.exists():
        return []
    seen: set[str] = set()
    cidrs: list[IPNetwork] = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        entry = _strip_comment(raw)
        if not entry:
            continue
        try:
            net = ipaddress.ip_network(entry, strict=False)
        except ValueError:
            print(f"[warn] Ignoring invalid CIDR entry: {entry!r}", file=sys.stderr)
            continue
        if net.is_unspecified or net.is_loopback or net.is_multicast:
            print(f"[warn] Ignoring non-routable CIDR entry: {net}", file=sys.stderr)
            continue
        key = str(net)
        if key not in seen:
            seen.add(key)
            cidrs.append(net)
    return cidrs


def _is_routable_public_ip(ip: ipaddress.IPv4Address | ipaddress.IPv6Address) -> bool:
    return not (
        ip.is_unspecified
        or ip.is_loopback
        or ip.is_multicast
        or ip.is_link_local
        or ip.is_private
        or ip.is_reserved
    )


def resolve_domains(domains: list[str]) -> tuple[dict[IPNetwork, list[str]], list[str]]:
    """Resolve domains via system DNS (e.g. NextDNS) and filter non-public IPs."""
    resolved: dict[IPNetwork, list[str]] = {}
    failed: list[str] = []
    for domain in domains:
        try:
            infos = socket.getaddrinfo(domain, None, type=socket.SOCK_STREAM)
        except OSError as exc:
            print(f"[warn] DNS lookup failed for {domain}: {exc}", file=sys.stderr)
            failed.append(domain)
            continue
        for info in infos:
            raw_ip = info[4][0].split("%", 1)[0]
            try:
                ip = ipaddress.ip_address(raw_ip)
            except ValueError:
                continue
            if not _is_routable_public_ip(ip):
                continue
            net = ipaddress.ip_network(ip)
            sources = resolved.setdefault(net, [])
            if domain not in sources:
                sources.append(domain)
    return resolved, failed


def reconcile_cache(
    cache: dict[str, dict[str, Any]],
    fresh_resolved: dict[IPNetwork, list[str]],
    static_cidrs: list[IPNetwork],
    now: int,
    ttl_seconds: int,
    allow_prune: bool,
) -> tuple[list[IPNetwork], dict[str, dict[str, Any]], list[str]]:
    """Merge fresh IPs, static CIDRs, and TTL-retained cached IPs."""
    fresh_by_key: dict[str, list[str]] = {
        str(net): sorted(sources) for net, sources in fresh_resolved.items()
    }
    for net in static_cidrs:
        key = str(net)
        sources = fresh_by_key.setdefault(key, [])
        if "static" not in sources:
            sources.append("static")

    new_cache: dict[str, dict[str, Any]] = {}
    expired: list[str] = []

    for key, meta in cache.items():
        if key in fresh_by_key:
            continue
        last_seen = int(meta.get("last_seen", 0))
        if allow_prune and (now - last_seen > ttl_seconds):
            expired.append(key)
        else:
            new_cache[key] = {
                "last_seen": last_seen,
                "sources": list(meta.get("sources", [])),
            }

    for key, sources in fresh_by_key.items():
        new_cache[key] = {"last_seen": now, "sources": sources}

    desired = _sort_networks([ipaddress.ip_network(k) for k in new_cache])
    return desired, new_cache, sorted(expired)


def _sort_networks(nets: list[IPNetwork]) -> list[IPNetwork]:
    return sorted(nets, key=lambda n: (n.version, int(n.network_address), n.prefixlen))


def _is_covered_by(candidate: IPNetwork, existing: list[IPNetwork]) -> bool:
    return any(
        candidate.version == other.version and candidate.subnet_of(other)
        for other in existing
    )


def compute_diff(
    desired: list[IPNetwork],
    warp_entries: list[dict[str, Any]],
    expired_managed: list[str],
) -> tuple[list[IPNetwork], list[IPNetwork]]:
    """Compute additions and safe removals without touching default/manual entries."""
    active_nets: list[IPNetwork] = []
    cli_exclude_nets: dict[str, IPNetwork] = {}

    for entry in warp_entries:
        raw_val = entry.get("value", "")
        try:
            net = ipaddress.ip_network(raw_val, strict=False)
        except ValueError:
            continue
        active_nets.append(net)
        if entry.get("description") == "CLI exclude":
            cli_exclude_nets[str(net)] = net

    # Prefer broader networks first so redundant /32 entries covered by a desired CIDR are skipped.
    desired_broad_first = sorted(desired, key=lambda n: (n.version, n.prefixlen, int(n.network_address)))
    covered_pool = list(active_nets)
    to_add: list[IPNetwork] = []
    for net in desired_broad_first:
        if not _is_covered_by(net, covered_pool):
            to_add.append(net)
            covered_pool.append(net)

    to_remove: list[IPNetwork] = []
    for key in expired_managed:
        net = cli_exclude_nets.get(key)
        if net is not None and not _is_covered_by(net, desired):
            to_remove.append(net)

    return _sort_networks(to_add), _sort_networks(to_remove)


def build_warp_ip_cmd(action: str, net: IPNetwork) -> list[str]:
    """Build warp-cli tunnel ip command for single host or CIDR range."""
    if action not in {"add", "remove"}:
        raise ValueError(f"Unsupported action: {action}")
    is_host = net.prefixlen == net.max_prefixlen
    subcmd = action if is_host else f"{action}-range"
    target = str(net.network_address) if is_host else str(net)
    return ["warp-cli", "--accept-tos", "tunnel", "ip", subcmd, target]


def extract_warp_exclude_routes(payload: Any) -> list[dict[str, Any]]:
    """Extract routes from `warp-cli -j tunnel ip list` and ensure Exclude mode."""
    if not isinstance(payload, dict):
        raise RuntimeError(f"Unexpected warp-cli tunnel ip list payload type: {type(payload).__name__}")
    mode = str(payload.get("mode", "")).lower()
    if mode != "exclude":
        raise RuntimeError(f"Split tunnel mode is {mode!r}, expected 'exclude'. Refusing to modify.")
    routes = payload.get("routes", [])
    if not isinstance(routes, list):
        raise RuntimeError("Unexpected 'routes' field in warp-cli tunnel ip list output.")
    return [r for r in routes if isinstance(r, dict)]


def _run_warp_json(args: list[str]) -> Any:
    proc = subprocess.run(
        ["warp-cli", "--accept-tos", "-j", *args],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"warp-cli {' '.join(args)} failed: {proc.stderr.strip() or proc.stdout.strip()}")
    return json.loads(proc.stdout)


def _load_cache(path: Path) -> dict[str, dict[str, Any]]:
    if not path.exists():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def _save_cache(path: Path, cache: dict[str, dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(cache, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    tmp.replace(path)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Sync domain/CIDR exclusions into Cloudflare WARP.")
    parser.add_argument("--domains-file", type=Path, default=DEFAULT_DOMAINS_FILE)
    parser.add_argument("--cidrs-file", type=Path, default=DEFAULT_CIDRS_FILE)
    parser.add_argument("--cache-file", type=Path, default=DEFAULT_CACHE_FILE)
    parser.add_argument("--ttl-hours", type=int, default=DEFAULT_TTL_HOURS)
    parser.add_argument("--dry-run", action="store_true", help="Compute diff without modifying WARP or cache.")
    parser.add_argument("--status", action="store_true", help="Show current config, cache, and WARP status.")
    args = parser.parse_args(argv)

    try:
        status_info = _run_warp_json(["status"])
    except (RuntimeError, json.JSONDecodeError) as exc:
        print(f"[error] Cannot query warp-cli status: {exc}", file=sys.stderr)
        return 1

    warp_status = status_info.get("status", "Unknown")
    if args.status:
        warp_entries = extract_warp_exclude_routes(_run_warp_json(["tunnel", "ip", "list"]))
        domains = parse_domains_file(args.domains_file)
        cidrs = parse_cidrs_file(args.cidrs_file)
        cache = _load_cache(args.cache_file)
        cli_count = sum(1 for e in warp_entries if e.get("description") == "CLI exclude")
        print(f"WARP status: {warp_status}")
        print(f"Configured domains: {len(domains)} ({args.domains_file})")
        print(f"Configured static CIDRs: {len(cidrs)} ({args.cidrs_file})")
        print(f"Cached entries: {len(cache)} ({args.cache_file})")
        print(f"WARP total excluded routes: {len(warp_entries)} (CLI managed: {cli_count})")
        return 0

    if warp_status != "Connected" and not args.dry_run:
        print(f"[info] WARP status is {warp_status!r} (not Connected); skipping sync.")
        return 0

    domains = parse_domains_file(args.domains_file)
    static_cidrs = parse_cidrs_file(args.cidrs_file)
    cache = _load_cache(args.cache_file)

    fresh_resolved, failed_domains = resolve_domains(domains)
    allow_prune = (not domains) or (len(failed_domains) < len(domains))

    desired, new_cache, expired = reconcile_cache(
        cache=cache,
        fresh_resolved=fresh_resolved,
        static_cidrs=static_cidrs,
        now=int(time.time()),
        ttl_seconds=max(0, args.ttl_hours * 3600),
        allow_prune=allow_prune,
    )

    warp_entries = extract_warp_exclude_routes(_run_warp_json(["tunnel", "ip", "list"]))
    to_add, to_remove = compute_diff(desired, warp_entries, expired)

    print(
        f"Resolved {len(fresh_resolved)} IPs from {len(domains) - len(failed_domains)}/{len(domains)} domains; "
        f"add={len(to_add)}, remove={len(to_remove)}, total_desired={len(desired)}"
    )

    if args.dry_run:
        for net in to_add:
            print(f"  [dry-run] + {' '.join(build_warp_ip_cmd('add', net))}")
        for net in to_remove:
            print(f"  [dry-run] - {' '.join(build_warp_ip_cmd('remove', net))}")
        return 0

    failed_ops = 0
    for net in to_add:
        cmd = build_warp_ip_cmd("add", net)
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            failed_ops += 1
            print(f"[warn] Failed to add {net}: {proc.stderr.strip() or proc.stdout.strip()}", file=sys.stderr)
        else:
            print(f"[sync] + {net}")

    for net in to_remove:
        cmd = build_warp_ip_cmd("remove", net)
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            failed_ops += 1
            print(f"[warn] Failed to remove {net}: {proc.stderr.strip() or proc.stdout.strip()}", file=sys.stderr)
        else:
            print(f"[sync] - {net}")

    _save_cache(args.cache_file, new_cache)
    return 1 if failed_ops else 0


if __name__ == "__main__":
    sys.exit(main())
