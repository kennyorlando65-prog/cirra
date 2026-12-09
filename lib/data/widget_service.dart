import 'package:home_widget/home_widget.dart';

import '../models/weather.dart';
import '../util/wmo.dart';

/// Pushes the current conditions to the Android home-screen widget.
///
/// The widget reads these values from shared storage, so it keeps showing the
/// last known weather even with no network — which is the point of a widget.
class WidgetService {
  /// Fully-qualified provider class name. The plugin looks for
  /// [qualifiedAndroidName] first, which avoids any ambiguity about the
  /// package prefix.
  static const _androidProvider = 'com.cirra.cirra.CirraWidgetProvider';
  static const _iosName = 'CirraWidget';

  /// Writes the bundle to the widget's storage and asks it to redraw.
  static Future<void> update(WeatherBundle bundle) async {
    try {
      final today = bundle.today;
      await HomeWidget.saveWidgetData<String>('place', bundle.placeName);
      await HomeWidget.saveWidgetData<String>(
        'temp',
        '${bundle.current.temperature.round()}\u00b0',
      );
      await HomeWidget.saveWidgetData<String>(
        'condition',
        Wmo.label(bundle.current.weatherCode),
      );
      await HomeWidget.saveWidgetData<String>(
        'high',
        '${today.tempMax.round()}\u00b0',
      );
      await HomeWidget.saveWidgetData<String>(
        'low',
        '${today.tempMin.round()}\u00b0',
      );
      await HomeWidget.saveWidgetData<String>(
        'code',
        '${bundle.current.weatherCode}',
      );
      await HomeWidget.saveWidgetData<String>(
        'updated',
        bundle.fetchedAt.toIso8601String(),
      );
      await HomeWidget.updateWidget(
        qualifiedAndroidName: _androidProvider,
        iOSName: _iosName,
      );
    } catch (_) {
      // A widget failure must never break the app.
    }
  }
}
