/// WMO weather interpretation codes used by Open-Meteo.
/// https://open-meteo.com/en/docs
class Wmo {
  /// Short label, e.g. "Light rain".
  static String label(int code) {
    switch (code) {
      case 0:
        return 'Clear';
      case 1:
        return 'Mostly clear';
      case 2:
        return 'Partly cloudy';
      case 3:
        return 'Overcast';
      case 45:
        return 'Fog';
      case 48:
        return 'Freezing fog';
      case 51:
        return 'Light drizzle';
      case 53:
        return 'Drizzle';
      case 55:
        return 'Heavy drizzle';
      case 56:
      case 57:
        return 'Freezing drizzle';
      case 61:
        return 'Light rain';
      case 63:
        return 'Rain';
      case 65:
        return 'Heavy rain';
      case 66:
      case 67:
        return 'Freezing rain';
      case 71:
        return 'Light snow';
      case 73:
        return 'Snow';
      case 75:
        return 'Heavy snow';
      case 77:
        return 'Snow grains';
      case 80:
        return 'Light showers';
      case 81:
        return 'Showers';
      case 82:
        return 'Violent showers';
      case 85:
      case 86:
        return 'Snow showers';
      case 95:
        return 'Thunderstorm';
      case 96:
      case 99:
        return 'Thunderstorm with hail';
      default:
        return 'Cloudy';
    }
  }

  static bool isRain(int code) =>
      (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;

  static bool isSnow(int code) =>
      (code >= 71 && code <= 77) || code == 85 || code == 86;

  static bool isFog(int code) => code == 45 || code == 48;

  static bool isOvercast(int code) => code == 3;

  /// 0..1 how heavy the precipitation reads, from the code alone.
  static double severity(int code) {
    if (code == 65 || code == 82 || code >= 95) return 1.0;
    if (code == 63 || code == 81 || code == 55) return 0.7;
    if (code == 61 || code == 80 || code == 53) return 0.45;
    if (code == 51 || code == 56 || code == 57) return 0.25;
    if (isSnow(code)) return 0.6;
    return 0.0;
  }
}
