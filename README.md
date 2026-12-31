# NamozVaqtiKit

A dependency-free Swift package for an iOS prayer-time calendar. It computes
signed daily regional offsets from coordinates and applies them to a
caller-provided reference timetable. It is designed for the Namoz Vaqti iOS
project in Uzbekistan.

**Development preview.** This is a newly created experimental module, not the
production Android code, an official Fatwa Center calendar, or a replacement
for a verified printed timetable. No claim of official accuracy or existing
adoption is made.

## Usage

Add this Swift package to an iOS 16+ app in Xcode, then:

```swift
import NamozVaqtiKit

let calculator = try OffsetCalculator()
let day = try GregorianDay(year: 2027, month: 6, day: 21)
let reference = try Coordinate(latitude: 41.31, longitude: 69.28)
let destination = try Coordinate(latitude: 40.78, longitude: 72.35)
let offsets = try calculator.offsets(on: day, reference: reference,
                                     destination: destination)

// Demonstration data only. Supply verified Tashkent times from your own source.
let example = try PrayerTimes(fajr: 190, sunrise: 292, dhuhr: 745,
                              asr: 1050, maghrib: 1190, isha: 1300)
let regionalTimes = try example.applying(offsets)
```

Times use integer minutes since civil midnight; coordinates are in degrees,
north/east positive. Reference and destination must share a time zone.
The library validates the Gregorian date, coordinate ranges, angle inputs,
time ordering, and crossing feasibility. Unavailable solar crossings throw
errors instead of inventing a value. A negative offset means earlier.

## Calculation model

- Solar declination: [NOAA General Solar Position Calculations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF),
  using the fractional-year approximation at local noon and the correct
  Gregorian year length.
- Solar noon difference: 4 minutes × (reference longitude − destination longitude).
- Dawn: differences in hour angles for a configurable 15.5° experimental
  depression; this is not an officially declared angle.
- Sunset: a configurable 0.833° approximate apparent-sunset depression.
- Offsets remain fractional through the calculations and are rounded once.
- The older regional-table convention maps the dawn offset to Fajr and sunrise,
  and the sunset offset to Asr, Maghrib and Isha. Dhuhr uses the noon offset.
  This mapping follows the legacy workflow; it is not an independent physical
  calculation of each prayer. A caller may supply separate, verified signed
  offsets from an existing calendar using PrayerOffsets directly.

The reference timetable contains all established prayer conventions. No
assumed correction is added to it a second time. The module does not include
a printed calendar, production data, a list of unverified 77 coordinates,
server credentials, signing keys, or proprietary application source.
Terrain, horizon visibility and atmospheric refraction can affect observed
times. Confirm regional values against the authoritative table before
presenting them as prayer times to users.

## Testing

```sh
swift test
python3 -m unittest discover -s reference -p 'test_*.py'
```

The Swift test suite checks identity, east/west signs, leap days, different
seasons, legacy mapping and invalid inputs. A matching dependency-free Python
reference is supplied for reproducible numerical checks, not as proof of
independent astronomical accuracy. Swift CI is configured for macOS; iOS
integration and Xcode/device testing are still required.

## License

MIT. See LICENSE.
