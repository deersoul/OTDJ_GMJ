import unittest
from refresh import aliases


class DuplicateTest(unittest.TestCase):
    def collect(self, addresses):
        return list(aliases((str(i), "시티약국", "대전 서구 둔산로76, " + a, "약국")
                            for i, a in enumerate(addresses)))

    def test_duplicates(self):
        self.assertEqual(self.collect(["1층 (둔산동,시티크리닉)", "1층 101호 시티약국 (둔산동)"]),
                         [("0", "1")])
        self.assertEqual(self.collect(["1층 101호", "101호"]), [("1", "0")])

    def test_conflict(self):
        for group in [["1층 101호", "1층 102호"], ["지하1층", "1층"],
                      ["1층 101호", "1층", "1층 102호"], ["1층", "101호"],
                      ["A동 1층", "B동 1층"], ["1층 101,102호", "1층 102호"]]:
            self.assertFalse(self.collect(group), group)
        for n, a, i in [("시티", "76", "약국"), ("시티약국", "76-2", "약국"), ("시티약국", "76", "기타")]:
            self.assertFalse(list(aliases([("1", "시티약국", "대전 서구 둔산로76, 1층", "약국"),
                                          ("2", n, "대전 서구 둔산로" + a + ", 1층", i)])))
