# -*- coding: utf-8 -*-
"""地图/地点跨格聚合桥接测试（0.7.9d）。"""
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from tests.test_c3_features import _add_photo, _make_db
from photo_manager.ui.library_bridge import LibraryBridge


class MapClusterTest(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="pm_mapcluster_")
        self.db = _make_db(self.root)
        # 同一拍摄点跨到相邻格：A 格 1 张、B 格 3 张（133 米跨格分裂场景）
        _add_photo(self.db, os.path.join(self.root, "a.jpg"), "a.jpg",
                   lat=16.831, lon=112.337)
        _add_photo(self.db, os.path.join(self.root, "b.jpg"), "b.jpg",
                   lat=16.832, lon=112.337)
        _add_photo(self.db, os.path.join(self.root, "c.jpg"), "c.jpg",
                   lat=16.832, lon=112.337)
        _add_photo(self.db, os.path.join(self.root, "d.jpg"), "d.jpg",
                   lat=16.832, lon=112.337)
        # 远处独立点（同文件夹，验证跨格合并后文件夹数去重）
        _add_photo(self.db, os.path.join(self.root, "e.jpg"), "e.jpg",
                   folder="far", lat=9.933, lon=115.527)
        self.db.conn.commit()
        self.g = LibraryBridge(self.db.path)

    def tearDown(self):
        self.db.close()
        shutil.rmtree(self.root, ignore_errors=True)

    def test_mapPoints_merges_adjacent(self):
        pts = self.g.mapPoints()
        near = [p for p in pts if abs(p["lat"] - 16.831) < 0.01]
        self.assertEqual(len(near), 1)          # 两格合一簇
        self.assertEqual(near[0]["count"], 4)   # 照片数合并
        keys = [tuple(k) for k in near[0]["keys"]]
        self.assertEqual(set(keys), {(16.831, 112.337), (16.832, 112.337)})

    def test_mapPoints_rep_is_member(self):
        """代表格是成员格且为照片数多者。"""
        pts = self.g.mapPoints()
        near = [p for p in pts if abs(p["lat"] - 16.831) < 0.01][0]
        self.assertIn((near["lat"], near["lon"]),
                      {tuple(k) for k in near["keys"]})
        self.assertEqual((near["lat"], near["lon"]), (16.832, 112.337))

    def test_locations_merges_and_dedups_folders(self):
        locs = [l for l in self.g.locations()
                if abs(l["lat"] - 16.831) < 0.01]
        self.assertEqual(len(locs), 1)
        self.assertEqual(locs[0]["photoCount"], 4)
        self.assertEqual(locs[0]["folderCount"], 1)  # 4 张同文件夹，去重

    def test_locationPhotos_returns_whole_cluster(self):
        rows = self.g.locationPhotos(16.832, 112.337)
        self.assertEqual(len(rows), 4)  # 相邻格照片一并返回

    def test_locationCount_whole_cluster(self):
        self.assertEqual(self.g.locationCount(16.831, 112.337), 4)

    def test_mapCoordsPhotos_with_keys(self):
        pts = self.g.mapPoints()
        near = [p for p in pts if abs(p["lat"] - 16.831) < 0.01][0]
        rows = self.g.mapCoordsPhotos(str(near["keys"]))
        self.assertEqual(len(rows), 4)

    def test_far_points_unaffected(self):
        pts = self.g.mapPoints()
        far = [p for p in pts if abs(p["lat"] - 9.933) < 0.01]
        self.assertEqual(len(far), 1)
        self.assertEqual(far[0]["count"], 1)
        self.assertEqual(len(far[0]["keys"]), 1)


if __name__ == "__main__":
    unittest.main()
