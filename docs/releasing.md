# Releasing Phone Sense

Release checklist for Google Play and the official F-Droid repository. Checked
against the linked official guidance on 2026-10-07; recheck store requirements
before each submission. This guide does not mean the app has been published.

## Current project state

| Item | Value or location |
| --- | --- |
| Display name | Phone Sense |
| Application identifier | `ca.mattmccormick.phone_sense` — retain this for updates |
| Version | `versionName = "0.1.0"`, `versionCode = 1` in `app/build.gradle.kts` |
| Android support | Minimum 26, target and compile 36 |
| Build environment | Java Development Kit (JDK) 17; Android Software Development Kit (SDK) platform 36 and build-tools 36.0.0 |
| License | GNU General Public License (GPL), version 3 or later; see `LICENSE` |
| Canonical source | `https://github.com/mattmccormick/phone-sense` |
| Issue tracker | `https://github.com/mattmccormick/phone-sense/issues` |
| Store text and artwork | `fastlane/metadata/android/en-US/` |
| Signing configuration | `keystore.properties` or environment variables, consumed by `app/build.gradle.kts` |

An Android Package (APK) installs on a device. An Android App Bundle (AAB) is
uploaded to Google Play, which generates installable packages. F-Droid builds
packages from public source using its own build recipe.

## Preparation evidence

| Area | Evidence and status |
| --- | --- |
| First-install flow | [Onboarding review](onboarding-review/index.html) with real emulator captures; owner review remains. |
| Store listing | Reviewed text in `fastlane/metadata/android/en-US/`, the refreshed [feature graphic](../fastlane/metadata/android/en-US/images/featureGraphic.png), and current [screenshots](../fastlane/metadata/android/en-US/images/phoneScreenshots/); owner review remains. |
| Local candidate | [Unsigned release validation](release-validation.md) records passing tests, build, permission, bundle, and static 16-kilobyte checks. Its lint and Room schema blockers were subsequently fixed; functional and runtime validation still remains. |
| F-Droid | [Readiness audit](fdroid-readiness.md) records source, license, dependency, native-library, and build-tool evidence. The v0.1.1 metadata checks, build-server build, and source/APK scans passed on 2026-10-08; the fdroiddata merge request and publication remain. |
| Google Play | [Declaration worksheet](play-console-worksheet.md) records evidence-backed draft answers and separates owner and console-only decisions. Nothing has been submitted. |

## Before the first release

- [x] Establish a public canonical source repository with its license and issue
  tracker. Verified on 2026-10-07 that the GitHub repository is public and
  unarchived, GitHub recognizes its GPL-3.0 license, and Issues is enabled.
- [ ] Push the reviewed release source and immutable release tag. Public `main`
  was still at `aa5d1b3f0b9592629b38a8f9364ebe952b47afd9` on 2026-10-07 and
  did not yet contain the integrated preparation work.
- [ ] Create the required developer accounts and complete any remaining account
  and contact verification requested by Google Play Console.
- [x] Record the owner's report that Google Android identity verification was
  completed on 2026-10-07. This does not verify app registration, Play Console
  configuration, production access, or testing eligibility.
