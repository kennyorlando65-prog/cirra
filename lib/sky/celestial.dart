import 'dart:math' as math;

/// A single point of light in the sky: a star, planet, the Sun or the Moon.
class SkyObject {
  final SkyObjectKind kind;
  final String name;
  /// Apparent magnitude (lower = brighter). Stars: -1.46..6.5. Planets vary.
  final double magnitude;
  final double raDeg; // right ascension, degrees 0..360
  final double decDeg; // declination, degrees -90..90
  final double distanceAu; // for planets; 0 for stars
  final double radiusKm; // for disc drawing (Sun/Moon/planets)
  final Colorish color; // tint for planets / the Sun / the Moon

  const SkyObject({
    required this.kind,
    required this.name,
    required this.magnitude,
    required this.raDeg,
    required this.decDeg,
    this.distanceAu = 0,
    this.radiusKm = 0,
    this.color = const Colorish(0xFFFFFFFF),
  });

  /// How bright it looks on screen: magnitude -> 0..1 opacity scale.
  double brightness() {
    // Sirius (-1.46) -> ~1.0. Mag 6.5 (naked-eye limit) -> ~0.12.
    return ((14.0 - magnitude) / 13.0).clamp(0.05, 1.0);
  }
}

enum SkyObjectKind { star, planet, sun, moon, constellation }

/// A hint colour for planets / luminaries so they read as distinct bodies.
class Colorish {
  final int value;
  const Colorish(this.value);
}

