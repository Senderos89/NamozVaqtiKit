"""Numerical reference for NamozVaqtiKit's NOAA daily offset approximation."""
import calendar
import datetime as dt
import math
from dataclasses import dataclass


@dataclass(frozen=True)
class Coordinate:
    latitude: float
    longitude: float

    def __post_init__(self):
        if not (math.isfinite(self.latitude) and math.isfinite(self.longitude)
                and abs(self.latitude) < 90 and abs(self.longitude) <= 180):
            raise ValueError("Invalid coordinate")


@dataclass(frozen=True)
class Offsets:
    dawn: int
    noon: int
    sunset: int


def round_minute(value: float) -> int:
    return math.floor(value + 0.5) if value >= 0 else math.ceil(value - 0.5)


def offsets(day: dt.date, reference: Coordinate, destination: Coordinate,
            dawn_depression: float = 15.5, sunset_depression: float = 0.833) -> Offsets:
    if not 1901 <= day.year <= 2099:
        raise ValueError("Unsupported year")
    if not (0 <= sunset_depression <= 2 and sunset_depression < dawn_depression <= 30):
        raise ValueError("Invalid depression")
    gamma = 2 * math.pi * (day.timetuple().tm_yday - 1) / (366 if calendar.isleap(day.year) else 365)
    decl = (0.006918 - 0.399912 * math.cos(gamma) + 0.070257 * math.sin(gamma)
            - 0.006758 * math.cos(2 * gamma) + 0.000907 * math.sin(2 * gamma)
            - 0.002697 * math.cos(3 * gamma) + 0.001480 * math.sin(3 * gamma))

    def angle(latitude, depression):
        phi = math.radians(latitude)
        altitude = math.radians(-depression)
        ratio = ((math.sin(altitude) - math.sin(phi) * math.sin(decl))
                 / (math.cos(phi) * math.cos(decl)))
        if not -1 <= ratio <= 1:
            raise ValueError("Sun does not cross the specified altitude")
        return math.degrees(math.acos(ratio))

    noon = 4 * (reference.longitude - destination.longitude)
    dawn = noon - 4 * (angle(destination.latitude, dawn_depression) - angle(reference.latitude, dawn_depression))
    sunset = noon + 4 * (angle(destination.latitude, sunset_depression) - angle(reference.latitude, sunset_depression))
    return Offsets(*(round_minute(x) for x in (dawn, noon, sunset)))


def apply(times: tuple[int, int, int, int, int, int], delta: Offsets):
    if len(times) != 6 or not all(isinstance(v, int) and 0 <= v < 1440 for v in times):
        raise ValueError("Invalid time")
    if not all(a < b for a, b in zip(times, times[1:])):
        raise ValueError("Invalid sequence")
    result = tuple(t + offset for t, offset in zip(times, (delta.dawn, delta.dawn, delta.noon,
                                                          delta.sunset, delta.sunset, delta.sunset)))
    if not all(0 <= v < 1440 for v in result) or not all(a < b for a, b in zip(result, result[1:])):
        raise ValueError("Invalid resulting sequence")
    return result