- [ ] Check application registration under
  [Android developer verification](https://developer.android.com/developer-verification)
  for the distribution channels and countries you intend to support.
- [x] Publish a stable, public privacy-policy page based on `PRIVACY.md` at
  `https://github.com/mattmccormick/phone-sense/blob/main/PRIVACY.md`. The policy
  includes a privacy contact and is available in the app's About screen.
- [x] Reconcile privacy statements with actual backup behavior. Phone Sense
  processes data locally and Android may back up the included database and
  preferences to the configured account or transfer them to another device.
  Onboarding, the privacy policy, README, and store description explain this.
  Before publishing, complete the Play Console Data safety form to match the
  current implementation and third-party code. Review the current
  [Google Play privacy requirements](https://support.google.com/googleplay/android-developer/answer/18258653)
  and [Data safety guidance](https://support.google.com/googleplay/android-developer/answer/10787469).
- [x] Prepare the Play feature graphic, refresh screenshots from the current app,
  and reconcile the descriptions and `changelogs/1.txt` with implemented behavior.
- [ ] Review and approve the onboarding flow, feature graphic, screenshots, store
  descriptions, and initial changelog using the evidence linked above.
- [x] Make `just permissions` fail closed while allowing the app's intentional
  `POST_NOTIFICATIONS` permission and rejecting unexpected permissions, including
  `INTERNET`. The exact unsigned release package passed this gate.
- [ ] Choose signing ownership, create the production keys required by that plan,
  and keep a secure backup of every private key and password.
- [ ] Complete all console-only setup, declarations, legal attestations, testing
  requirements, and any production-access process shown for the account and app.
- [ ] Verify the final signed and store-delivered builds, including the functional
  matrix and runtime 16-kilobyte page support on stable devices.
- [ ] Tag and push the tested release commit, then submit separately to Google Play
  and F-Droid and confirm each published installation.

## Choose signing ownership

Android updates require a compatible signing identity as well as the same
application identifier. Keep a secure backup of private keys and passwords.
Never commit or send them to a store reviewer.

| Distribution | Signing arrangement |
| --- | --- |
| Google Play | Sign the uploaded bundle with an upload key; Play App Signing signs the packages delivered to users. |
| Standard F-Droid | F-Droid builds from source and signs with its own app key. No developer private key is provided. |
| F-Droid reproducible build | F-Droid verifies its build against a published developer-signed package and can distribute that signing identity. |

The simplest operational choice is Play App Signing plus standard F-Droid
signing. Those installs normally cannot update each other. Explain to users that
switching channels requires exporting data, uninstalling, reinstalling, and
importing the backup. The same issue applies when moving from the current debug
installation to a release signed by a different key.

If seamless channel switching is a requirement, design and test it before launch.
Use a developer-controlled app-signing key enrolled in Play and a compatible
F-Droid reproducible-build workflow. A Play **upload key** alone is not the
identity used for installed Play packages; matching it does not solve this.
Matching certificates also does not prove reproducibility or validate split
package compatibility. Verify the actual delivered artifacts.
See [Android app signing](https://developer.android.com/studio/publish/app-signing)
and [F-Droid reproducible builds](https://f-droid.org/docs/Reproducible_Builds/).

## Configure local release signing

If a release key already exists, use it rather than creating a replacement.
Otherwise, from the project root, create a keystore interactively:

```sh
keytool -genkeypair -v -keystore release.jks -storetype PKCS12 \
  -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

Create `keystore.properties` in the project root:

```properties
storeFile=release.jks
storePassword=YOUR_KEYSTORE_PASSWORD
keyAlias=upload
keyPassword=YOUR_KEYSTORE_PASSWORD
```

Use the same password for both properties with the keystore format above. Protect
both files; `.gitignore` already excludes `*.jks`, `*.keystore`, and
`keystore.properties`. A file under `.gitignore` still needs a secure backup.
The alias `upload` is only a label; the key's role depends on the signing plan.

Automated builds can instead supply `KEYSTORE_PATH`, `KEYSTORE_PASSWORD`,
`KEY_ALIAS`, and `KEY_PASSWORD` through a secret store. Properties take precedence
over environment variables. Partial signing configuration fails the build;
with no configuration, release packages are unsigned.

## Prepare each release

`just release` does steps 1, 2, 3, and 7. It shows the current version and asks
for a patch, minor, or major increase, or for an exact version. It opens your
editor for the changelog, then runs the checks. It then commits, pushes `main`,
and pushes the tag. If a check fails, it restores the version files and keeps
the changelog draft. Steps 4 to 6 stay manual.

1. Update `versionName` and increase `versionCode` in `app/build.gradle.kts`.
   Every newly uploaded Play build needs an unused, higher code; keep codes
   increasing across channels. Confirm availability before using the initial
   code `1`.
2. Add `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt` with at most
   500 characters. Review title, short description, full description, and privacy
   wording. For F-Droid, keep the short description under 80 characters and remove
   its current trailing period.
3. Run checks from the project root with JDK 17 and the Android SDK installed:

   ```sh
   just test
   just build
   just permissions app/build/outputs/apk/release/app-release-unsigned.apk
   ./gradlew lintRelease bundleRelease
   ```

   `just` selects JDK 17 automatically. For direct `./gradlew` commands, ensure
   JDK 17 is installed and discoverable; set `JAVA_HOME` if necessary.
   `just permissions` checks the debug package when no path is supplied. Passing
   the release path checks that exact package and fails if inspection fails or its
   merged manifest contains a permission outside the release allowlist.
4. Inspect the release package's identifier, version, and signature:

   ```sh
   "$ANDROID_HOME/build-tools/36.0.0/aapt2" dump badging app/build/outputs/apk/release/app-release.apk
   "$ANDROID_HOME/build-tools/36.0.0/apksigner" verify --verbose --print-certs app/build/outputs/apk/release/app-release.apk
   ```

   Set `ANDROID_HOME` to the local SDK directory first. These commands assume a
   signed build. Without signing, the filename is `app-release-unsigned.apk` and
   signature verification should fail. `just install` always installs the debug
   build, so it does **not** validate a release package.
5. Test a fresh release install and an upgrade from the previous release on a
   separate test device or emulator. Check usage permission onboarding, notification
   permission denial, goals, exclusions, collection, reminders, widgets, export,
   import, light/dark mode, and retained data. Do not uninstall a personal install
   just to work around a signature mismatch without exporting its data first.
6. Check Play's current [target Android requirements](https://support.google.com/googleplay/android-developer/answer/11926878).
   The project currently targets application programming interface (API) level 36.
   Validate [16-kilobyte memory page support](https://developer.android.com/guide/practices/page-sizes)
   on an appropriate emulator: dependencies include native libraries, so a Kotlin
   app is not automatically exempt. Check Play's report for the uploaded bundle.
7. Check `git status`. If release preparation changed tracked files, stage those
   changes and commit with `git commit --signoff`. If the working tree is clean,
   skip the commit; an empty commit is not needed. From the release branch, with
   the tested commit checked out, create an annotated tag and push the branch
   and that specific tag:

   ```sh
   git tag -a v0.1.0 -m 'Phone Sense 0.1.0'
   git push origin HEAD
   git push origin tag v0.1.0
   ```

   Replace `v0.1.0` and the message with the release version, and use the canonical
   repository's remote name if it is not `origin`. If the local tag already exists
   and points to the tested commit, skip its creation and push it. Pushing the
   branch alone does not normally push tags. Never move or force-update a published
   release tag.

   Archive artifacts, their checksums, build-tool versions, and signing certificate
   fingerprints. Keep private credentials out of public release attachments.

## Google Play submission

1. Create the Phone Sense app in Play Console with the correct language, app
   category, free/paid choice, and support contact. Use the existing application
   identifier when uploading the first bundle.
2. Complete the store listing using the files under
   `fastlane/metadata/android/en-US/`. The repository stores metadata only; no
   automated store-upload workflow is configured. Supply a 512 × 512 icon, a
   1024 × 500 feature graphic, and at least two actual app screenshots. Check
   image formats and other limits against [Play preview asset requirements](https://support.google.com/googleplay/android-developer/answer/9866151).
   The prepared set contains five 1080 × 1920 portrait screenshots, including
   `04-widgets-light.png` and `05-widgets-dark.png`. Both widget images were
   captured on 2026-10-08 from the current debug build on the Pixel 10a emulator,
   showing Today’s budget and the six-week chart on the launcher home screen.
   This meets the four-image minimum and 9:16 resolution guidance for
   screenshot-based recommendations; promotion itself is not guaranteed.
3. Complete App content declarations: privacy-policy link, ads, app access,
   target audience, content rating, Data safety, and any applicable permission
   declarations. Explain the usage-access setup for reviewers; there is no login.
   Assess the final build against [Data safety definitions](https://support.google.com/googleplay/android-developer/answer/10787469).
   On-device processing alone is not off-device collection, but review backup,
   user-directed exports, and all dependencies before submitting answers.
4. Enroll in Play App Signing according to the chosen signing plan. Build with
   the configured upload key and upload
   `app/build/outputs/bundle/release/app-release.aab` to internal testing. Resolve
   bundle, signing, policy, and pre-launch report issues. Install through Play's
   test link to exercise the Play-delivered package.
5. If the account requires closed testing, complete it before applying for
   production access. For personal accounts created after November 13, 2023,
   the documented requirement is at least 12 testers continuously opted in for
   14 days. Internal testing does not replace this. Follow the
   [testing and production-access process](https://support.google.com/googleplay/android-developer/answer/14151465)
   and document feedback and fixes.
6. Choose distribution countries, add release notes, complete the production
   release, and submit for review. Once approved, publish according to the
   console's publishing controls. For updates, consider a staged rollout and
   monitor crashes, reviews, and data-migration reports.

## F-Droid submission

F-Droid's [quick-start guide](https://f-droid.org/docs/Submitting_to_F-Droid_Quick_Start_Guide/)
has two repositories in play. The app repository owns the release source, version
tag, and user-facing Fastlane metadata. The submission itself is a new build recipe
in the separate `fdroiddata` repository at
`metadata/ca.mattmccormick.phone_sense.yml`. Adding a file under this app
repository's `metadata/` directory does not submit it to F-Droid; copy it into the
`fdroiddata` fork and open a merge request there.

1. Check the [inclusion policy](https://f-droid.org/docs/Inclusion_Policy/),
   licenses, source availability, and release instructions. Confirm that the
   release tag is public and points to the exact immutable commit in the recipe:

   ```sh
   git ls-remote https://github.com/mattmccormick/phone-sense.git \
     refs/tags/v0.1.1 'refs/tags/v0.1.1^{}'
   ```

   For an annotated tag, compare the peeled `^{}` commit with the recipe's
   `Builds.commit`. On 2026-10-08, `v0.1.1` resolved to
   `1a5c4a7350399864ef20f19c8ae700c150bf003d`.

2. Create a fork of `fdroiddata` in GitLab, then clone it and start a branch from
   its `master` branch. Replace `YOUR_GITLAB_USERNAME` if you use the SSH URL:

   ```sh
   git clone git@gitlab.com:YOUR_GITLAB_USERNAME/fdroiddata.git \
     "$HOME/projects/fdroiddata"
   cd "$HOME/projects/fdroiddata"
   git switch -c new-app-phone-sense origin/master
   cp "$HOME/projects/screen-budget/metadata/ca.mattmccormick.phone_sense.yml" \
     metadata/ca.mattmccormick.phone_sense.yml
   ```

   The app repository's metadata file is the source for this copy. The current
   recipe uses category `Time Tracker`, license `GPL-3.0-or-later`, the public
   GitHub source, `subdir: app`, unflavored `gradle: [yes]`, and
   `includeDependencyMetadata=false`. Keep the full tagged commit, version name,
   and version code in sync. `AutoUpdateMode: Version` and `UpdateCheckMode: Tags`
   let F-Droid discover later tagged releases.

3. Validate the recipe with the current F-Droid server tools. Install Docker if
   needed, and clone current `fdroidserver` source separately from the app and
   `fdroiddata` repositories:

   ```sh
   git clone --depth=1 https://gitlab.com/fdroid/fdroidserver.git \
     "$HOME/projects/fdroidserver"
   ```

   Start the official build-server container from the `fdroiddata` checkout:

   ```sh
   docker run --rm -i -u vagrant --entrypoint /bin/bash \
     -v "$HOME/projects/fdroiddata:/build:z" \
     -v "$HOME/projects/fdroidserver:/home/vagrant/fdroidserver:Z" \
     registry.gitlab.com/fdroid/fdroidserver:buildserver -s <<'EOF'
   . /etc/profile
   export PATH="/home/vagrant/fdroidserver:$PATH"
   export PYTHONPATH="/home/vagrant/fdroidserver"
   export JAVA_HOME="$(java -XshowSettings:properties -version 2>&1 >/dev/null \
     | awk -F= '/java.home/ {gsub(/[[:space:]]/, "", $2); print $2}')"
   cd /build
   fdroid readmeta
   fdroid rewritemeta --list ca.mattmccormick.phone_sense
   fdroid lint ca.mattmccormick.phone_sense
   fdroid checkupdates --allow-dirty ca.mattmccormick.phone_sense
   fdroid build --test --no-tarball ca.mattmccormick.phone_sense:2
   fdroid scanner --exit-code /build/tmp/ca.mattmccormick.phone_sense_2.apk
   EOF
   ```

   `rewritemeta --list` is a dry run. If it lists the recipe, run
   `fdroid rewritemeta ca.mattmccormick.phone_sense`, inspect the resulting diff,
   and rerun lint. `checkupdates` must be able to reach the public source and find
   the release tag. The build runs F-Droid's source scan; `scanner` checks the
   produced APK. Replace `:2` and the APK filename with the current version code
   for future releases.

4. Do not treat every Gradle failure as a recipe defect. The packaged
   `fdroidserver` 2.4.5 used on the host failed on Gradle 9.3.1 with
   `No hash for gradle version 9.3.1!`; this was an old wrapper limitation. Running
   the separate `gradlew-fdroid` project manually proved that Gradle itself could
   build the app, but did not test the F-Droid recipe. The successful test on
   2026-10-08 used current `fdroidserver` source (`c21c177`) and the official
   `buildserver` image. It built the tagged source, passed the source scan, and
   passed the APK scanner. The image selected OpenJDK 21, Android platform 37,
   and build-tools 36.0.0 without extra setup; do not force workstation Java or
   SDK versions into the recipe unless the current build server proves that
   necessary. In a restricted local shell, a read-only `~/.gradle` can separately
   cause `libnative-platform.so` cache errors; point `GRADLE_USER_HOME` at a
   writable temporary directory for that local test. The build-server container's
   `vagrant` home was writable, so it needed no such workaround.

5. Commit only the new recipe, push the branch to your fork, and open a merge
   request against `fdroiddata`'s `master` branch. The guide's convention is a
   `New App: ca.mattmccormick.phone_sense` commit message. Watch the GitLab
   pipeline, respond to reviewer questions, and follow the submission queue until
   the recipe is accepted. A merged recipe is not yet a published app; verify the
   listing and installation in the F-Droid client after the build cycle completes.

6. Developer-signed reproducible builds are optional. If choosing that route,
   publish the reference signed package at a stable release address and configure
   `Binaries` or a build's `binary`, plus `AllowedAPKSigningKeys`. Prove a match
   with F-Droid's rebuild before requesting publication. Standard F-Droid signing
   needs no developer private key.

## Subsequent releases

Repeat the shared checks, increment versions, update release notes and affected
screenshots, and tag the tested source. Upload the new bundle to Play's test track
before production. Check that F-Droid detects the new tag and successfully builds
it; update its recipe when the toolchain or build steps change. If using reference
packages for reproducibility, publish one for every new release.

If a release has a serious problem, halt a Play staged rollout where available
and coordinate with F-Droid maintainers. Ship the fix with a higher version code;
do not replace a published tag or assume users can install a lower-version build.
