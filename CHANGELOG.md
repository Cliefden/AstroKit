# Changelog

AstroKit follows semantic versioning; while it is 0.x, a minor release may
change numbers. Apps pin `upToNextMinor`, so they opt in to each minor release
explicitly.

## 0.2.2 — 2026-12-22

Accuracy fix for sun events in the Arctic weeks around the midnight sun. **Sun
event numbers change** (a patch release, so apps pinned `upToNextMinor` to 0.2
pick it up); the public API is unchanged. Found while moving Otta to AstroKit
(Otta PR #139, `docs/LEGAL_HOURS_CHECK.md`), where the times set legal hunting
hours.

### Fixed

- **Sunrise, sunset and twilight use the sun's position at the event.** 0.2.x
  took the declination and equation of time once, at the day's solar noon. Near
  the midnight sun the events lie 10–11 h from noon and the sun crosses the
  horizon at a grazing angle, so both events came out up to **5.7 min early in
  spring and 4.2 min late in late summer** against USNO (Kiruna 2026-05-25
  −5.2/−5.7, Tromsø 2026-07-30 +4.2/+4.0), and up to **26 min** on the day next
  to a polar period. Each crossing is now solved separately: from the
  solar-noon estimate, re-solved with the elements at the estimated event time
  until it moves less than 0.1 s, with bisection where the sun grazes the
  horizon. Every reference case is now within 0.8 min of USNO (1.8 min on the
  day next to a polar period). Affects `sunTimes`, `twilightTimes`,
  `twilightBoundaries`, `goldenHourTimes`, `eventTime`,
  `eventTimeClampingPolar`, `upcomingSunEvents`/`nextSunEvent`. Solar noon,
  elevation, position, `sunPath`, `subsolarPoint` and `daylightHours` are
  unchanged.
- **A crossing that happens is no longer dropped.** Whether a crossing exists
  is decided from the sun's actual height at noon and at the lower culmination
  (noon ± 12 h), so polar classification agrees with the times returned. Kiruna
  2026-05-27 (sun rises 00:54, then does not set): `eventTime` and
  `eventTimeClampingPolar` now return the 00:54 sunrise (0.2.1: none, and the
  clamp gave solar noon − 12 h, 00:36), `twilightBoundaries.sunrise` is
  set with `sunset` nil, and `upcomingSunEvents` lists it. `sunTimes` stays nil
  and `polarState` is `.polarDay` (classified by the noon sun), so
  `polarState == nil` still exactly when `sunTimes != nil`.
- `polarState`/`polarCondition` change on such days where 0.2.1 found two
  crossings from the noon declination that do not both happen: Rovaniemi
  2026-07-06 and Longyearbyen 2026-04-18 are now polar day (as USNO has them).

### How much numbers move

Every day of 2026 at 12 places (see README "0.2.2 behaviour vs 0.2.1"):
sunrise/sunset below 55° p50 15 s, max 38 s; at Stockholm/Oslo up to 55 s;
at 60° and above p50 52 s, p95 2.9 min, max 26 min (days next to a polar
period). Civil twilight: below 55° max 44 s; at 60° and above p95 3.5 min,
max 16 min.

### Tests

- Added `ArcticSunEvents022Tests.swift`: USNO reference times for 15 days in
  the midnight-sun weeks (±1 min), 4 days next to a polar period (±2 min),
  Kiruna 2026-05-27's lone sunrise, lone crossings at Kiruna, Rovaniemi and
  Longyearbyen, Kiruna civil twilight near midnight, four mid-latitude rows,
  and a year-long consistency check of polar state against the crossings at
  Kiruna, Tromsø and Longyearbyen.
- No existing expectation changed; all 163 XCTest cases and the Swift Testing
  suites pass (also under `TZ=America/Los_Angeles` and `Pacific/Kiritimati`).
  The largest move under an existing assertion is 0.5 min (Stockholm
  2026-10-25, `test_sunTimes_stockholmAutumnDSTChangeDay_matchesNOAA`; USNO
  06:50/16:13, 0.2.1 +0.0/+0.5 min, 0.2.2 −0.5/+0.0 min).

### Apps

- Otta: re-run `LegalHoursReferenceTests`; its 6-minute midnight-sun tolerance
  can be tightened to 1 minute.
- Equinox Android: port the per-event iteration to `SolarCalculator.kt` along
  with the 0.2 changes.

## 0.2.1 — 2026-11-26

Additive only: no number changes. Moves code Equinox kept in its app, widget
and watch targets into the package.

### Added

- `SolarCalculator.upcomingSunEvents(after:until:latitude:longitude:timeZone:days:)`,
  `nextSunEvent(after:…)` and `SunEvent`: sunrises and sunsets strictly after
  an instant, in time order. The window starts the local day before, so a
  sunset after local midnight at high latitude is found. These replace three
  Equinox copies (Watch, widget, sunset-quality forecaster).
- `MoonCalculator.averageDistance`, `perigeeDistance`, `apogeeDistance` are now
  public (the values are unchanged), so gauges line up with
  `percentOfAverage` and the distance statuses.
- `SolarCalculator.UVLevel.symbolName`.
- `MoonCalculator.EclipsePath`, `eclipsePath(for:)`, `eclipsePath(onUTCDayOf:)`
  and `eclipsePathCoverage`: central-line paths for the seven total and
  annular eclipses from 2026-08-12 to 2030-11-25 (NASA GSFC, public domain).
  These were previously Equinox's `EclipsePaths.json`; they are now Swift data,
  so the package still has no resources. `type` reuses `EclipseType`, so hybrid
  eclipses are covered. Paths for the 2031–2035 central eclipses in the eclipse
  table still need to be added.
- Tests: `Additions021Tests.swift`.

## 0.2.0 — 2026-11-26

Adopts **Lunker's** math wherever the three original implementations
disagreed (0.1 kept Equinox's). Lunker can now replace its own calculators
with no change in its numbers: a differential harness compiling Lunker's
original files next to 0.2 found every compared value bit-identical across
every day of 2026 at six locations and three process time zones (5.37 M
comparisons; the only difference is the 2031-11-14 eclipse type, below).
**Equinox's and Otta's numbers change** when they move to 0.2; see README
"0.2 behaviour vs 0.1" for magnitudes and "Equinox" for what to re-baseline.
The public API is source-compatible with 0.1 (all changes are additive).

### Changed (numbers)

- **Sun times are anchored to the location's calendar day.** `sunTimes`,
  `polarState`, `polarCondition`, `twilightTimes`, `goldenHourTimes`,
  `eventTime` and `eventTimeClampingPolar` evaluate declination and the
  equation of time at the local solar noon of the day containing `date` in the
  given `timeZone`, and add UTC minutes to UTC midnight. Results no longer
  depend on the device time zone or the time of day passed in, and are exact on
  23 h/25 h DST days. Sunrise/sunset move p50 0.7 min, max ~14 min near polar
  night.
- `polarCondition` is now derived from `polarState`, so the two always agree.
- **Golden/blue hour during polar night:** `goldenHourTimes` returns the
  boundaries that do occur (e.g. blue hour at Tromsø in December) instead of
  nil. It is nil only when no boundary is crossed.
- `solarElevation`, `solarPosition`, `sunPath` and `subsolarPoint` evaluate
  declination and the equation of time at the exact instant (0.1: 0 h UT of
  the date). `subsolarPoint` longitude is in [−180, 180).
- `sunPath` samples from local midnight to the next local midnight (23 h/25 h
  on DST days) instead of a fixed 24 h.
- `lastEvent`/`nextEvent` take the year from UTC (0.1: device zone). The
  results are the same.
- **Moon phase name, age and next new/full moon** derive from the sun–moon
  elongation (as illumination already did); the eight bins are centred on
  their events. The name changes on ~1 day in 10, age by p50 0.34 d.
- **Moonrise/moonset** scan to the next local midnight (DST-exact) and keep
  the **last** crossing of each kind; `transitTime` excludes the
  next-midnight sample. The rise altitude stays at −0.12°.
- **Lunar distance** uses Meeus eq. 47 (385 000.56 km base, corrected terms
  `79.661·cos(M−2F)` and `−152.138·cos(2D−Ms−M)`, no duplicated `48.888` term,
  seven more terms). About +600 km; `distanceStatus`/`isSupermoon` can flip
  near thresholds.
- The julian day of an instant keeps its sub-second part (moon calculations).
- **Eclipse table** (Lunker's): each `date` is the UT instant of greatest
  eclipse (0.1: 12:00 device-local), so it lands on the right local day in
  every zone. Adds 2025-03-29, 2025-09-21, 2026-02-17, 2026-03-03 and the
  2027-07-18 penumbral eclipse (49 entries; 0.1 had 44). 17 visibility strings
  were reworded; visibility is now looked up in the host app's main bundle.
  2031-11-14 stays `.solarHybrid` (Lunker lists it as annular because it has no
  hybrid case). `eclipseTableCoverageEnd` is 2035-09-02 01:56 UT.

### Added

- `SolarCalculator.twilightBoundaries(date:latitude:longitude:timeZone:)` and
  `SolarCalculator.TwilightBoundaries`: Lunker's all-optional twilight, which
  also reports twilight during polar night. (`twilightTimes` keeps its
  non-optional `sunrise`/`sunset` and still returns nil when the sun does not
  rise.)
- `MoonCalculator.dayPhase(for:)`: the phase at the day's midday (from
  Lunker).
- `MoonCalculator.MoonPhase.symbolName`: the phase-accurate `moonphase.*` SF
  Symbol. `icon` keeps Equinox's generic symbols.
- `MoonCalculator.MoonPhase.isWaxing`.
- `Tests/AstroKitTests/LunkerPortTests.swift`: Lunker's astronomy tests,
  ported to Swift Testing.

### Tests re-baselined (Equinox-origin, `Tests/AstroKitTests/Equinox`)

- `EclipseTests.test_upcomingEclipses_firstLunarEclipse2025_march14`: expects
  the greatest-eclipse instant 2025-03-14 06:59 UT and checks the day in UTC
  (it read `Calendar.current`, and west of UTC−7 the local date of the UT
  instant is March 13).
- `EclipseTests.test_upcomingEclipses_before2025_includesAllKnown`: also pins
  the whole table at 49 entries (was 44).
- `MoonTimesTests.test_moonTimes_dailyProgression_shiftsLater`: scans New
  York's own day and reads hours in New York's zone. It used the process time
  zone and failed under `TZ=America/Los_Angeles` in 0.1 as well.
- `MoonPhaseTests.test_moonPhase_knownFullMoonJan2025_returnsNearFullMoon` and
  `…Feb2025…`: expect exactly `.fullMoon` (0.1 accepted the gibbous
  neighbours because the name came from the mean-lunation age).
- `MoonPhaseTests.test_moonPhase_fullMoon_ageNear15Days`: tolerance 2 d →
  0.5 d (age is now 14.96 d at the full-moon instant; 0.1 gave 14.22 d).
- `MoonPhaseTests.test_moonPhase_newMoon_ageNearZero`: also requires the age
  to be within 0.5 d of the wrap (29.34 d; 0.1 gave 0.28 d).
- `LunarDistanceTests.test_lunarDistance_averageDistanceCorrect`: also checks
  the three-year mean against the series' base, 385 000.56 ± 150 km (0.2:
  384 953 km; 0.1's was 384 350 km on a 384 400 km base).
- Extended: `TwilightTests.test_twilightTimes_polarRegion_returnsNil` also
  checks `twilightBoundaries` (nil too in midnight sun at 78°N).

All Equinox-origin tests pass under `TZ=Europe/Stockholm`,
`America/Los_Angeles` and `Pacific/Kiritimati`.

## 0.1.0 — 2026-10-27

First release. Sun, moon and solunar astronomy extracted from Equinox's
`SolarCalculator`/`MoonCalculator` (algorithms kept verbatim), with the API a
superset of what Equinox, Lunker and Otta call:

- `SolarCalculator`: NOAA sun times, twilight, golden hour, elevation/azimuth,
  sun path, UV estimate, subsolar point, Meeus equinoxes/solstices; plus
  `polarState` (Lunker) and `eventTimeClampingPolar` (Otta).
- `MoonCalculator`: phase, illumination, moon times, position, distance,
  eclipse table 2025–2035; plus `phaseAngle`/`illuminatedFraction`,
  `transits` and `moonPosition` (Otta), and
  `upcomingEclipses(after:limit:calendar:)`, `eclipseTableCoverageEnd` and
  `EclipseEvent: Identifiable` (Lunker).
- `Solunar`: Knight's solunar periods from Lunker's `SolunarCalculator`,
  without the fishing/hunting score.
- Equinox's 163 Solar/Moon XCTest cases plus Swift Testing suites for the
  added API.
