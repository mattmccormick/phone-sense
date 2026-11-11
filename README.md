# Phone Sense

SPDX-License-Identifier: GPL-3.0-or-later

A local-processing Android app that measures daily screen time per app, lets you
exclude apps that are not distractions, sets a weekly goal, and tells you each
morning how much time you have left. No account, no server, no INTERNET
permission. Phone Sense processes its data on the phone. Android may back up the
app's database and settings to the configured backup account or transfer them
to another device, depending on Android backup settings. Data can also be exported.

Read the [privacy policy](https://github.com/mattmccormick/phone-sense/blob/main/PRIVACY.md)
for details about local data storage and permissions.

The plan is at `~/notes/20-29 Projects/Screen Budget/Plan.md`.

## Today widget

Long-press an empty area of your Android home screen, choose **Widgets**, then
**Phone Sense → Today’s budget**. Open the app first to grant usage access and
set a weekly goal. The widget shows counted minutes, the adjusted daily allowance,
and minutes remaining or over budget. Selected app exclusions apply.

The widget starts at 2 × 1 cells and can shrink to 1 × 1 where the launcher allows.
Wide layouts emphasize minutes left (or over); narrow layouts show usage versus
allowance. Over-budget progress turns red. Tap anywhere to open the Home tab.
It refreshes when you leave the app and requests background updates every
15 minutes while installed. Android may delay background updates, so the widget
is a periodic snapshot rather than a live counter.

## Chart widget

Choose **Phone Sense → Six-week chart** in the home-screen widget picker. It shows
the Home tab’s counted daily usage, weekly goals and weekly averages with the
same app exclusions. The outlined bar marks today; the open average endpoint
marks this week’s average so far. Missing days remain empty.

It starts at 4 × 3 cells and can resize down to 3 × 2 where the launcher allows.
Tap to open Home. Both widgets share the same refresh schedule described above.

## Development

Install [just](https://just.systems/man/en/packages.html), JDK 17, and the Android
SDK (platform 37, build-tools 36.0.0, platform-tools, and NDK 28.2.13676358).
Gradle-backed `just` commands use `JAVA_HOME` when it points to JDK 17; otherwise
they look for JDK 17 in standard Linux and macOS installation locations. If it
cannot be found, install JDK 17 or set `JAVA_HOME` to its installation directory.
`ANDROID_HOME` defaults to `~/Android/Sdk`; set it if your SDK is elsewhere.

Run `just --list` to see the available commands:

- `just build` builds the release APK (also the default for `just`). It is
  unsigned unless release signing is configured as described below.
- `just release` asks for the new version and the changelog, runs the release
  checks, then commits, tags, and pushes. See
  [Prepare each release](docs/releasing.md#prepare-each-release).
- `just tag` creates an annotated release tag (`v<versionName>`) from
  `app/build.gradle.kts` and pushes it to `origin`. It requires a clean working tree.
- `just debug` builds the debug APK.
- `just test` runs the unit tests.
- `just emulator` builds the current checkout, launches the `Pixel_10a` virtual
  device, installs that build after Android boots, and opens the app. Pass another
  device name with `just emulator DEVICE_NAME`.
- `just wait-for-android` waits for a connected physical device to finish booting.
- `just install` builds and installs the debug APK on a connected physical device, then
  opens the app. An attached emulator does not affect this command.
- `just launch` opens the installed app on a connected physical device.
- `just permissions` builds the debug APK and checks for permissions outside
  the app's own package.
- `just clean` removes build outputs.

Gradle remains the build system. The version-controlled
`gradle/gradle-daemon-jvm.properties` selects JDK 17 for the Gradle daemon,
including when running `./gradlew` directly. Install JDK 17 locally; automatic
downloads are not configured.

See [the release checklist](docs/releasing.md) for Google Play and F-Droid publication.

### Release signing

Create the release keystore once and keep it and its passwords private:

```sh
keytool -genkeypair -v -keystore release.jks -alias upload -keyalg RSA \
  -keysize 4096 -validity 10000
```

Create a gitignored `keystore.properties` in the repository root:

```properties
storeFile=release.jks
storePassword=your-keystore-password
keyAlias=upload
keyPassword=your-key-password
```

`./gradlew assembleRelease` then signs the APK with that key. CI can provide the
same values through `KEYSTORE_PATH`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, and
`KEY_PASSWORD`; environment variables fill in any values absent from the
properties file. With neither source configured, the release build succeeds and
clearly reports that its APK is unsigned, as required for F-Droid builds.

### Android Studio

Android Studio versions that support Gradle daemon JVM criteria use the same
Java 17 setting when importing the project. New worktrees inherit this setting
once their branch contains `gradle/gradle-daemon-jvm.properties`.

- **Run the full app without a phone:** Create a virtual Android device in Android Studio’s **Device Manager**, select it, and click **Run**. This installs into the emulator; usage data comes from that virtual device, not your phone or computer. [Android Emulator](<https://developer.android.com/studio/run/emulator>)

#### Clear emulator app storage

To reset saved navigation state and all Phone Sense data, open the emulator's
**Settings → Apps → Phone Sense → Storage & cache → Clear storage**. This also
removes stored goals and settings and causes onboarding to appear again.

The equivalent Android Debug Bridge command is:

```sh
adb shell pm clear ca.mattmccormick.phone_sense
```

#### Post the summary notifications on demand

Debug builds carry a receiver that posts either summary notification immediately,
so its appearance can be checked without waiting for the scheduled collection. Each
command forgets that the notification was already posted for the day or the week,
then runs the same code the collection worker runs.

The daily budget notification:

```sh
adb shell am broadcast -n ca.mattmccormick.phone_sense/.DebugNotificationReceiver \
  -a ca.mattmccormick.phone_sense.debug.POST_DAILY_NOTIFICATION
```

The weekly summary notification:

```sh
adb shell am broadcast -n ca.mattmccormick.phone_sense/.DebugNotificationReceiver \
  -a ca.mattmccormick.phone_sense.debug.POST_WEEKLY_NOTIFICATION
```

Both notifications report on the stored data, so the weekly summary says how many
days are missing until a full week has been collected. Either weekly summary,
the full one and the one that reports missing days, carries the chart when
expanded, so the chart can be checked before a week of data exists. The receiver is declared in
the debug manifest only and is absent from the release APK.
