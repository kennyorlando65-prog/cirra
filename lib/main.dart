import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/update_service.dart';
import 'data/widget_service.dart';
import 'screens/home_screen.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw behind the system bars so the sky reaches every edge of the screen.
  // Without this the navigation bar keeps its own opaque background and shows
  // as a black strip beside the atmosphere.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  ));
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final state = await AppState.boot();

  // Every successful fetch also refreshes the home-screen widget.
  state.weather.onBundleUpdated = (bundle) =>
      WidgetService.update(bundle, fahrenheit: state.fahrenheit);

  runApp(CirraApp(state: state));
}

class CirraApp extends StatefulWidget {
  final AppState state;
  const CirraApp({super.key, required this.state});

  @override
  State<CirraApp> createState() => _CirraAppState();
}

class _CirraAppState extends State<CirraApp> {
  final _updates = UpdateService();
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    // Check for a newer build once the first frame is up, so the dialog has a
    // Navigator to attach to.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  Future<void> _checkForUpdate() async {
    if (_checked) return;
    _checked = true;
    final update = await _updates.check();
    if (update == null || !mounted) return;
    await showUpdateDialog(context, _updates, update);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        return MaterialApp(
          title: 'Cirra',
          debugShowCheckedModeBanner: false,
          theme: CirraTheme.build(),
          home: HomeScreen(state: widget.state),
        );
      },
    );
  }
}
