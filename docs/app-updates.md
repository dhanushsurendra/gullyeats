# Vendor app updates

## Every release

1. Raise `version` in `ordering/pubspec.yaml`. The number after `+` (the versionCode) must go up every time: `1.0.0+1` → `1.0.1+2`.
2. Build: `flutter build appbundle` for the Play Store, or `flutter build apk --release` for a sideloaded APK.
3. Play Store: upload the `.aab` in Play Console (a staged rollout, for example 10% first, lets you pause a bad release).

Phones get Play updates on their own, usually within a few days. The app also asks Play at startup: an available update downloads in the background and installs at the next app start (never mid-rush). Sideloaded APKs skip this and update only when the new APK is installed by hand.

## Forcing an update

Builds older than `VENDOR_APP_MIN_BUILD` (backend environment, a versionCode, `0` = none) show "Update GullyEats" instead of the app, at startup and whenever the vendor returns to it. Its button opens `VENDOR_APP_STORE_URL` (default: the Play listing). Restart the backend after changing either.

- Only builds that contain this check obey it: the APKs sideloaded before it was added carry on regardless.
- Set it only after the new version is live in Play for everyone, or vendors are sent to an update they can't get yet.
- A failed check (offline, server down) never blocks the app.

## The release key (once, before the first Play upload)

Android installs an update only over an app signed with the same key. Release builds use `ordering/android/key.properties` when it exists, else the debug key of the PC that builds them (the sideloaded APKs so far). Make the key:

```
keytool -genkey -v -keystore C:\Users\<you>\gullyeats-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

and `ordering/android/key.properties` (git ignores both):

```
storePassword=<password>
keyPassword=<password>
keyAlias=upload
storeFile=C:\\Users\\<you>\\gullyeats-upload.jks
```

Back up the `.jks` file and its password somewhere safe: losing them means no more updates for installed apps. In Play Console, enrol in Play App Signing and upload with this key.

## Moving from sideloaded APKs to Play

The Play version is signed with a different key than the sideloaded APKs, so Android won't install it over them: each vendor uninstalls the old app once, installs from Play and logs in again. Until the switch, back up `C:\Users\<you>\.android\debug.keystore` (the key those APKs were signed with), or the next sideloaded update won't install either.
