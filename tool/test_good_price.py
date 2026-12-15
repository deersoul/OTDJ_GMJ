import unittest

from build_good_price import match


class GoodPriceTest(unittest.TestCase):
    def test_match(self):
        row = dict(시도="대전광역시", 시군="서구", 업소명="가나 식당",
                   주소="대전광역시 서구 둔산로 14-1 (둔산동) 1층 101호")
        store = ("a", "가나식당", "대전 서구 둔산로14-1, 1층 101호", 36.351, 127.381)
        self.assertEqual(list(match([row], [store])), [("a", (3635, 12738))])
        for field, value in [("시도", "세종"), ("시군", "동구"), ("업소명", "가나식당역점")]:
            self.assertFalse(list(match([{**row, field: value}], [store])))
        for old, new in [("101호", "102호"), ("1층", "2층"), ("14-1", "14"), ("서구", "중구")]:
            self.assertFalse(list(match([{**row, "주소": row["주소"].replace(old, new)}], [store])))
        self.assertFalse(list(match([row], [store, ("b", *store[1:])])))
        self.assertFalse(list(match([row, row], [store])))
