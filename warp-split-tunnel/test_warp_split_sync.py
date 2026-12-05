import ipaddress
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import warp_split_sync  # noqa: E402


class TestConfigParsing(unittest.TestCase):
    def test_parse_domains_ignores_comments_whitespace_and_normalizes(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "domains.conf"
            p.write_text(
                "# Header comment\n"
                "\n"
                "  Shopee.VN.  \n"
                "www.shopee.vn  # inline comment\n"
                "bad domain with spaces\n"
                "api.shopee.vn\n",
                encoding="utf-8",
            )
            domains = warp_split_sync.parse_domains_file(p)
            self.assertEqual(domains, ["shopee.vn", "www.shopee.vn", "api.shopee.vn"])

    def test_parse_cidrs_valid_and_invalid(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "cidrs.conf"
            p.write_text(
                "# Static ranges\n"
                "147.136.175.193/32 # single ip\n"
                "45.119.218.189/24\n"  # strict=False normalizes host bits -> 45.119.218.0/24
                "not-a-cidr\n"
                "2404:2280:2c6:0:3::a/128\n",
                encoding="utf-8",
            )
            cidrs = warp_split_sync.parse_cidrs_file(p)
            self.assertEqual(
                [str(c) for c in cidrs],
                ["147.136.175.193/32", "45.119.218.0/24", "2404:2280:2c6:0:3::a/128"],
            )


class TestDnsFiltering(unittest.TestCase):
    def test_resolve_domains_filters_unspecified_loopback_private_and_survives_errors(self):
        def fake_getaddrinfo(host, port, proto=0, type=0):
            if host == "shopee.vn":
                return [
                    (2, 1, 6, "", ("147.136.175.193", 0)),
                    (2, 1, 6, "", ("0.0.0.0", 0)),       # NextDNS blocked
                    (2, 1, 6, "", ("127.0.0.1", 0)),     # loopback
                    (2, 1, 6, "", ("192.168.1.5", 0)),   # private
                    (10, 1, 6, "", ("::", 0, 0, 0)),     # IPv6 unspecified
                ]
            if host == "lazada.vn":
                return [
                    (10, 1, 6, "", ("2404:2280:2c6:0:3::a", 0, 0, 0)),
                ]
            raise OSError("Temporary failure in name resolution")

        with mock.patch("socket.getaddrinfo", side_effect=fake_getaddrinfo):
            resolved, failed = warp_split_sync.resolve_domains(
                ["shopee.vn", "lazada.vn", "broken.invalid"]
            )

        self.assertEqual(
            {str(k): v for k, v in resolved.items()},
            {
                "147.136.175.193/32": ["shopee.vn"],
                "2404:2280:2c6:0:3::a/128": ["lazada.vn"],
            },
        )
        self.assertEqual(failed, ["broken.invalid"])


class TestCacheAndDiff(unittest.TestCase):
    def test_ttl_keeps_recent_cdn_ips_and_expires_old_ones_only_when_dns_healthy(self):
        now = 1_000_000
        ttl = 86400
        old_cache = {
            "1.1.1.1/32": {"last_seen": now - 1000, "sources": ["shopee.vn"]},
            "2.2.2.2/32": {"last_seen": now - 90000, "sources": ["shopee.vn"]},  # expired
        }
        fresh_resolved = {
            ipaddress.ip_network("3.3.3.3/32"): ["shopee.vn"],
        }
        static_cidrs = [ipaddress.ip_network("45.119.218.0/24")]

        desired, new_cache, expired = warp_split_sync.reconcile_cache(
            cache=old_cache,
            fresh_resolved=fresh_resolved,
            static_cidrs=static_cidrs,
            now=now,
            ttl_seconds=ttl,
            allow_prune=True,
        )

        desired_strs = sorted(str(x) for x in desired)
        self.assertEqual(
            desired_strs,
            ["1.1.1.1/32", "3.3.3.3/32", "45.119.218.0/24"],
        )
        self.assertEqual(expired, ["2.2.2.2/32"])
        self.assertIn("3.3.3.3/32", new_cache)
        self.assertNotIn("2.2.2.2/32", new_cache)

    def test_no_prune_when_dns_down(self):
        now = 1_000_000
        old_cache = {
            "2.2.2.2/32": {"last_seen": now - 90000, "sources": ["shopee.vn"]},
        }
        desired, new_cache, expired = warp_split_sync.reconcile_cache(
            cache=old_cache,
            fresh_resolved={},
            static_cidrs=[],
            now=now,
            ttl_seconds=86400,
            allow_prune=False,
        )
        self.assertEqual([str(x) for x in desired], ["2.2.2.2/32"])
        self.assertEqual(expired, [])
        self.assertIn("2.2.2.2/32", new_cache)

    def test_compute_diff_protects_defaults_and_skips_covered_subnets(self):
        warp_entries = [
            {"value": "10.0.0.0/8", "description": ""},  # default
            {"value": "147.136.175.193/32", "description": "CLI exclude"},
            {"value": "45.119.218.0/24", "description": "CLI exclude"},
            {"value": "2.2.2.2/32", "description": "CLI exclude"},  # expired managed
            {"value": "9.9.9.9/32", "description": "CLI exclude"},  # manual user CLI entry
            {"value": "1.2.3.4/32", "description": ""},  # GUI / default entry
        ]
        desired = [
            ipaddress.ip_network("147.136.175.193/32"),  # already present
            ipaddress.ip_network("45.119.218.189/32"),   # covered by 45.119.218.0/24
            ipaddress.ip_network("3.3.3.3/32"),          # needs adding
            ipaddress.ip_network("10.1.2.3/32"),         # covered by 10.0.0.0/8
        ]
        expired_managed = ["2.2.2.2/32", "1.2.3.4/32"]  # 1.2.3.4 has description "", must NOT be removed

        to_add, to_remove = warp_split_sync.compute_diff(
            desired=desired,
            warp_entries=warp_entries,
            expired_managed=expired_managed,
        )

        self.assertEqual([str(x) for x in to_add], ["3.3.3.3/32"])
        self.assertEqual([str(x) for x in to_remove], ["2.2.2.2/32"])


class TestCliCommandsAndDryRun(unittest.TestCase):
    def test_cli_arg_builders_for_host_vs_range(self):
        self.assertEqual(
            warp_split_sync.build_warp_ip_cmd("add", ipaddress.ip_network("147.136.175.193/32")),
            ["warp-cli", "--accept-tos", "tunnel", "ip", "add", "147.136.175.193"],
        )
        self.assertEqual(
            warp_split_sync.build_warp_ip_cmd("add", ipaddress.ip_network("2404:2280:2c6:0:3::a/128")),
            ["warp-cli", "--accept-tos", "tunnel", "ip", "add", "2404:2280:2c6:0:3::a"],
        )
        self.assertEqual(
            warp_split_sync.build_warp_ip_cmd("add", ipaddress.ip_network("45.119.218.0/24")),
            ["warp-cli", "--accept-tos", "tunnel", "ip", "add-range", "45.119.218.0/24"],
        )
        self.assertEqual(
            warp_split_sync.build_warp_ip_cmd("remove", ipaddress.ip_network("2.2.2.2/32")),
            ["warp-cli", "--accept-tos", "tunnel", "ip", "remove", "2.2.2.2"],
        )
        self.assertEqual(
            warp_split_sync.build_warp_ip_cmd("remove", ipaddress.ip_network("45.119.218.0/24")),
            ["warp-cli", "--accept-tos", "tunnel", "ip", "remove-range", "45.119.218.0/24"],
        )

    def test_dry_run_does_not_write_cache_or_mutate_warp(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            domains_file = root / "domains.conf"
            cidrs_file = root / "cidrs.conf"
            cache_file = root / "cache.json"
            domains_file.write_text("shopee.vn\n", encoding="utf-8")
            cidrs_file.write_text("", encoding="utf-8")

            calls = []

            def fake_run(cmd, **kwargs):
                calls.append(cmd)
                if cmd[-1] == "status":
                    return mock.Mock(returncode=0, stdout='{"status": "Connected"}', stderr="")
                if cmd[-3:] == ["tunnel", "ip", "list"]:
                    return mock.Mock(
                        returncode=0,
                        stdout='{"mode": "exclude", "routes": []}',
                        stderr="",
                    )
                raise AssertionError(f"Unexpected mutating call: {cmd}")

            with (
                mock.patch("socket.getaddrinfo", return_value=[(2, 1, 6, "", ("147.136.175.193", 0))]),
                mock.patch("subprocess.run", side_effect=fake_run),
            ):
                rc = warp_split_sync.main(
                    [
                        "--domains-file", str(domains_file),
                        "--cidrs-file", str(cidrs_file),
                        "--cache-file", str(cache_file),
                        "--dry-run",
                    ]
                )

            self.assertEqual(rc, 0)
            self.assertFalse(cache_file.exists())
            self.assertEqual(len(calls), 2)  # status + list only

    def test_extract_warp_routes_parses_real_schema_and_rejects_include_mode(self):
        payload = {
            "mode": "exclude",
            "routes": [{"value": "10.0.0.0/8", "description": ""}],
        }
        self.assertEqual(
            warp_split_sync.extract_warp_exclude_routes(payload),
            [{"value": "10.0.0.0/8", "description": ""}],
        )
        with self.assertRaises(RuntimeError):
            warp_split_sync.extract_warp_exclude_routes({"mode": "include", "routes": []})


if __name__ == "__main__":
    unittest.main()
