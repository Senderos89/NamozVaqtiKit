import datetime as dt
import unittest
from offsets import Coordinate, Offsets, offsets, apply


class OffsetTests(unittest.TestCase):
    ref = Coordinate(41.31, 69.28)

    def test_leap_year_identity(self):
        date = dt.date(2028, 1, 1)
        for i in range(366):
            self.assertEqual(offsets(date + dt.timedelta(days=i), self.ref, self.ref), Offsets(0, 0, 0))

    def test_longitude_only(self):
        for date in [dt.date(2027, 6, 21), dt.date(2027, 12, 21)]:
            self.assertEqual(offsets(date, self.ref, Coordinate(41.31, 72.28)), Offsets(-12, -12, -12))
            self.assertEqual(offsets(date, self.ref, Coordinate(41.31, 66.28)), Offsets(12, 12, 12))

    def test_season_and_inverse(self):
        north = Coordinate(43, 69.28)
        summer = dt.date(2027, 6, 21)
        winter = dt.date(2027, 12, 21)
        s = offsets(summer, self.ref, north)
        w = offsets(winter, self.ref, north)
        self.assertLess(s.dawn, 0)
        self.assertGreater(s.sunset, 0)
        self.assertGreater(w.dawn, 0)
        self.assertLess(w.sunset, 0)
        self.assertEqual(offsets(summer, north, self.ref), Offsets(-s.dawn, -s.noon, -s.sunset))

    def test_legacy_mapping(self):
        self.assertEqual(apply((360, 470, 750, 930, 1030, 1120), Offsets(-9, -12, -13)),
                         (351, 461, 738, 917, 1017, 1107))

    def test_invalid(self):
        with self.assertRaises(ValueError):
            Coordinate(float('nan'), 1)
        with self.assertRaises(ValueError):
            offsets(dt.date(2027, 6, 21), self.ref, Coordinate(85, 69))
        with self.assertRaises(ValueError):
            offsets(dt.date(2027, 1, 1), self.ref, self.ref, 90)
        with self.assertRaises(ValueError):
            apply((360, 470, 750, 930, 1030, 1120), Offsets(-400, 0, 0))


if __name__ == "__main__":
    unittest.main()
