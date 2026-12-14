import unittest
from build_contacts import matches, number

SHOP = ("a" * 24, "해당 약국", "대전 유성구 대학로10, 2층 203호")
ROW = ("해당약국", "대전광역시유성구대학로10(봉명동)", "042) 234-5678", "15155034", "2025-11-27")


class ContactsTest(unittest.TestCase):
    def test_exact_building_and_name(self):
        found = list(matches([SHOP], [ROW, ROW]))
        self.assertEqual(len(found), 1)
        self.assertEqual(found[0][0:3], (SHOP[0], "042-234-5678", ROW[3]))

    def test_ambiguous_or_different_location(self):
        for address in ("대전 유성구 대학로 11", "대전 동구 대학로 10",
                        "대전 유성구 대학로 10-1", "대전 유성구 대학로 10, 3층",
                        "대전 유성구 대학로 10, 202호", "대전 유성구 대학로"):
            self.assertFalse(list(matches([SHOP], [(ROW[0], address, *ROW[2:])])))
        self.assertFalse(list(matches([SHOP], [("다른약국", *ROW[1:])])))
        self.assertFalse(list(matches([SHOP, ("b" * 24, *SHOP[1:])], [ROW])))
        conflicting = (*ROW[:2], "042-234-9876", *ROW[3:])
        self.assertFalse(list(matches([SHOP], [ROW, conflicting])))

    def test_only_public_business_formats(self):
        for bad in ("010-1234-5678", "112", "042-234-5678#",
                    "042-000-0000", "042-234-5678 내선1", "042-234-5678;1", None):
            self.assertIsNone(number(bad))
        self.assertEqual(number("07012345678"), "070-1234-5678")
        self.assertEqual(number("15881234"), "1588-1234")


if __name__ == "__main__":
    unittest.main()
