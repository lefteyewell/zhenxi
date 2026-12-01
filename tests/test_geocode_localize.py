# -*- coding: utf-8 -*-
"""地名显示层映射测试（0.7.8）。"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from photo_manager.core.geocode import localized_name


class LocalizeTest(unittest.TestCase):
    def test_known_names(self):
        self.assertEqual(localized_name("Taiwan"), "中国台湾")
        self.assertEqual(localized_name("Hong Kong"), "中国香港")
        self.assertEqual(localized_name("Macao"), "中国澳门")
        self.assertEqual(localized_name("Macau"), "中国澳门")

    def test_disputed_scs_names(self):
        """0.7.9d：南海诸岛争议条目一律映射为中国官方名称。"""
        self.assertEqual(localized_name("Hoang Sa"), "西沙群岛")
        self.assertEqual(localized_name("Hoàng Sa"), "西沙群岛")
        self.assertEqual(localized_name("Truong Sa"), "南沙群岛")
        self.assertEqual(localized_name("Spratly Islands"), "南沙群岛")
        self.assertEqual(localized_name("Zhongsha Islands"), "中沙群岛")
        self.assertEqual(localized_name("Pratas"), "东沙群岛")
        self.assertEqual(localized_name("Scarborough Shoal"), "黄岩岛")

    def test_unknown_unchanged(self):
        self.assertEqual(localized_name("France"), "France")
        self.assertEqual(localized_name(""), "")
        self.assertIsNone(localized_name(None))

    def test_format_city_only(self):
        """0.7.8b：建议地名只输出城市级，不含国家/地区层级。"""
        from photo_manager.core.geocode import GeoCoder
        td = tempfile.mkdtemp()  # GeoCoder 持有 sqlite 连接，Win 下不能随 with 删除
        if True:
            db = os.path.join(td, "geo.sqlite")
            # 造最小库：countries + aliases + places（_format 只查 aliases）
            import sqlite3
            c = sqlite3.connect(db)
            c.execute("CREATE TABLE countries(code TEXT, name TEXT)")
            c.execute("CREATE TABLE aliases(geoname_id INTEGER, alias TEXT, country TEXT, kind TEXT)")
            c.execute("INSERT INTO countries VALUES('TW','Taiwan')")
            c.commit(); c.close()
            g = GeoCoder(db)
            rec = {"geoname_id": 1, "ascii_name": "Taipei", "name": "Taipei",
                   "admin1": "Taiwan", "country": "TW"}
            out = g._format(rec, 2.0)
            self.assertEqual(out, "Taipei", out)
            self.assertNotIn("中国台湾", out)
            # 5~50 公里保留「距 地名 X公里」就近参考提示（0.7.9d 格式）
            out2 = g._format(rec, 30.0)
            self.assertEqual(out2, "距 Taipei 30公里", out2)
            # 0.7.9d 方案 B：超过 50 公里不再显示自动地名
            self.assertIsNone(g._format(rec, 80.0))
            self.assertIsNone(g._format(rec, 231.0))

    def test_region_name(self):
        """0.7.9d 方案 A：南海诸岛区域盒命中返回官方区域名。"""
        from photo_manager.core.geocode import GeoCoder
        self.assertEqual(GeoCoder._region_name(16.831, 112.337), "西沙群岛")
        self.assertEqual(GeoCoder._region_name(15.117, 117.78), "黄岩岛")
        self.assertEqual(GeoCoder._region_name(9.933, 115.527), "南沙群岛")
        self.assertEqual(GeoCoder._region_name(10.065, 114.062), "南沙群岛")
        self.assertEqual(GeoCoder._region_name(20.698, 116.73), "东沙群岛")
        # 中沙（黄岩岛以外海域）
        self.assertEqual(GeoCoder._region_name(15.6, 114.2), "中沙群岛")
        # 非南海海域/陆地不受影响
        self.assertIsNone(GeoCoder._region_name(39.9, 116.4))  # 北京
        self.assertIsNone(GeoCoder._region_name(28.0, 95.4))   # 藏南
        # 巴拉望岛（117°E 以东）刻意收边排除
        self.assertIsNone(GeoCoder._region_name(9.8, 118.7))

    def test_place_to_bbox_regions(self):
        """区域名可直接用于 gps:地名 搜索（返回内置区域盒）。"""
        from photo_manager.core.geocode import GeoCoder
        td = tempfile.mkdtemp()
        db = os.path.join(td, "geo.sqlite")
        import sqlite3
        c = sqlite3.connect(db)
        c.execute("CREATE TABLE countries(code TEXT, name TEXT)")
        c.execute("CREATE TABLE aliases(geoname_id INTEGER, alias TEXT, "
                  "country TEXT, admin1 TEXT, kind TEXT)")
        c.commit(); c.close()
        g = GeoCoder(db)
        for q, expect in (("西沙群岛", "西沙群岛"), ("南沙", "南沙群岛"),
                          ("黄岩岛", "黄岩岛")):
            bbox = g.place_to_bbox(q)
            self.assertIsNotNone(bbox, q)
            self.assertEqual(GeoCoder._region_name((bbox[0]+bbox[1])/2,
                                                   (bbox[2]+bbox[3])/2), expect)


if __name__ == "__main__":
    unittest.main()
