import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../atmosphere/atmosphere.dart';
import '../models/weather.dart';
import '../state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/headline.dart';
import '../widgets/dock.dart';
import '../widgets/scrubber.dart';
import '../sky/sky_sheet.dart';
import 'city_search.dart';
import 'settings_screen.dart';
import 'sheets.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _skyKey = GlobalKey();

  // Scrubber: 0..24 hours ahead of now.
  double _scrubHours = 0;
  late final AnimationController _scrubCtrl;
  Animation<double>? _scrubAnim;

  /// The single listener currently attached to [_scrubCtrl].
  ///
  /// Every release used to attach a fresh listener and never remove the old
  /// one, so dragging repeatedly piled up callbacks that each called
  /// setState — extra rebuilds and growing memory pressure. We now keep a
  /// handle to the one active listener and detach it before attaching another.
  VoidCallback? _scrubListener;

  // Sheet.
  int? _sheetIndex;
  late final AnimationController _sheetCtrl;
  late final PageController _pageCtrl;
  ui.Image? _frosted;
  double _dragOffset = 0;

  // Temperature count-up on first load.
  late final AnimationController _tempCtrl;
  bool _countUpStarted = false;

  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _scrubCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _sheetCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _pageCtrl = PageController();
    _tempCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    widget.state.weather.addListener(_onWeather);
    widget.state.addListener(_onWeather);

    // Kick off the load: cache first, then network.
    widget.state.weather.start(place: widget.state.place);

    // Keep "updated Xm ago" honest without a rebuild storm.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the background: re-check GPS and refresh if the data
    // has gone stale, so a traveller does not keep seeing the city they left.
    if (state == AppLifecycleState.resumed) {
      widget.state.onResume();
    }
  }

  void _onWeather() {
    if (!mounted) return;
    final b = widget.state.weather.bundle;
    if (b != null && !_countUpStarted) {
      _countUpStarted = true;
      _tempCtrl.forward(from: 0);
    }
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    widget.state.weather.removeListener(_onWeather);
    widget.state.removeListener(_onWeather);
    // Detach the scrubber listener before the controller goes away.
    if (_scrubListener != null) {
      _scrubCtrl.removeListener(_scrubListener!);
      _scrubListener = null;
    }
    _scrubCtrl.dispose();
    _sheetCtrl.dispose();
    _pageCtrl.dispose();
    _tempCtrl.dispose();
    _frosted?.dispose();
    super.dispose();
  }

  // ---- scrubber ---------------------------------------------------------

  void _onScrub(double hours) {
    setState(() => _scrubHours = hours.clamp(0.0, 24.0));
  }

  void _releaseScrub() {
    // Drop the previous listener first: only one may ever be attached.
    if (_scrubListener != null) {
      _scrubCtrl.removeListener(_scrubListener!);
      _scrubListener = null;
    }

    // Ease back to now.
    final from = _scrubHours;
    _scrubAnim = Tween<double>(begin: from, end: 0).animate(
      CurvedAnimation(parent: _scrubCtrl, curve: Curves.easeOutCubic),
    );

    void listener() {
      if (!mounted) return;
      setState(() => _scrubHours = _scrubAnim?.value ?? 0);
    }

    _scrubListener = listener;
    _scrubCtrl.addListener(listener);

    _scrubCtrl.forward(from: 0).whenComplete(() {
      // The animation is done: detach so nothing lingers between drags.
      if (_scrubListener != null) {
        _scrubCtrl.removeListener(_scrubListener!);
        _scrubListener = null;
      }
      if (mounted) setState(() => _scrubHours = 0);
    });
  }

  // ---- sheet ------------------------------------------------------------

  Future<void> _openSheet(int index) async {
    if (_sheetIndex == index) {
      _closeSheet();
      return;
    }
    if (_sheetIndex != null) {
      // Already open (or mid-close): bring the sheet back forward and slide
      // the content sideways.
      setState(() {
        _sheetIndex = index;
        _dragOffset = 0;
      });
      if (_sheetCtrl.status != AnimationStatus.completed &&
          _sheetCtrl.status != AnimationStatus.forward) {
        _sheetCtrl.forward();
      }
      if (_pageCtrl.hasClients) {
        _pageCtrl.animateToPage(
          index,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }

    setState(() {
      _sheetIndex = index;
      _dragOffset = 0;
    });
    _sheetCtrl.forward(from: 0);

    // The PageView is not mounted yet on the first open, so jumpToPage would
    // throw ("PageController has no clients"). Jump once the frame that builds
    // it has been laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageCtrl.hasClients) return;
      _pageCtrl.jumpToPage(index);
    });

    // Snapshot the sky once and blur it once — no live blur per frame.
    final img = await _captureFrosted();
    if (mounted && _sheetIndex != null) {
      setState(() {
        _frosted?.dispose();
        _frosted = img;
      });
    } else {
      img?.dispose();
    }
  }

  void _closeSheet() {
    _sheetCtrl.reverse().whenComplete(() {
      if (!mounted || _sheetCtrl.status != AnimationStatus.dismissed) return;
      setState(() {
        _sheetIndex = null;
        _dragOffset = 0;
      });
      _frosted?.dispose();
      _frosted = null;
    });
  }

  /// Captures the atmosphere and pre-blurs it into a static texture.
  Future<ui.Image?> _captureFrosted() async {
    try {
      final boundary =
          _skyKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final raw = await boundary.toImage(pixelRatio: 0.55);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImage(
        raw,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      );
      final pic = recorder.endRecording();
      final blurred = await pic.toImage(raw.width, raw.height);
      pic.dispose();
      raw.dispose();
      return blurred;
    } catch (_) {
      return null;
    }
  }

  // ---- build ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bundle = widget.state.weather.bundle;
    final nowUtc = DateTime.now().toUtc();
    final previewUtc =
        nowUtc.add(Duration(minutes: (_scrubHours * 60).round()));

    // Without any data yet, show a calm placeholder sky — never a spinner.
    if (bundle == null) {
      return _buildEmpty();
    }

    final harmattan = HarmattanDetector.detect(
      bundle: bundle,
      atUtc: previewUtc,
    );
    final atm = AtmosphereEngine.resolve(
      bundle: bundle,
      atUtc: previewUtc,
      harmattan: harmattan,
    );
    final headline = HeadlineBuilder.build(
      bundle: bundle,
      fahrenheit: widget.state.fahrenheit,
      harmattan: harmattan,
    );

    final hour = bundle.hourAt(previewUtc);
    final tempC = _scrubHours < 0.15
        ? bundle.current.temperature
        : (hour?.temperature ?? bundle.current.temperature);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The atmosphere never goes away.
          Positioned.fill(
            child: RepaintBoundary(
              key: _skyKey,
              child: AtmosphereView(state: atm),
            ),
          ),

          // Content. The text block is flexible so a long headline shrinks
          // instead of pushing the dock off the bottom of the screen.
          //
          // Wrapped in a scroll view so pull-to-refresh works, but the child
          // is pinned to the viewport height so the existing Spacer-based
          // layout is unchanged.
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RefreshIndicator(
                  onRefresh: () => widget.state.refreshNow(),
                  color: CirraTheme.accent,
                  backgroundColor: const Color(0xFF0E1A28),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth,
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                        children: [
                          const Spacer(flex: 3),
                          _buildTemperature(tempC),
                          const SizedBox(height: 6),
                          Scrubber(
                            hours: _scrubHours,
                            onChanged: _onScrub,
                            onRelease: _releaseScrub,
                            label: _scrubHours < 0.15
                                ? 'now'
                                : timeLabel(bundle.local(previewUtc)),
                          ),
                          const SizedBox(height: 26),
                          Flexible(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 34),
                              child: Text(
                                headline.text,
                                textAlign: TextAlign.center,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: CirraTheme.headlineStyle,
                              ),
                            ),
                          ),
                          // Harmattan is a badge under the headline, never a
                          // replacement for it.
                          if (headline.badge != null) ...[
                            const SizedBox(height: 10),
                            _harmattanBadge(headline.badge!),
                          ],
                          const SizedBox(height: 22),
                          _buildPlaceLine(bundle),
                          const Spacer(flex: 4),
                          const SizedBox(height: 96),
                        ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Offline chip — quiet, top of screen.
          if (widget.state.weather.isOffline)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 0,
              right: 0,
              child: Center(child: _offlineChip()),
            ),

          // Sheet overlay. Drawn before the dock so the dock stays on top and
          // remains tappable while a sheet is open.
          if (_sheetIndex != null) _buildSheetOverlay(bundle, harmattan),

          // Dock. Always visible at the bottom edge, above the sheet.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Dock(
                activeIndex: _sheetIndex,
                onTap: _openSheet,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _harmattanBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE8B96A).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE8B96A).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.grain_rounded,
              size: 12, color: Color(0xFFE8B96A)),
          const SizedBox(width: 6),
          Text(
            text,
            style: CirraTheme.metaStyle.copyWith(
              fontSize: 11,
              color: const Color(0xFFE8B96A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemperature(double tempC) {
    return AnimatedBuilder(
      animation: _tempCtrl,
      builder: (context, _) {
        final target = degreesValue(
          tempC,
          fahrenheit: widget.state.fahrenheit,
        );
        final shown = _countUpStarted
            ? (target * Curves.easeOutCubic.transform(_tempCtrl.value)).round()
            : target;
        return Text(
          '$shown°',
          style: CirraTheme.tempStyle,
        );
      },
    );
  }

  Widget _buildPlaceLine(WeatherBundle bundle) {
    return Column(
      children: [
        // Tapping the place opens settings — keeps the home screen empty.
        InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SettingsScreen(state: widget.state),
            ),
          ),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.place_outlined,
                    size: 14, color: CirraTheme.inkSoft),
                const SizedBox(width: 5),
                Text(bundle.placeName, style: CirraTheme.placeStyle),
                const SizedBox(width: 3),
                const Icon(Icons.expand_more_rounded,
                    size: 15, color: CirraTheme.inkFaint),
              ],
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          updatedAgo(bundle.fetchedAt),
          style: CirraTheme.metaStyle,
        ),
      ],
    );
  }

  Widget _offlineChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CirraTheme.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded,
              size: 13, color: CirraTheme.inkSoft),
          const SizedBox(width: 6),
          Text('offline · showing saved', style: CirraTheme.metaStyle),
        ],
      ),
    );
  }

  // Height reserved for the dock (70px bar + 10px bottom padding).
  static const double _dockHeight = 80;

  Widget _buildSheetOverlay(WeatherBundle bundle, HarmattanVerdict harmattan) {
    final screenH = MediaQuery.sizeOf(context).height;

    // Leave room for the dock and the status bar on short screens.
    //
    // This used to be `(screenH * 0.62).clamp(320.0, screenH - 120 - _dockHeight)`,
    // which throws whenever the window is shorter than 520dp (split-screen,
    // landscape, small phones) because the lower bound ended up above the
    // upper one. Clamp can never be given min > max, so the ceiling is floored
    // at zero and the floor is derived from it.
    final ceiling = math.max(0.0, screenH - 120 - _dockHeight);
    final sheetH = math.min(math.max(screenH * 0.62, 0.0), ceiling);

    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _sheetCtrl,
        builder: (context, _) {
          final t = _sheetCtrl.value.clamp(0.0, 1.0);
          final slide = CurvedAnimation(
            parent: _sheetCtrl,
            curve: Curves.easeOutBack,
          ).value;
          final contentT = const Interval(0.42, 1.0, curve: Curves.easeOut)
              .transform(t)
              .clamp(0.0, 1.0);

          return Stack(
            children: [
              // Static frosted snapshot of the sky, blurred once.
              if (_frosted != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.78 * t,
                      child: RawImage(
                        image: _frosted,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),

              // Dim.
              Positioned.fill(
                child: GestureDetector(
                  onTap: _closeSheet,
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.30 * t),
                  ),
                ),
              ),

              // The sheet.
              Positioned(
                left: 0,
                right: 0,
                // Sit above the dock so the four icons stay visible and
                // tappable while a sheet is open.
                bottom: _dockHeight,
                child: Transform.translate(
                  offset: Offset(0, (1 - slide) * sheetH + _dragOffset),
                  child: GestureDetector(
                    onVerticalDragUpdate: (d) {
                      setState(() {
                        _dragOffset =
                            (_dragOffset + d.delta.dy).clamp(0.0, 400.0);
                      });
                    },
                    onVerticalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (_dragOffset > 90 || v > 500) {
                        _closeSheet();
                      } else {
                        setState(() => _dragOffset = 0);
                      }
                    },
                    child: Container(
                      height: sheetH,
                      decoration: const BoxDecoration(
                        color: Color(0xE60E1A28),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                        border: Border(
                          top: BorderSide(color: CirraTheme.glassBorder),
                        ),
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: CirraTheme.inkGhost,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            child: Opacity(
                              opacity: contentT,
                              child: Transform.translate(
                                offset: Offset(0, (1 - contentT) * 14),
                                child: PageView(
                                  controller: _pageCtrl,
                                  onPageChanged: (i) =>
                                      setState(() => _sheetIndex = i),
                                  children: [
                                    HourlySheet(
                                      bundle: bundle,
                                      fahrenheit: widget.state.fahrenheit,
                                    ),
                                    ForecastSheet(
                                      bundle: bundle,
                                      fahrenheit: widget.state.fahrenheit,
                                    ),
                                    AirSheet(
                                      bundle: bundle,
                                      harmattan: harmattan,
                                    ),
                                    SkySheet(
                                      bundle: bundle,
                                      harmattan: harmattan,
                                    ),
                                    DetailsSheet(
                                      bundle: bundle,
                                      fahrenheit: widget.state.fahrenheit,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmpty() {
    final problem = widget.state.weather.error;
    return Scaffold(
      backgroundColor: CirraTheme.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wb_twilight_rounded,
                    size: 44, color: CirraTheme.inkFaint),
                const SizedBox(height: 20),
                Text(
                  problem ?? 'Finding you…',
                  textAlign: TextAlign.center,
                  style: CirraTheme.headlineStyle.copyWith(
                    color: CirraTheme.inkSoft,
                  ),
                ),
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () async {
                    final place = await showCitySearch(context);
                    if (place != null) {
                      await widget.state.setPlace(place);
                    }
                  },
                  child: const Text('Search for a city'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
