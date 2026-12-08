# Installing Cirra on your phone

The APK is built on GitHub's servers by the workflow in
`.github/workflows/build-apk.yml`. You do not need Android Studio, a keystore, or
a Mac. You need a phone and a browser.

There are two places to get the file. Both give you the same `app-release.apk`.

---

## Option A — the Releases page (recommended)

This is the permanent link and the easiest one to send to yourself.

1. Open:

   **https://github.com/kennyorlando65-prog/cirra/releases**

2. The newest release is at the top, named something like **Cirra v1.0.4**.
3. Under **Assets**, tap **`app-release.apk`**. It is about 20 MB.
4. The phone will warn you that this type of file can harm your device. That is
   Android's standard warning for any app that did not come from the Play Store —
   tap **Download anyway**.

If no release is listed yet, the build has not finished. Open the **Actions** tab
instead and use Option B, or wait a minute and refresh.

---

## Option B — the Actions tab

Use this if you want the APK from a specific build run, or the release step
failed.

1. Open:

   **https://github.com/kennyorlando65-prog/cirra/actions**

2. Tap the newest run with a green tick, named **Build APK**.
3. Scroll to the bottom, to the **Artifacts** box.
4. Tap **`cirra-apk`** to download a `.zip`. (You must be signed in to GitHub to
   download a workflow artifact — this is a GitHub rule, not a Cirra one.)
5. On the phone, open the downloaded zip with your file manager and extract
   `app-release.apk` from inside it.

Artifacts are kept for 90 days. Releases are kept indefinitely.

---

## Installing the APK

1. Open the downloaded `app-release.apk` — from your notification shade, or from
   **Files → Downloads**.
2. Android will say **"For your security, your phone is not allowed to install
   unknown apps from this source."** Tap **Settings** on that prompt.
3. Turn on **Allow from this source** (the exact wording varies: *Install unknown
   apps*, *Allow installation of apps from unknown sources*). This is per-app, so
   you are only granting it to your browser or file manager, and only for this.
4. Go back and tap the APK again. Tap **Install**.
5. If Play Protect offers to scan the app, you can let it, or tap **Install
   anyway**. Cirra is debug-signed, so Play Protect may not recognise the
   signature — that is expected and it is not a sign of tampering.
6. Open **Cirra** from your app drawer.

On first launch it will ask for location. Tap **Allow** to get weather where you
are, or decline and search for a city instead — everything still works.

---

## Reinstalling or updating

Install the newer APK over the old one; you do not need to uninstall first, and
your saved city and unit preference are kept.

If Android refuses to install an update, uninstall the old version and install
again. That happens when two builds were signed with different debug keys, which
can occur on different machines — it is not a problem with the app.

---

## Why is it debug-signed?

A real Google Play upload needs a private keystore that you generate and guard.
For sideloading onto your own phone that ceremony buys nothing, so the release
build is signed with the standard Flutter debug key. It installs on any Android
phone with no setup on your side.

The trade-off: **this build cannot go on Google Play.** Store uploads need a
proper upload key, and an app signed with a debug key can never be updated
through Play later. If you want to publish, generate a real keystore, add it to
the repo's Actions secrets, and add a `signingConfigs` block — the README covers
the build side.

---

## Troubleshooting

**"App not installed" / "Package appears to be invalid"**
The download was truncated. Download it again, or grab it from the Actions
artifact zip rather than a direct link. Check the file is roughly 20 MB.

**"There was a problem parsing the package"**
Usually a partial download, same fix. Occasionally an Android version older than
the app's `minSdk` — Cirra targets Android 6.0 and up.

**The app opens to a blue screen and nothing else**
Grant it internet access. If you are behind a captive-portal Wi-Fi (a hotel, an
airport) the first request fails and the app has nothing cached yet. Turn on
mobile data briefly, or search for a city once online.

**It says "offline · showing saved"**
That is the offline chip working as designed: the last forecast is still on
screen, the request is retrying. It clears on the next successful fetch.

**Weather is for the wrong city**
Tap the location name at the top of the home screen, or go to **Settings →
Location** and search for your city.
