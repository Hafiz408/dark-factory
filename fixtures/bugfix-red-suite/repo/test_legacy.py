import unittest


class LegacyTest(unittest.TestCase):
    def test_legacy(self):
        self.assertEqual("old", "new")


if __name__ == "__main__":
    unittest.main()
