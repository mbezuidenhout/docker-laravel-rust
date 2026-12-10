import unittest
from release_plan import make_plan, compatible_skeleton


def frameworks(*versions):
    return {v: {"rust_version": "1.99"} for v in versions}


def pairs(plan):
    return {(item["framework"], item["rust"]) for item in plan["matrix"]["include"]}


class ReleasePlanTests(unittest.TestCase):
    def test_initial_build_preserves_legacy(self):
        plan = make_plan(frameworks("0.1.6", "0.3.0"), {"1.99.0", "1.100.1"},
                         ["v0.1.2", "v0.3.0"], {"latest": {"digest": "old"}})
        self.assertEqual(pairs(plan), {("0.3.0", "1.100.1")})
        self.assertTrue(plan["preserve_legacy"])
        self.assertTrue(plan["promote"])

    def test_no_change(self):
        existing = {"laravel-0.3.0-rust-1.100.1": {"digest": "abc"},
                    "latest": {"digest": "abc"}}
        plan = make_plan(frameworks("0.3.0"), {"1.100.1"}, ["v0.3.0"], existing)
        self.assertFalse(plan["has_builds"])
        self.assertFalse(plan["promote"])

    def test_missed_releases_and_latest(self):
        existing = {"laravel-0.3.0-rust-1.100.1": {"digest": "abc"}}
        plan = make_plan(frameworks("0.3.0", "0.3.1", "0.3.2"),
                         {"1.100.1", "1.101.0", "1.101.1"}, ["v0.3.0"], existing)
        self.assertEqual(pairs(plan), {("0.3.1", "1.101.1"),
                                      ("0.3.2", "1.101.0"), ("0.3.2", "1.101.1")})
        self.assertEqual(plan["latest_tag"], "laravel-0.3.2-rust-1.101.1")

    def test_patch_reuses_skeleton(self):
        self.assertEqual(compatible_skeleton("0.3.2", ["v0.3.0", "v0.3.1", "v0.4.0"]), "v0.3.1")

    def test_missing_skeleton_fails_closed(self):
        with self.assertRaises(ValueError):
            make_plan(frameworks("0.4.0"), {"1.101.0"}, ["v0.3.0"], {})

    def test_repair_latest_after_interrupted_promotion(self):
        plan = make_plan(frameworks("0.3.0"), {"1.100.1"}, ["v0.3.0"],
                         {"laravel-0.3.0-rust-1.100.1": {"digest": "abc"}, "latest": {"digest": "old"}})
        self.assertFalse(plan["has_builds"])
        self.assertTrue(plan["promote"])

    def test_new_rust_only(self):
        plan = make_plan(frameworks("0.3.0"), {"1.100.0", "1.100.1"}, ["v0.3.0"],
                         {"laravel-0.3.0-rust-1.100.0": {"digest": "abc"}})
        self.assertEqual(pairs(plan), {("0.3.0", "1.100.1")})

    def test_new_framework_only(self):
        plan = make_plan(frameworks("0.3.0", "0.3.1"), {"1.100.0"}, ["v0.3.0"],
                         {"laravel-0.3.0-rust-1.100.0": {"digest": "abc"}})
        self.assertEqual(pairs(plan), {("0.3.1", "1.100.0")})


if __name__ == "__main__":
    unittest.main()
