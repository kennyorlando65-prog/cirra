# Cirra

A weather app that is mostly sky.

The home screen has a temperature and one plain sentence. Everything else lives
in a dock at the bottom edge. The background is not a picture — it is built from
the actual forecast: the real sunrise and sunset for your location, the rain
falling at that hour, the dust in the air.

Built in Flutter for Android. No account, no backend, no tracking.

## What it does

**Home screen**

- A full-screen animated atmosphere.
- The temperature, large, counting up once on first load.
- The condition in plain words — *"Warm and sticky. Rain around 4pm."*
- Location and an `updated 2m ago` line.
- A thin scrubber under the temperature: drag it and the whole sky morphs
  through the next 24 hours; let go and it eases back to now.
- Nothing else.

**Dock** — four icons, always visible, no hamburger menu. Tapping one raises a
sheet over the atmosphere; swipe down to dismiss. Tapping a different icon while
the sheet is open slides the content sideways rather than closing and reopening.

| Sheet | Contents |
|---|---|
| Hourly | Next 24 hours, horizontal, with a temperature sparkline |
| Forecast | 7 days, high/low, rain chance, range bars |
| Air | Dust, PM10, PM2.5, visibility, and the harmattan verdict |
| Details | Wind, humidity, UV, pressure, sunrise/sunset, gusts |

**The atmosphere engine** — four layers, all driven by data:

1. **Sky gradient** interpolated from the real sunrise and sunset times, not
   clock hours: dawn gold → midday blue → dusk amber → night navy.
2. **Sun or moon** arcing across the top, position computed from the hour, with
   a soft glow at night and a star field that fades in with clear skies.
3. **Particles** — rain streaks, snow, or dust motes, drawn by a single
   `CustomPainter`, hard-capped at 120. Rain intensity scales with the actual
   mm/h from the forecast.
4. **Light and haze** — warm golden-hour overlay, desaturated grey wash when
   overcast, milky yellow veil for harmattan.

When a sheet rises the sky stays behind it, dimmed and blurred. That blur is a
*snapshot taken once and blurred once* — not a live backdrop filter — so it stays
smooth on mid-range Android.

**Harmattan detection** — the dust wind off the Sahara that shows up in West
Africa from December to February. Five signals are scored: dust, PM10, low
humidity, a dry north-east wind, and the season. Seven or more out of ten gives
*"Harmattan haze. Visibility down — lip balm and a scarf."* Four to six gives
*"Possible harmattan haze"* — the app states it as a possibility rather than a
fact when the signals are borderline.

**Cache and offline** — stale-while-revalidate. The last forecast is shown
instantly on open, including offline; the request fires in the background and
fresh data swaps in when it lands. If the request fails the cache stays and a
quiet offline chip appears. There is no spinner on launch.

## Data

| Source | Used for |
|---|---|
| [Open-Meteo Forecast API](https://open-meteo.com/en/docs) | Current, hourly, 7-day forecast, sunrise/sunset |
| [Open-Meteo Air Quality API](https://open-meteo.com/en/docs/air-quality-api) | Dust, PM10, PM2.5 |
| [Open-Meteo Geocoding API](https://open-meteo.com/en/docs/geocoding-api) | City search fallback |

No API key and no signup for any of them.

Open-Meteo data is licensed **CC BY 4.0**, so attribution is required — it is
shown in **Settings → About Cirra**.

## Building the APK

The APK is built by GitHub Actions, not by hand. Every push to `main`, every
`v*` tag, and every manual run produces an `app-release.apk`.

See **[INSTALL.md](INSTALL.md)** for how to download and install it on a phone.

To build locally instead, with Flutter 3.50.2 or newer:

```bash
flutter pub get
flutter build apk --release
# build/app/outputs/flutter-apk/app-release.apk
```

On your own machine you can also run it straight to a connected phone:

```bash
flutter run
```

### Signing

The release build is **debug-signed** (see `android/app/build.gradle.kts`), which
is what lets it install on any phone without you generating a keystore. That is
fine for sideloading and personal use. It is **not** suitable for Google Play —
Play requires a real upload keystore, and an app signed with debug keys can never
be updated through Play afterwards.

## Project layout

```
lib/
  main.dart                    app entry, portrait lock, transparent system bars
  state.dart                   settings (units, place) + weather controller
  theme.dart                   colours, type scale, glass tokens
  models/weather.dart          typed models; all times held as UTC instants
  data/
    open_meteo.dart            the two APIs + geocoding, and their parsers
    cache.dart                 last-good bundle in SharedPreferences
    repository.dart            stale-while-revalidate controller
    location_service.dart      GPS with a graceful failure story
  atmosphere/atmosphere.dart   the engine: palette, arc, particles, one painter
  screens/
    home_screen.dart           atmosphere, temperature, scrubber, dock, sheet host
    sheets.dart                Hourly, Forecast, Air, Details
    city_search.dart           manual city fallback
    settings_screen.dart       °C/°F, city, About
    about_screen.dart          attribution, privacy, licences
  util/                        WMO codes, plain-words headline, harmattan, format
  widgets/                     dock, scrubber
test/widget_test.dart          formatting, WMO mapping, harmattan scoring, shell
```

## Permissions

| Permission | Why |
|---|---|
| `INTERNET` | Fetching the forecast |
| `ACCESS_COARSE_LOCATION` | Finding your city |
| `ACCESS_FINE_LOCATION` | Same, where the OS offers it |

Location is optional. If it is declined, the app says so and offers city search —
nothing else breaks.

## Privacy

Your coordinates are used for one request to Open-Meteo. They are not stored on
any server, not sent anywhere else, and not shared. There are no accounts, no
analytics and no tracking of any kind. The only thing saved is the last forecast,
stored locally on the phone.

## Licence

App code: MIT.
Weather data: © Open-Meteo contributors, CC BY 4.0.
