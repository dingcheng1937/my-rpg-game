"""Tests for the complete Dota 1 (6.83d) replica catalog."""
import json
from pathlib import Path
import unittest

import lane
import manage
import replica


class ReplicaTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = replica.build()
        cls.snapshot = manage.read("reference/6.83d/opendota-683d.json")

    def test_full_reference_coverage(self):
        c = self.catalog
        self.assertEqual(len(c["heroes"]), 112)
        self.assertEqual(sum(len(h["skills"]) for h in c["heroes"].values()), 448)
        self.assertEqual(len(c["abilities"]), 4374)
        self.assertEqual(len(c["units"]), 1923)
        self.assertEqual(len(c["items"]["items"]), 997)
        self.assertEqual(len(c["items"]["recipes"]), 92)
        self.assertEqual(set(c["creeps"]["lane"]), {"melee", "ranged", "siege"})
        self.assertGreater(len(c["creeps"]["neutral"]), 100)

    def test_every_skill_slot_and_recipe_resolves(self):
        c = self.catalog
        for hero in c["heroes"].values():
            for slot in hero["skills"]:
                self.assertIn(slot["id"], c["abilities"], f"{hero['id']} slot {slot['id']}")
        shop_ids = {row["id"] for row in c["items"]["shop"]}
        for rule in c["items"]["recipes"]:
            self.assertIn(rule["shop_id"], shop_ids)
            self.assertTrue(rule["inputs"])

    def test_inheritance_never_invents_zero(self):
        # Nfir has no strength field in the 6.83d unit table; it must stay absent.
        stats = self.catalog["heroes"]["Nfir"]["stats"]
        self.assertNotIn("str", stats)
        self.assertEqual(stats["agi_gain"], 2.9)
        self.assertEqual(stats["speed"], 305)
        self.assertEqual(stats["attack_range"], 500)

    def test_baseline_heroes_match_snapshot(self):
        for code, expected in self.snapshot["heroes"].items():
            stats = self.catalog["heroes"][code]["stats"]
            self.assertEqual(stats["speed"], expected["speed"])
            self.assertEqual(stats["attack_range"], expected["range"])
            self.assertEqual(stats["attack_period"], 1.7)
            self.assertEqual(stats["hp"], 150)

    def test_lane_creeps_match_game_table(self):
        game = lane.read_lane(lane.SOURCE)["creeps"]
        for kind, ref in self.catalog["creeps"]["lane"].items():
            row = game[kind]
            self.assertEqual(ref["hp"], row["hp"])
            self.assertEqual(ref["attack_period"], row["period"])
            self.assertEqual(ref["attack_range"], row["reach"])
            self.assertEqual(ref["gold_min"], row["gold_min"])
            self.assertEqual(ref["gold_max"], row["gold_max"])
            self.assertEqual(ref["xp"], row["xp"])

    def test_generated_files_are_current(self):
        replica.sync(False)
        loader = (replica.ROOT / "scenes/frontline/replica_data.gd").read_text("utf-8")
        self.assertIn('"heroes": 112', loader)
        self.assertIn('"abilities": 4374', loader)
        for name in ("heroes", "abilities", "units", "items", "creeps"):
            target = replica.OUT / f"{name}.json"
            self.assertTrue(target.is_file())
            self.assertEqual(json.loads(target.read_text("utf-8-sig")), self.catalog[name])


if __name__ == "__main__":
    unittest.main()