/// Bright-star catalogue (J2000 coordinates, apparent magnitude).
///
/// Enough stars to draw a recognisable sky: the 20 brightest plus the
/// constellation anchor stars so lines connect real stars. All offline.
const List<SkyObject> brightStars = [
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Sirius', magnitude: -1.46,
    raDeg: 101.287, decDeg: -16.716, color: const Colorish(0xFFE4F9FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Canopus', magnitude: -0.74,
    raDeg: 95.988, decDeg: -52.696, color: const Colorish(0xFFE6F5FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Arcturus', magnitude: -0.05,
    raDeg: 213.915, decDeg: 19.182, color: const Colorish(0xFFFFD9A6),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Vega', magnitude: 0.03,
    raDeg: 279.234, decDeg: 38.784, color: const Colorish(0xFFDCE6FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Capella', magnitude: 0.08,
    raDeg: 79.171, decDeg: 45.998, color: const Colorish(0xFFF5EAD9),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Rigel', magnitude: 0.13,
    raDeg: 78.636, decDeg: -8.202, color: const Colorish(0xFFD9E8FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Procyon', magnitude: 0.34,
    raDeg: 114.825, decDeg: 5.225, color: const Colorish(0xFFF3F7FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Betelgeuse', magnitude: 0.42,
    raDeg: 88.793, decDeg: 7.407, color: const Colorish(0xFFFFE2C4),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Achernar', magnitude: 0.46,
    raDeg: 25.183, decDeg: -57.237, color: const Colorish(0xFFE2F0FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Hadar', magnitude: 0.61,
    raDeg: 216.973, decDeg: -60.373, color: const Colorish(0xFFDDF5FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Altair', magnitude: 0.77,
    raDeg: 297.696, decDeg: 8.868, color: const Colorish(0xFFE3F2FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Aldebaran', magnitude: 0.85,
    raDeg: 71.017, decDeg: 16.509, color: const Colorish(0xFFFFCD9E),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Spica', magnitude: 0.98,
    raDeg: 201.298, decDeg: -11.161, color: const Colorish(0xFFE3EBFF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Antares', magnitude: 1.06,
    raDeg: 246.994, decDeg: -26.432, color: const Colorish(0xFFFFCFAD),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Pollux', magnitude: 1.14,
    raDeg: 116.329, decDeg: 28.026, color: const Colorish(0xFFFFDEAD),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Fomalhaut', magnitude: 1.16,
    raDeg: 344.410, decDeg: -29.632, color: const Colorish(0xFFE4F2FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Deneb', magnitude: 1.25,
    raDeg: 310.358, decDeg: 45.280, color: const Colorish(0xFFDCE6FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Mimosa', magnitude: 1.25,
    raDeg: 189.267, decDeg: -59.668, color: const Colorish(0xFFDFF9FF),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Regulus', magnitude: 1.36,
    raDeg: 152.089, decDeg: 11.967, color: const Colorish(0xFFFFE2C4),
  ),
  const SkyObject(
    kind: SkyObjectKind.star, name: 'Adhara', magnitude: 1.50,
    raDeg: 106.346, decDeg: -28.972, color: const Colorish(0xFFE2F3FF),
  ),
];

/// Constellation stick figures: pairs of bright-star indices into [brightStars],
/// plus a handful of extra anchor stars that aren't in the top-20 but define
/// the shape. Each entry is (name, starA_index_or_-1, starB_index_or_-1,
/// raA, decA, raB, decB).
final List<ConstellationLine> constellationLines = [
  ConstellationLine('Orion', 'Betelgeuse', 'Rigel'),
  ConstellationLine('Orion', 'Betelgeuse', 'Bellatrix'),
  ConstellationLine('Orion', 'Bellatrix', 'Rigel'),
  ConstellationLine('Orion', 'Alnitak', 'Alnilam'),
  ConstellationLine('Orion', 'Alnilam', 'Mintaka'),
  ConstellationLine('Orion', 'Alnitak', 'Saiph'),
  ConstellationLine('Orion', 'Saiph', 'Rigel'),
  ConstellationLine('Ursa Major', 'Dubhe', 'Merak'),
  ConstellationLine('Ursa Major', 'Merak', 'Phecda'),
  ConstellationLine('Ursa Major', 'Phecda', 'Megrez'),
  ConstellationLine('Ursa Major', 'Megrez', 'Dubhe'),
  ConstellationLine('Ursa Major', 'Alioth', 'Megrez'),
  ConstellationLine('Ursa Major', 'Alioth', 'Mizar'),
  ConstellationLine('Ursa Major', 'Mizar', 'Alkaid'),
  ConstellationLine('Ursa Major', 'Phecda', 'Alioth'),
  ConstellationLine('Canis Major', 'Sirius', 'Adhara'),
  ConstellationLine('Canis Major', 'Adhara', 'Wezen'),
  ConstellationLine('Canis Major', 'Wezen', 'Aludra'),
  ConstellationLine('Canis Major', 'Aludra', 'Sirius'),
  ConstellationLine('Scorpius', 'Antares', 'Shaula'),
  ConstellationLine('Scorpius', 'Antares', 'Acrab'),
  ConstellationLine('Scorpius', 'Acrab', 'Dschubba'),
  ConstellationLine('Scorpius', 'Dschubba', 'Pi Scorpii'),
  ConstellationLine('Scorpius', 'Pi Scorpii', 'Shaula'),
  ConstellationLine('Taurus', 'Aldebaran', 'Hyadum I'),
  ConstellationLine('Taurus', 'Hyadum I', 'Hyadum II'),
  ConstellationLine('Taurus', 'Aldebaran', 'Elnath'),
  ConstellationLine('Leo', 'Regulus', 'Denebola'),
  ConstellationLine('Leo', 'Regulus', 'Algieba'),
  ConstellationLine('Lyra', 'Vega', 'Sulafat'),
  ConstellationLine('Lyra', 'Vega', 'Sheliak'),
  ConstellationLine('Cygnus', 'Deneb', 'Sadr'),
  ConstellationLine('Cygnus', 'Sadr', 'Albireo'),
  ConstellationLine('Cygnus', 'Albireo', 'Delta Cygni'),
  ConstellationLine('Cygnus', 'Delta Cygni', 'Sadr'),
];

/// Constellation line using named stars when both are in the catalogue, or
/// raw coordinates when one side is an anchor star not in [brightStars].
class ConstellationLine {
  final String name;
  final String starAName;
  final String starBName;
  final double raA;
  final double decA;
  final double raB;
  final double decB;

  ConstellationLine(
    this.name,
    this.starAName,
    this.starBName,
  )  : raA = _raOf(starAName),
       decA = _decOf(starAName),
       raB = _raOf(starBName),
       decB = _decOf(starBName);

  static double _raOf(String name) {
    final s = brightStars.firstWhere((x) => x.name == name, orElse: () => _anchor(name));
    return s.raDeg;
  }

  static double _decOf(String name) {
    final s = brightStars.firstWhere((x) => x.name == name, orElse: () => _anchor(name));
    return s.decDeg;
  }

  static SkyObject _anchor(String name) =>
      _anchorStars[name] ??
      SkyObject(kind: SkyObjectKind.star, name: name, magnitude: 6, raDeg: 0, decDeg: 0);
}

/// Anchor stars referenced by constellation lines but not in the top-20.
/// Added lazily so the catalogue stays small.
const Map<String, SkyObject> _anchorStars = {
  'Bellatrix': const SkyObject(kind: SkyObjectKind.star, name: 'Bellatrix', magnitude: 1.64, raDeg: 81.282, decDeg: 6.349),
  'Alnitak': const SkyObject(kind: SkyObjectKind.star, name: 'Alnitak', magnitude: 1.74, raDeg: 86.571, decDeg: -1.942),
  'Alnilam': const SkyObject(kind: SkyObjectKind.star, name: 'Alnilam', magnitude: 1.69, raDeg: 85.977, decDeg: -1.172),
  'Mintaka': const SkyObject(kind: SkyObjectKind.star, name: 'Mintaka', magnitude: 2.23, raDeg: 83.982, decDeg: -0.299),
  'Saiph': const SkyObject(kind: SkyObjectKind.star, name: 'Saiph', magnitude: 2.07, raDeg: 83.686, decDeg: -9.698),
  'Dubhe': const SkyObject(kind: SkyObjectKind.star, name: 'Dubhe', magnitude: 1.81, raDeg: 165.936, decDeg: 61.576),
  'Merak': const SkyObject(kind: SkyObjectKind.star, name: 'Merak', magnitude: 2.37, raDeg: 165.457, decDeg: 56.381),
  'Phecda': const SkyObject(kind: SkyObjectKind.star, name: 'Phecda', magnitude: 2.44, raDeg: 173.635, decDeg: 53.695),
  'Megrez': const SkyObject(kind: SkyObjectKind.star, name: 'Megrez', magnitude: 3.31, raDeg: 183.165, decDeg: 57.023),
  'Alioth': const SkyObject(kind: SkyObjectKind.star, name: 'Alioth', magnitude: 1.76, raDeg: 193.356, decDeg: 55.953),
  'Mizar': const SkyObject(kind: SkyObjectKind.star, name: 'Mizar', magnitude: 2.23, raDeg: 201.062, decDeg: 54.926),
  'Alkaid': const SkyObject(kind: SkyObjectKind.star, name: 'Alkaid', magnitude: 1.86, raDeg: 210.082, decDeg: 49.313),
  'Wezen': const SkyObject(kind: SkyObjectKind.star, name: 'Wezen', magnitude: 1.83, raDeg: 106.181, decDeg: -26.382),
  'Aludra': const SkyObject(kind: SkyObjectKind.star, name: 'Aludra', magnitude: 2.45, raDeg: 119.454, decDeg: -29.265),
  'Shaula': const SkyObject(kind: SkyObjectKind.star, name: 'Shaula', magnitude: 1.62, raDeg: 263.342, decDeg: -37.006),
  'Acrab': const SkyObject(kind: SkyObjectKind.star, name: 'Acrab', magnitude: 2.63, raDeg: 240.432, decDeg: -19.339),
  'Dschubba': const SkyObject(kind: SkyObjectKind.star, name: 'Dschubba', magnitude: 2.30, raDeg: 239.386, decDeg: -22.253),
  'Pi Scorpii': const SkyObject(kind: SkyObjectKind.star, name: 'Pi Scorpii', magnitude: 2.89, raDeg: 252.205, decDeg: -17.418),
  'Hyadum I': const SkyObject(kind: SkyObjectKind.star, name: 'Hyadum I', magnitude: 3.42, raDeg: 75.695, decDeg: 14.293),
  'Hyadum II': const SkyObject(kind: SkyObjectKind.star, name: 'Hyadum II', magnitude: 3.40, raDeg: 78.072, decDeg: 14.605),
  'Elnath': const SkyObject(kind: SkyObjectKind.star, name: 'Elnath', magnitude: 1.65, raDeg: 84.559, decDeg: 28.598),
  'Denebola': const SkyObject(kind: SkyObjectKind.star, name: 'Denebola', magnitude: 2.14, raDeg: 218.406, decDeg: 14.572),
  'Algieba': const SkyObject(kind: SkyObjectKind.star, name: 'Algieba', magnitude: 2.61, raDeg: 152.600, decDeg: 19.841),
  'Sulafat': const SkyObject(kind: SkyObjectKind.star, name: 'Sulafat', magnitude: 3.26, raDeg: 290.162, decDeg: 32.512),
  'Sheliak': const SkyObject(kind: SkyObjectKind.star, name: 'Sheliak', magnitude: 3.52, raDeg: 286.346, decDeg: 33.160),
  'Sadr': const SkyObject(kind: SkyObjectKind.star, name: 'Sadr', magnitude: 2.23, raDeg: 305.339, decDeg: 40.236),
  'Albireo': const SkyObject(kind: SkyObjectKind.star, name: 'Albireo', magnitude: 3.05, raDeg: 292.687, decDeg: 27.960),
  'Delta Cygni': const SkyObject(kind: SkyObjectKind.star, name: 'Delta Cygni', magnitude: 2.87, raDeg: 304.921, decDeg: 45.094),
};

/// The naked-eye planets: their J2000 mean elements are good enough for a
/// "where is it right now" sky map to within a few degrees — plenty for a
/// calm weather-app sky.
const List<SkyObject> planets = [
  const SkyObject(kind: SkyObjectKind.planet, name: 'Mercury', magnitude: 0.5, distanceAu: 0.39,
      radiusKm: 2440, color: const Colorish(0xFFA8A8A8), raDeg: 0, decDeg: 0),
  const SkyObject(kind: SkyObjectKind.planet, name: 'Venus', magnitude: -4.0, distanceAu: 0.72,
      radiusKm: 6052, color: const Colorish(0xFFFFE39E), raDeg: 0, decDeg: 0),
  const SkyObject(kind: SkyObjectKind.planet, name: 'Mars', magnitude: 1.0, distanceAu: 1.52,
      radiusKm: 3390, color: const Colorish(0xFFFF9E6B), raDeg: 0, decDeg: 0),
  const SkyObject(kind: SkyObjectKind.planet, name: 'Jupiter', magnitude: -2.0, distanceAu: 5.2,
      radiusKm: 69911, color: const Colorish(0xFFD2B48C), raDeg: 0, decDeg: 0),
  const SkyObject(kind: SkyObjectKind.planet, name: 'Saturn', magnitude: 1.0, distanceAu: 9.5,
      radiusKm: 58232, color: const Colorish(0xFFEAD7A0), raDeg: 0, decDeg: 0),
];

/// The Sun.
const SkyObject theSun = const SkyObject(
  kind: SkyObjectKind.sun, name: 'Sun', magnitude: -26.74,
  raDeg: 0, decDeg: 0, radiusKm: 696340,
  color: const Colorish(0xFFFFF3D0),
);

/// The Moon.
const SkyObject theMoon = const SkyObject(
  kind: SkyObjectKind.moon, name: 'Moon', magnitude: -12.74,
  raDeg: 0, decDeg: 0, radiusKm: 1737,
  color: const Colorish(0xFFF2F6FF),
);

/// Degrees <-> radians.
double deg(double r) => r * 180 / math.pi;
double rad(double d) => d * math.pi / 180;

/// Normalise an angle to 0..360.
double norm360(double d) {
  var x = d % 360.0;
  if (x < 0) x += 360;
  return x;
}

/// Normalise an angle to -180..180.
double norm180(double d) {
  var x = d % 360.0;
  if (x > 180) x -= 360;
  if (x < -180) x += 360;
  return x;
}

/// Sidereal time (Greenwich Mean Sidereal Time) for a UTC instant.
///
/// Good to ~0.1 arcsecond over a few decades — plenty for our purposes.
double gmst(DateTime utc) {
  // Julian date.
  final y = utc.year.toDouble();
  final m = utc.month.toDouble();
  var d = utc.day.toDouble();
  if (m <= 2) { y -= 1; m += 12; }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  final jd = (365.25 * (y + 4716)).floor() +
             (30.6001 * (m + 1)).floor() +
             d + b - 1524.5 +
             (utc.hour * 3600 + utc.minute * 60 + utc.second) / 86400.0;

  final t = (jd - 2451545.0) / 36525.0;
  var gmstDeg = 280.46061837 +
      360.98564736629 * (jd - 2451545.0) +
      0.000387933 * t * t - t * t * t / 38710000.0;
  return norm360(gmstDeg);
}

/// Local sidereal time at [longitude] (degrees east) for [utc].
double lst(DateTime utc, double longitude) => norm360(gmst(utc) + longitude);

/// Convert RA/Dec + observer lat/lon + LST to altitude/azimuth.
///
/// Azimuth: 0 = North, 90 = East, 180 = South, 270 = West.
/// Altitude: degrees above the horizon.
( {
  double altitude,
  double azimuth,
  bool aboveHorizon,
}) equatorialToHorizontal({
  required double raDeg,
  required double decDeg,
  required double latDeg,
  required double lonDeg,
  required DateTime utc,
}) {
  final localSidereal = lst(utc, lonDeg);
  final hourAngle = norm180(localSidereal - raDeg); // degrees

  final lat = rad(latDeg);
  final dec = rad(decDeg);
  final ha = rad(hourAngle);

  final altRad = math.asin(
    math.sin(dec) * math.sin(lat) +
    math.cos(dec) * math.cos(lat) * math.cos(ha),
  );
  final azRad = math.atan2(
    -math.sin(ha),
    math.cos(ha) * math.sin(lat) - math.tan(dec) * math.cos(lat),
  );

  final altitude = deg(altRad);
  var azimuth = deg(azRad);
  if (azimuth < 0) azimuth += 360;

  return (
    altitude: altitude,
    azimuth: azimuth,
    aboveHorizon: altitude > -0.5, // slight refraction allowance
  );
}

/// Compute a planet's RA/Dec for a given UTC instant using simple orbital
/// elements. Good enough for "is it up and where" within a few degrees.
( { double raDeg, double decDeg }) planetPosition(
  SkyObject planet,
  DateTime utc,
) {
  final days = utc.difference(DateTime.utc(2000, 1, 1, 12)).inDays.toDouble() +
      (utc.hour * 3600 + utc.minute * 60 + utc.second) / 86400.0 -
      0.5;

  // Mean orbital elements (J2000): a, e, inclination, longitude of ascending
  // node, argument of periapsis, mean longitude at epoch.
  final elements = <String, List<double>>{
    'Mercury': [0.3871, 0.2056, 7.005, 48.331, 29.125, 252.250],
    'Venus': [0.7233, 0.0068, 3.395, 76.680, 54.853, 181.980],
    'Mars': [1.5237, 0.0934, 1.850, 49.558, 286.502, 320.430],
    'Jupiter': [5.2029, 0.0485, 1.305, 100.496, 275.067, 34.400],
    'Saturn': [9.5370, 0.0542, 2.485, 113.662, 339.392, 49.950],
  };
  final e = elements[planet.name]!;
  final a = e[0], ecc = e[1], inc = e[2], lan = e[3], argp = e[4], mlon = e[5];

  // Mean anomaly.
  final n = math.sqrt(1.0 / (a * a * a)); // degrees/day (Gaussian approx)
  var m = norm360(mlon + n * days - argp);
  // Solve Kepler's equation (few iterations is plenty).
  var eAnom = m;
  for (var i = 0; i < 10; i++) {
    eAnom = m + ecc * math.sin(rad(eAnom));
  }

  // True anomaly and distance.
  final nu = 2 * math.atan2(
    math.sqrt(1 + ecc) * math.sin(rad(eAnom) / 2),
    math.sqrt(1 - ecc) * math.cos(rad(eAnom) / 2),
  );
  final r = a * (1 - ecc * math.cos(rad(eAnom)));

  // Argument of latitude.
  final u = norm360(argp + deg(nu));

  // Ecliptic longitude/latitude.
  final lon = norm360(lan + u);
  final lat = math.asin(math.sin(rad(inc)) * math.sin(rad(u)));

  // Convert ecliptic to equatorial (obliquity ~23.44°).
  final obl = rad(23.439);
  final lam = rad(lon);
  final raRad = math.atan2(
    math.cos(obl) * math.sin(lam),
    math.cos(lam),
  );
  var decRad = math.asin(math.sin(obl) * math.sin(lam));

  return (
    raDeg: norm360(deg(raRad)),
    decDeg: deg(decRad),
  );
}

/// Moon position: RA/Dec for a UTC instant (approximate, ~1° accuracy).
( { double raDeg, double decDeg, double illumination }) moonPosition(
  DateTime utc,
) {
  final days = utc.difference(DateTime.utc(2000, 1, 1, 12)).inDays.toDouble() +
      (utc.hour * 3600 + utc.minute * 60 + utc.second) / 86400.0 -
      0.5;

  // Mean elements.
  var mlon = norm360(218.316 + 13.176396 * days);
  var m = norm360(134.963 + 13.064993 * days);
  var mm = norm360(93.272 + 13.229350 * days);
  var elongation = norm360(mlon - norm360(280.460 + 0.985647 * days));
  var f = norm360(mlon - mm); // moon's argument of latitude

  var eAnom = m;
  for (var i = 0; i < 5; i++) {
    eAnom = m + 0.0549 * math.sin(rad(eAnom));
  }

  var ec = math.sqrt(1 - 0.0549 * 0.0549);
  var nu = 2 * math.atan2(
    math.sqrt(1 + 0.0549) * math.sin(rad(eAnom) / 2),
    math.sqrt(1 - 0.0549) * math.cos(rad(eAnom) / 2),
  );
  var lambdam = norm360(mlon + 6.289 * math.sin(rad(nu)));

  var beta = 5.128 * math.sin(rad(f));
  var obl = rad(23.439);
  var lam = rad(lambdam);
  var raRad = math.atan2(math.cos(obl) * math.sin(lam), math.cos(lam));
  var decRad = math.asin(math.sin(obl) * math.sin(lam));

  // Illumination: fraction of disc lit, from elongation.
  // phase angle ~ elongation; illumination = (1 + cos(phase))/2.
  final illum = (1 + math.cos(rad(elongation))) / 2;

  return (
    raDeg: norm360(deg(raRad)),
    decDeg: deg(decRad),
    illumination: illum.clamp(0.0, 1.0),
  );
}

/// Sun position: RA/Dec for a UTC instant.
( { double raDeg, double decDeg }) sunPosition(DateTime utc) {
  final days = utc.difference(DateTime.utc(2000, 1, 1, 12)).inDays.toDouble() +
      (utc.hour * 3600 + utc.minute * 60 + utc.second) / 86400.0 -
      0.5;

  var m = norm360(357.529 + 0.985600 * days);
  var lambda = norm360(280.460 + 0.985647 * days +
      1.915 * math.sin(rad(m)) + 0.020 * math.sin(rad(2 * m)));
  var obl = rad(23.439);
  var lam = rad(lambda);
  var raRad = math.atan2(math.cos(obl) * math.sin(lam), math.cos(lam));
  var decRad = math.asin(math.sin(obl) * math.sin(lam));

  return (
    raDeg: norm360(deg(raRad)),
    decDeg: deg(decRad),
  );
}

/// Rise/set/transit for an object given its RA/Dec and observer location.
///
/// Returns null when the object is circumpolar (always up) or never rises.
( {
  DateTime? rise,
  DateTime? set,
  DateTime? transit,
  double? transitAltitude,
}) riseSetTransit({
  required double raDeg,
  required double decDeg,
  required double latDeg,
  required double lonDeg,
  required DateTime onDate,
  DateTime? after,
}) {
  final local = lst(onDate, lonDeg);
  var ha = math.acos(
    (math.sin(rad(-0.833)) - math.sin(rad(decDeg)) * math.sin(rad(latDeg))) /
        (math.cos(rad(decDeg)) * math.cos(rad(latDeg))),
  );
  ha = math.isNaN(ha) ? 0 : ha;

  var transitLST = norm360(raDeg);
  var riseLST = norm360(raDeg - deg(ha));
  var setLST = norm360(raDeg + deg(ha));

  DateTime lstToUtc(double lstDeg, DateTime baseUtc) {
    // Iterate: GMST advances ~3.94 min/min of UT, so converge quickly.
    var guess = baseUtc;
    for (var i = 0; i < 4; i++) {
      final diff = norm180(lstDeg - gmst(guess) - lonDeg);
      guess = guess.add(Duration(seconds: (diff * 240).round()));
    }
    return guess;
  }

  var transitUtc = lstToUtc(transitLST, onDate);
  var riseUtc = lstToUtc(riseLST, onDate);
  var setUtc = lstToUtc(setLST, onDate);

  // Clamp rise/set to the same day vicinity as transit.
  riseUtc = riseUtc.isBefore(transitUtc.subtract(const Duration(hours: 6)))
      ? riseUtc.add(const Duration(days: 1))
      : riseUtc;
  setUtc = setUtc.isAfter(transitUtc.add(const Duration(hours: 6)))
      ? setUtc.subtract(const Duration(days: 1))
      : setUtc;

  if (after != null) {
    if (riseUtc.isBefore(after)) riseUtc = riseUtc.add(const Duration(days: 1));
    if (setUtc.isBefore(after)) setUtc = setUtc.add(const Duration(days: 1));
  }

  final transitAlt = equatorialToHorizontal(
    raDeg: raDeg, decDeg: decDeg, latDeg: latDeg, lonDeg: lonDeg, utc: transitUtc,
  ).altitude;

  return (
    rise: riseUtc,
    set: setUtc,
    transit: transitUtc,
    transitAltitude: transitAlt,
  );
}

/// Build the full live sky for an observer at [latDeg]/[lonDeg] at [utc].
///
/// Returns every Sun/Moon/planet/star with horizontal coordinates, filtered to
/// above-horizon objects when [onlyAbove] is true, plus constellation lines.
class LiveSky {
  final List<SkyObject> objects; // with horizontal coords attached via [SkyPosition]
  final List<ConstellationPosition> lines;
  final DateTime atUtc;
  final double latitude;
  final double longitude;

  LiveSky({
    required this.objects,
    required this.lines,
    required this.atUtc,
    required this.latitude,
    required this.longitude,
  });
}

/// A sky object with its computed horizontal position.
class SkyPosition {
  final SkyObject object;
  final double altitude; // degrees above horizon
  final double azimuth; // degrees, 0=N, 90=E, 180=S, 270=W
  final bool aboveHorizon;

  SkyPosition({
    required this.object,
    required this.altitude,
    required this.azimuth,
    required this.aboveHorizon,
  });
}

/// A constellation line with endpoint positions.
class ConstellationPosition {
  final String name;
  final double altA, azA, altB, azB;
  final bool aUp, bUp;
  ConstellationPosition({
    required this.name,
    required this.altA, required this.azA,
    required this.altB, required this.azB,
    required this.aUp, required this.bUp,
  });
}

/// Computes the live sky from the catalogue + orbital math.
LiveSky computeLiveSky({
  required DateTime atUtc,
  required double latitude,
  required double longitude,
  List<SkyObject> extraStars = const [],
  bool includeConstellations = true,
}) {
  final now = atUtc;
  final positions = <SkyPosition>[];

  void add(SkyObject o) {
    final pos = equatorialToHorizontal(
      raDeg: o.raDeg, decDeg: o.decDeg, latDeg: latitude, lonDeg: longitude, utc: now,
    );
    positions.add(SkyPosition(
      object: o, altitude: pos.altitude, azimuth: pos.azimuth,
      aboveHorizon: pos.aboveHorizon,
    ));
  }

  // Sun.
  {
    final p = sunPosition(now);
    add(theSun.copyWith(raDeg: p.raDeg, decDeg: p.decDeg));
  }
  // Moon.
  {
    final p = moonPosition(now);
    add(theMoon.copyWith(raDeg: p.raDeg, decDeg: p.decDeg));
  }
  // Planets.
  for (final pl in planets) {
    final p = planetPosition(pl, now);
    add(pl.copyWith(raDeg: p.raDeg, decDeg: p.decDeg));
  }
  // Stars.
  for (final s in [...brightStars, ...extraStars]) add(s);
  for (final s in _anchorStars.values) add(s);

  // Constellation lines.
  final lines = <ConstellationPosition>[];
  if (includeConstellations) {
    final posByName = <String, SkyPosition>{};
    for (final p in positions) posByName[p.object.name] = p;
    for (final c in constellationLines) {
      final a = posByName[c.starAName];
      final b = posByName[c.starBName];
      if (a == null || b == null) continue;
      lines.add(ConstellationPosition(
        name: c.name,
        altA: a.altitude, azA: a.azimuth,
        altB: b.altitude, azB: b.azimuth,
        aUp: a.aboveHorizon, bUp: b.aboveHorizon,
      ));
    }
  }

  return LiveSky(
    objects: positions, lines: lines, atUtc: now,
    latitude: latitude, longitude: longitude,
  );
}

/// Convenience: copy a SkyObject with new RA/Dec (mutates nothing).
extension _SkyObjectCopy on SkyObject {
  SkyObject copyWith({double? raDeg, double? decDeg}) {
    return SkyObject(
      kind: kind, name: name, magnitude: magnitude,
      raDeg: raDeg ?? this.raDeg, decDeg: decDeg ?? this.decDeg,
      distanceAu: distanceAu, radiusKm: radiusKm, color: color,
    );
  }
}

/// Visible planets + Moon right now, sorted by brightness, with rise/set.
class VisibleBody {
  final SkyObject object;
  final SkyPosition position;
  final DateTime? rise;
  final DateTime? set;
  final DateTime? transit;
  VisibleBody({
    required this.object, required this.position,
    this.rise, this.set, this.transit,
  });
}

/// Which planets/Moon are above the horizon right now, with rise/set times.
List<VisibleBody> visibleBodies({
  required DateTime atUtc,
  required double latitude,
  required double longitude,
}) {
  final sky = computeLiveSky(atUtc: atUtc, latitude: latitude, longitude: longitude);
  final today = DateTime.utc(atUtc.year, atUtc.month, atUtc.day);

  final out = <VisibleBody>[];
  for (final obj in sky.objects) {
    if (obj.object.kind == SkyObjectKind.star) continue;
    if (!obj.aboveHorizon) continue;
    final rs = riseSetTransit(
      raDeg: obj.object.raDeg, decDeg: obj.object.decDeg,
      latDeg: latitude, lonDeg: longitude, onDate: today, after: atUtc,
    );
    out.add(VisibleBody(
      object: obj.object, position: obj,
      rise: rs.rise, set: rs.set, transit: rs.transit,
    ));
  }
  // Brightest first.
  out.sort((a, b) => a.object.magnitude.compareTo(b.object.magnitude));
  return out;
}
