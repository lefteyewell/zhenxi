# -*- coding: utf-8 -*-
# PhotoManager - 照片管理系统
# Copyright (C) 2026 蒙汗药
# SPDX-License-Identifier: GPL-3.0-or-later
"""导入前空间预检 check_space 的单元测试（0.7.9d）。"""
import unittest
from unittest import mock

from photo_manager.core.library import SPACE_MARGIN_MB, check_space


class _F:
    """最小 FileInfo 替身：check_space 只用 file_path/file_size。"""

    def __init__(self, path, size):
        self.file_path = path
        self.file_size = size


class TestCheckSpace(unittest.TestCase):
    def setUp(self):
        # 默认所有 disk_usage 探测都给 100GB 空闲
        self._patch = mock.patch("shutil.disk_usage",
                                 lambda p: mock.Mock(free=100 * 1024 ** 3))
        self._patch.start()
        self.addCleanup(self._patch.stop)

    def test_plenty_of_space_returns_none(self):
        files = [_F("d:/photos/a.jpg", 10 * 1024 ** 2)]
        self.assertIsNone(check_space(files, ["e:/libroot"], "c:/app/data"))

    def test_no_files_returns_none(self):
        self.assertIsNone(check_space([], ["e:/libroot"], "c:/app/data"))

    def test_library_shortage_when_copy_exceeds_free(self):
        # 库外照片 50GB > 可用 10GB（+余量仍不足）→ library 预警
        big = 50 * 1024 ** 3
        with mock.patch("shutil.disk_usage",
                        lambda p: mock.Mock(free=10 * 1024 ** 3)):
            issues = check_space([_F("d:/photos/a.jpg", big)],
                                 ["e:/libroot"], "c:/app/data")
        kinds = [i["kind"] for i in issues]
        self.assertIn("library", kinds)
        lib = next(i for i in issues if i["kind"] == "library")
        self.assertEqual(lib["need"], big + SPACE_MARGIN_MB * 1024 * 1024)
        self.assertEqual(lib["free"], 10 * 1024 ** 3)

    def test_photos_inside_roots_not_counted(self):
        # 照片已在库根之下 → 不复制，不产生 library 预警（即使库根盘几乎满）
        with mock.patch("shutil.disk_usage",
                        lambda p: mock.Mock(free=1024)):  # 1KB 可用
            issues = check_space([_F("e:/libroot/sub/a.jpg", 10 * 1024 ** 3)],
                                 ["e:/libroot"], "c:/app/data")
        # 库根盘 1KB 也不会出现 library 预警（库内照片不复制）
        # 但 db 增长检查（100KB+余量 > 1KB）会单独报 database
        self.assertNotIn("library", [i["kind"] for i in (issues or [])])

    def test_database_shortage(self):
        # 数据所在盘仅 1KB，1 张照片也需 100KB+余量 → database 预警
        with mock.patch("shutil.disk_usage",
                        lambda p: mock.Mock(free=1024)):
            issues = check_space([_F("d:/photos/a.jpg", 1024)],
                                 [], "c:/app/data")
        self.assertEqual([i["kind"] for i in issues], ["database"])

    def test_copy_roots_empty_skips_library_check(self):
        # 未设置库根（copy_roots 空）→ 只查数据库增长，不查照片库空间
        with mock.patch("shutil.disk_usage",
                        lambda p: mock.Mock(free=1024)):
            issues = check_space([_F("d:/photos/a.jpg", 50 * 1024 ** 3)],
                                 [], "c:/app/data")
        self.assertEqual([i["kind"] for i in issues], ["database"])

    def test_multiple_issues_reported_both(self):
        with mock.patch("shutil.disk_usage",
                        lambda p: mock.Mock(free=1024)):
            issues = check_space([_F("d:/photos/a.jpg", 10 * 1024 ** 3)],
                                 ["e:/libroot"], "c:/app/data")
        self.assertEqual(sorted(i["kind"] for i in issues),
                         ["database", "library"])


if __name__ == "__main__":
    unittest.main()
