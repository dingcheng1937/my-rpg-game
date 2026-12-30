"""Offline tests for the data manager. No original maps or changes to project files needed."""
from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import manage


class ManagementTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.project = manage.load_project()
        cls.manifest, cls.version, cls.tables, cls.roster = cls.project

    def setUp(self):
        output = redirect_stdout(StringIO())
        self.output = output.__enter__()
        self.addCleanup(output.__exit__, None, None, None)

    def test_checkout_without_local_copies(self):
        original = Path.exists

        def exists(file):
            return "sources" not in file.parts and original(file)

        with patch.object(Path, "exists", exists), patch.object(Path, "write_bytes") as write:
            manage.sync(self.project, False, False)
            self.assertIn("0/5", self.output.getvalue())
            write.assert_not_called()

    def test_missing_required_copy(self):
        with patch.object(Path, "is_file", return_value=False):
            with self.assertRaisesRegex(ValueError, "缺少本地文件"):
                manage.check_sources(self.manifest, True)

    def test_reject_path_outside_data_tree(self):
        with self.assertRaisesRegex(ValueError, "越界"):
            manage.path("../outside.json")

    def test_slot_order_matters(self):
        with patch.dict(self.roster[0], {"6.83d技能ID（原顺序）": "A01F"}):
            with self.assertRaisesRegex(ValueError, "技能表"):
                manage.sync(self.project, False, False)

    def test_rule_must_resolve_to_the_same_shop_id(self):
        with patch.dict(self.tables["recipes"][0], {"shop_id": "wrong"}):
            with self.assertRaisesRegex(ValueError, "成品映射"):
                manage.sync(self.project, False, False)

    def test_snapshot_change_is_detected_before_any_writes(self):
        with patch.dict(self.manifest["reference_sha256_lf"], {self.version["snapshot"]: "00"}):
            with patch.object(Path, "write_bytes") as write:
                with self.assertRaisesRegex(ValueError, "参考文件有变动"):
                    manage.sync(self.project, True, False)
                write.assert_not_called()

    def test_modified_game_table_only_rebuilds_its_script(self):
        data = manage.lane.read_lane(manage.lane.SOURCE)
        data["income"]["start_gold"] += 1
        with patch.object(manage.lane, "read_lane", return_value=data):
            with patch.object(Path, "write_bytes", autospec=True) as write:
                with self.assertRaisesRegex(ValueError, "lane_data.gd"):
                    manage.sync(self.project, False, False)
                write.assert_not_called()
                manage.sync(self.project, True, False)
                write.assert_called_once_with(manage.lane.OUTPUT, manage.lane.render(data))

    def test_wrong_raze_with_identical_cost_is_rejected(self):
        groups = self.version["playable"]["Nfir"]["skills"]
        with patch.dict(groups, {"gale": ["A0EY", "A0EZ", "A0F0"]}):
            with self.assertRaisesRegex(ValueError, "影压"):
                manage.sync(self.project, False, False)

    def test_first_wave_timing_and_missile_bounds(self):
        data = manage.lane.read_lane(manage.lane.SOURCE)
        for unit, attr, value in [
            ("ranged", "unec_point", 1.0), ("ranged", "missile", 0.0),
            ("melee", "missile", 100.0), ("khan", "point", 1.5),
            ("outrunner", "gold_dice", 0), ("stomp", "windup", 0.0),
        ]:
            with self.subTest(unit=unit, attr=attr), patch.dict(data["opening"][unit], {attr: value}):
                with patch.object(Path, "read_text", return_value=json.dumps(data)):
                    with self.assertRaisesRegex(ValueError, "opening"):
                        manage.lane.read_lane(manage.lane.SOURCE)

    def test_lookup(self):
        for term, result in [("影魔", "A0EY/A0FH/A0F0"), ("火女", "H004"), ("A01F", "Osh1"),
                             ("神杖", "AghanimsScepterBasic")]:
            with self.subTest(term=term), redirect_stdout(StringIO()) as output:
                manage.find(self.project, term)
                self.assertIn(result, output.getvalue())


if __name__ == "__main__":
    unittest.main()
