# -*- coding: utf-8 -*-
"""相邻格并查集聚合测试（0.7.9d 跨格分裂修复）。"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from photo_manager.core.library import cluster_cells


def _members(result):
    return {m for m in result[3]}


class ClusterCellsTest(unittest.TestCase):
    def test_adjacent_cells_merge(self):
        """相邻格合并为单簇，代表格取照片数多者。"""
        out = cluster_cells([(16.831, 112.337, 1), (16.832, 112.337, 3)])
        self.assertEqual(len(out), 1)
        rep_lat, rep_lon, total, members = out[0]
        self.assertEqual((rep_lat, rep_lon), (16.832, 112.337))
        self.assertEqual(total, 4)
        self.assertEqual(_members(out[0]),
                         {(16.831, 112.337), (16.832, 112.337)})

    def test_far_cells_stay_separate(self):
        """不相邻的格不合并（西藏 vs 南沙）。"""
        out = cluster_cells([(29.65, 94.36, 5), (9.93, 115.53, 2)])
        self.assertEqual(len(out), 2)
        self.assertEqual(out[0][2], 5)  # 按总数降序
        self.assertEqual(out[1][2], 2)

    def test_diagonal_adjacency_merges(self):
        """对角相邻（8 邻域）也算相邻。"""
        out = cluster_cells([(10.0, 20.0, 1), (10.001, 20.001, 1)])
        self.assertEqual(len(out), 1)

    def test_chain_merges_into_one(self):
        """L 形链式相邻全部并入一簇。"""
        out = cluster_cells([(10.0, 20.0, 1), (10.001, 20.0, 1),
                             (10.002, 20.0, 1), (10.002, 20.001, 2)])
        self.assertEqual(len(out), 1)
        self.assertEqual(out[0][2], 5)
        self.assertEqual(out[0][0:2], (10.002, 20.001))  # 照片数最多的格为代表
        self.assertEqual(len(out[0][3]), 4)

    def test_rep_tie_break_lexicographic(self):
        """照片数并列时代表格取键字典序最小者。"""
        out = cluster_cells([(10.002, 20.0, 1), (10.001, 20.0, 1)])
        self.assertEqual(out[0][0:2], (10.001, 20.0))

    def test_cluster_split_by_gap(self):
        """链断开（隔一格）分成两簇。"""
        out = cluster_cells([(10.0, 20.0, 1), (10.002, 20.0, 1)])
        self.assertEqual(len(out), 2)

    def test_deterministic_and_sorted(self):
        """同输入两次结果一致，簇按总数降序。"""
        cells = [(10.0, 20.0, 1), (10.001, 20.0, 2), (30.0, 110.0, 3)]
        a = cluster_cells(cells)
        b = cluster_cells(list(reversed(cells)))
        self.assertEqual(a, b)
        self.assertEqual(a[0][2], 3)
        self.assertEqual(a[1][2], 3)

    def test_empty_and_single(self):
        self.assertEqual(cluster_cells([]), [])
        out = cluster_cells([(10.0, 20.0, 7)])
        self.assertEqual(len(out), 1)
        self.assertEqual(out[0], (10.0, 20.0, 7, [(10.0, 20.0)]))


if __name__ == "__main__":
    unittest.main()
