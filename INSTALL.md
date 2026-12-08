# Installing Cirra on your phone

The APK is built on GitHub's servers by the workflow in
`.github/workflows/build-apk.yml`. You do not need Android Studio, a keystore, or
a Mac. You need a phone and a browser.

---

## The one link

**https://github.com/kennyorlando65-prog/cirra/releases/latest/download/app-release.apk**

That link always points at the newest build. It never changes, so you can
bookmark it or send it to yourself and reuse it forever. It downloads the file
directly — no Releases page, no picking an asset out of a list.

If you prefer the Releases page, it is here:
**https://github.com/kennyorlando65-prog/cirra/releases**

---

## Install steps

1. **Open the link on the phone.** Use the phone's own browser, not a desktop.
   The file lands in `Downloads/` as `app-release.apk`.

2. **Allow installs from that app.** The first time, Android blocks the install
   and offers a settings shortcut. Tap it and enable:

   **Settings → Apps → \<your browser\> → Install unknown apps → Allow from this source**

   On Samsung the path is **Settings → Apps → Special access → Install unknown
   apps**. On Xiaomi/Redmi it is **Settings → Privacy protection → Special
   permissions → Install unknown apps**.

3. **Open the downloaded file** and tap **Install**.

4. **If Play Protect warns you**, tap **More details**, then **Install anyway**.
   Play Protect flags every app it has not seen before. Cirra is not on the Play
   Store, so it will always be flagged. The warning is not a sign of a bad file.

5. **Open Cirra** and allow location when asked. Location is optional — if you
   decline, the app offers a city search instead.

---

## "App not installed" — read this first

If Android says **"App not installed"** or **"package appears to be invalid"**,
the cause is almost always an older Cirra already on the phone.

Builds before **v1.0.24** were signed with a throwaway debug key that GitHub
regenerated on every run. Android will not install an APK over an app signed
with a different key, so those builds could never update each other.

**Fix:** uninstall the old Cirra once.

**Settings → Apps → Cirra → Uninstall**

Then install the new APK. You only have to do this once. Every build from
v1.0.24 onward is signed with the same fixed key, so future versions install
over each other as normal updates.

If Cirra is not listed in Settings → Apps, it was never installed — the earlier
attempt failed. Just install the new file.

### Other things worth checking

- **Delete old copies.** If `Downloads/` holds `app-release (1).apk`,
  `app-release (2).apk` and so on, you may be tapping an old one. Delete them
  all and download fresh from the link above.
- **Android 7.0 or newer is required.** The app's `minSdk` is 24.
- **Check the file size.** A complete APK is roughly 50 MB. If it is a few KB,
  the download was interrupted — download it again.
- **Free up space.** Android needs roughly twice the APK size free to install.

---

## Verifying the download (optional)

Each release page lists the APK's SHA-256. To check a file you already have:

```bash
sha256sum app-release.apk
```

Compare it to the value in the release notes. If they match, the file is intact.

---

## For the repo owner: the signing secrets

The build needs four repository secrets. They are already set. If you ever need
to recreate them:

**Settings → Secrets and variables → Actions → Repository secrets**

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | `base64 -w0 cirra-release.jks` |
| `KEYSTORE_PASSWORD` | the keystore password |
| `KEY_ALIAS` | `cirra` |
| `KEY_PASSWORD` | the key password |

The workflow decodes `KEYSTORE_BASE64` into `android/cirra-release.jks`, writes
`android/key.properties`, and fails the build if the secret is missing. It then
runs `apksigner verify` on the finished APK, so a build signed with the wrong key
can never be published.

**Back up `cirra-release.jks` somewhere safe.** If it is lost, you cannot update
an installed Cirra — you would have to publish under a new application ID, or
have everyone uninstall and reinstall.
