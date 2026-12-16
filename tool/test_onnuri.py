import unittest
from onnuri import collect

address = "대전 서구 둔산로 100 101호"


def shop(paper="Y", digital="N", gu="서구"):
    return dict(zip(("가맹점명", "주소", "시도", "시군구", "소속 시장명(또는 상점가)",
                     "업종", "취급품목", "지류형 가맹 여부", "디지털형 가맹 여부"),
                    ("하나 약국", address, "대전", gu, "시장", "기타소매업", "약국", paper, digital)))


class OnnuriTest(unittest.TestCase):
    def test_flags_and_match(self):
        rows = collect([shop(), shop("N", "Y")], [("abc", "하나약국", address, "약국")])
        self.assertEqual(len(rows), 1)
        self.assertEqual(next(iter(rows.values()))[6:8], [6, "abc"])
        self.assertFalse(collect([shop("N", "N"), shop(gu="동구")], []))

    def test_ambiguous(self):
        for addresses in [[address.replace("101호", "102호")], [address, address.replace("101호", "102호")]]:
            rows = collect([shop()], [(str(i), "하나약국", a, "약국") for i, a in enumerate(addresses)])
            self.assertEqual(next(iter(rows.values()))[6:8], [2, None])
