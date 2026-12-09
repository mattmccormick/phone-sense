android_home := env_var_or_default("ANDROID_HOME", env_var("HOME") / "Android/Sdk")
build_tools := android_home / "build-tools/36.0.0"
application_id := "ca.mattmccormick.phone_sense"
debug_apk := "app/build/outputs/apk/debug/app-debug.apk"
release_apk_dir := "app/build/outputs/apk/release"

# Build the release APK.
build: (_gradle "assembleRelease")

# Bump the version, write its changelog, run the checks, then commit, push, and tag.
release:
    #!/usr/bin/env bash
    set -euo pipefail

    if [[ -n "$(git status --porcelain)" ]]; then
        echo "error: working tree must be clean before releasing" >&2
        exit 1
    fi

    branch="$(git rev-parse --abbrev-ref HEAD)"
    if [[ "$branch" != "main" ]]; then
        echo "error: release must run on main, not $branch" >&2
        exit 1
    fi

    git fetch origin main
    if ! git merge-base --is-ancestor origin/main HEAD; then
        echo "error: origin/main is ahead of HEAD; pull or rebase onto it first" >&2
        exit 1
    fi

    just_bin={{quote(just_executable())}}
    current_name="$("$just_bin" -- _version-field versionName)"
    current_code="$("$just_bin" -- _version-field versionCode)"
    if [[ ! "$current_name" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
        echo "error: current versionName $current_name is not MAJOR.MINOR.PATCH" >&2
        exit 1
    fi
    major="${BASH_REMATCH[1]}"
    minor="${BASH_REMATCH[2]}"
    patch="${BASH_REMATCH[3]}"

    patch_name="$major.$minor.$((patch + 1))"
    minor_name="$major.$((minor + 1)).0"
    major_name="$((major + 1)).0.0"

    printf 'Current version: %s (versionCode %s)\n' "$current_name" "$current_code"
    printf '  1) patch  %s\n' "$patch_name"
    printf '  2) minor  %s\n' "$minor_name"
    printf '  3) major  %s\n' "$major_name"
    new_name=""
    read -r -p 'New version, or a choice [1]: ' new_name || true
    case "$new_name" in
        "" | 1 | patch) new_name="$patch_name" ;;
        2 | minor) new_name="$minor_name" ;;
        3 | major) new_name="$major_name" ;;
        *) new_name="${new_name#v}" ;;
    esac

    if [[ ! "$new_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "error: $new_name is not MAJOR.MINOR.PATCH" >&2
        exit 1
    fi
    lowest="$(printf '%s\n%s\n' "$current_name" "$new_name" | sort -V | head -n1)"
    if [[ "$new_name" == "$current_name" || "$lowest" != "$current_name" ]]; then
        echo "error: $new_name is not higher than the current version $current_name" >&2
        exit 1
    fi

    tag="v$new_name"
    git check-ref-format "refs/tags/$tag"
    if git show-ref --verify --quiet "refs/tags/$tag"; then
        echo "error: tag $tag already exists" >&2
        exit 1
    fi
    if git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
        echo "error: tag $tag already exists on origin" >&2
        exit 1
    fi

    new_code=$((current_code + 1))
    changelog="fastlane/metadata/android/en-US/changelogs/$new_code.txt"
    draft="${TMPDIR:-/tmp}/phone-sense-changelog-$new_code.txt"

    if [[ ! -s "$draft" ]]; then
        : > "$draft"
        if [[ -f "$changelog" ]]; then
            cat "$changelog" >> "$draft"
        fi
        {
            printf '# Phone Sense %s (versionCode %s).\n' "$new_name" "$new_code"
            printf '# At most 500 characters. Lines starting with # are ignored.\n'
            if git show-ref --verify --quiet "refs/tags/v$current_name"; then
                printf '# Commits since v%s:\n' "$current_name"
                git log --no-merges --format='#   %s' "v$current_name..HEAD"
            fi
        } >> "$draft"
    fi

    editor="${VISUAL:-${EDITOR:-vi}}"
    $editor "$draft"

    notes="$(grep -v '^#' "$draft" || true)"
    if [[ -z "${notes//[[:space:]]/}" ]]; then
        echo "aborting: $draft has no release notes" >&2
        exit 1
    fi
    if (( ${#notes} > 500 )); then
        echo "error: the release notes are ${#notes} characters; the limit is 500" >&2
        exit 1
    fi

    # BSD sed's -i takes a backup suffix, so edit through a temporary file.
    bumped="$(mktemp "${TMPDIR:-/tmp}/phone-sense-build-gradle.XXXXXX")"
    trap 'rm -f "$bumped"' EXIT
    sed -E \
        -e "s/^([[:space:]]*versionCode[[:space:]]*=[[:space:]]*)[0-9]+/\\1$new_code/" \
        -e "s/^([[:space:]]*versionName[[:space:]]*=[[:space:]]*\")[^\"]+/\\1$new_name/" \
        app/build.gradle.kts > "$bumped"
    cat "$bumped" > app/build.gradle.kts
    rm -f "$bumped"
    trap - EXIT

    if [[ "$("$just_bin" -- _version-field versionName)" != "$new_name" \
       || "$("$just_bin" -- _version-field versionCode)" != "$new_code" ]]; then
        echo "error: app/build.gradle.kts is not at $new_name (versionCode $new_code)" >&2
        exit 1
    fi

    printf '%s\n' "$notes" > "$changelog"
    printf 'Set %s (versionCode %s) and wrote %s\n' "$new_name" "$new_code" "$changelog"

    restore_version_files() {
        git checkout -- app/build.gradle.kts
        if git ls-files --error-unmatch "$changelog" >/dev/null 2>&1; then
            git checkout -- "$changelog"
        else
            rm -f "$changelog"
        fi
        printf 'Release v%s failed; version files restored. Changelog draft kept at %s\n' \
            "$new_name" "$draft" >&2
    }
    trap restore_version_files EXIT

    "$just_bin" -- test
    "$just_bin" -- build
    apk="{{release_apk_dir}}/app-release.apk"
    if [[ ! -f "$apk" ]]; then
        apk="{{release_apk_dir}}/app-release-unsigned.apk"
    fi
    "$just_bin" -- permissions "$apk"
    # _gradle passes its arguments as one quoted string, so each task needs its own call.
    "$just_bin" -- _gradle lintRelease
    "$just_bin" -- _gradle bundleRelease

    git add app/build.gradle.kts "$changelog"
    git commit --signoff -m "Release v$new_name"
    trap - EXIT
    rm -f "$draft"

    finish_by_hand() {
        printf 'Committed v%s but the push or tag failed. Finish with: git push origin main && just tag\n' \
            "$new_name" >&2
    }
    trap finish_by_hand EXIT

    git push origin main
    "$just_bin" -- tag
    trap - EXIT

    aab="app/build/outputs/bundle/release/app-release.aab"
    printf 'Released v%s (versionCode %s).\n' "$new_name" "$new_code"
    sha256sum "$apk" "$aab"
    printf 'Upload %s to the Play test track. F-Droid picks up the tag on its own.\n' "$aab"

# Create and push an annotated release tag from app/build.gradle.kts's versionName.
tag:
    #!/usr/bin/env bash
    set -euo pipefail

    if [[ -n "$(git status --porcelain)" ]]; then
        echo "error: working tree must be clean before tagging" >&2
        exit 1
    fi

    tag="v$({{quote(just_executable())}} -- _version-field versionName)"
    git check-ref-format "refs/tags/$tag"
    if git show-ref --verify --quiet "refs/tags/$tag"; then
        echo "error: tag $tag already exists" >&2
        exit 1
    fi

    git tag -a "$tag" -m "Phone Sense $tag"
    git push origin "$tag"
    printf 'Created tag %s at %s\n' "$tag" "$(git rev-parse --short HEAD)"

# Check and build the fdroiddata recipe in F-Droid's build-server container.
fdroid-check version_code="":
    #!/usr/bin/env bash
    set -euo pipefail

    code={{quote(version_code)}}
    if [[ -z "$code" ]]; then
        code="$({{quote(just_executable())}} -- _version-field versionCode)"
    fi
    if [[ ! "$code" =~ ^[0-9]+$ ]]; then
        echo "error: version code must be a number, not $code" >&2
        exit 1
    fi

    fdroiddata="${FDROIDDATA_DIR:-$HOME/projects/fdroiddata}"
    fdroidserver="${FDROIDSERVER_DIR:-$HOME/projects/fdroidserver}"
    recipe="$fdroiddata/metadata/{{application_id}}.yml"
    if [[ ! -f "$recipe" ]]; then
        echo "error: $recipe not found; set FDROIDDATA_DIR to your fdroiddata checkout" >&2
        exit 1
    fi
    if ! grep -Eq "^[[:space:]]+versionCode: $code$" "$recipe"; then
        echo "error: $recipe has no build with versionCode $code" >&2
        exit 1
    fi

    # Docker creates a missing bind-mount source as an empty root-owned directory,
    # which then blocks the clone.
    if [[ -d "$fdroidserver" && -z "$(ls -A "$fdroidserver")" ]]; then
        if ! rmdir "$fdroidserver" 2>/dev/null; then
            echo "error: $fdroidserver is an empty directory you can't remove; run: sudo rmdir $fdroidserver" >&2
            exit 1
        fi
    fi
    if [[ ! -x "$fdroidserver/fdroid" ]]; then
        if [[ -e "$fdroidserver" ]]; then
            echo "error: $fdroidserver exists but is not an fdroidserver checkout" >&2
            exit 1
        fi
        git clone --depth=1 https://gitlab.com/fdroid/fdroidserver.git "$fdroidserver"
    fi
    printf 'fdroidserver %s\n' "$(git -C "$fdroidserver" rev-parse --short HEAD)"

    # fdroidserver warns on a group- or world-readable config.yml; git keeps only the
    # exec bit, so this doesn't show as a change in fdroiddata.
    chmod go-rwx "$fdroiddata/config.yml"

    # fdroiddata's config.yml reads serverwebroot from the environment and deploys the
    # build's process logs there. A throwaway directory in the container takes them.
    docker run --rm -i -u vagrant --entrypoint /bin/bash \
        -e APP={{quote(application_id)}} -e CODE="$code" \
        -e serverwebroot=/tmp/fdroid-check-webroot \
        -v "$fdroiddata:/build:z" \
        -v "$fdroidserver:/home/vagrant/fdroidserver:Z" \
        registry.gitlab.com/fdroid/fdroidserver:buildserver -s <<'EOF'
    set -euo pipefail
    . /etc/profile
    export PATH="/home/vagrant/fdroidserver:$PATH"
    export PYTHONPATH="/home/vagrant/fdroidserver"
    export JAVA_HOME="$(java -XshowSettings:properties -version 2>&1 >/dev/null \
        | awk -F= '/java.home/ {gsub(/[[:space:]]/, "", $2); print $2}')"
    mkdir -p /tmp/fdroid-check-webroot/repo/status
    cd /build
    fdroid readmeta
    cp "metadata/$APP.yml" /tmp/recipe-before.yml
    fdroid rewritemeta "$APP"
    if ! diff -u /tmp/recipe-before.yml "metadata/$APP.yml"; then
        echo "error: rewritemeta reformatted the recipe in fdroiddata as shown above; copy it back to this repository's metadata/ and run again" >&2
        exit 1
    fi
    fdroid lint "$APP"
    fdroid checkupdates --allow-dirty "$APP"
    fdroid build --test --no-tarball "$APP:$CODE"
    fdroid scanner --exit-code "/build/tmp/${APP}_${CODE}.apk"
    echo "F-Droid check passed for $APP versionCode $CODE"
    EOF

# Build the debug APK; this is the one `install` and default `permissions` use.
debug: (_gradle "assembleDebug")

# Run the unit tests.
test: test-permissions (_gradle "test")

# Test the APK permission allowlist and its failure behavior.
test-permissions:
    @bash scripts/test-check-apk-permissions.sh

# Wait until a connected physical Android device has finished booting.
wait-for-android target="-d":
    #!/usr/bin/env bash
    set -euo pipefail

    adb_bin="{{android_home}}/platform-tools/adb"
    "$adb_bin" {{quote(target)}} wait-for-device
    boot_completed=""
    until [[ "${boot_completed//$'\r'/}" == "1" ]]; do
        boot_completed="$("$adb_bin" {{quote(target)}} shell getprop sys.boot_completed)"
        sleep 1
    done

# Open Phone Sense on a connected physical Android device.
launch target="-d":
    "{{android_home}}/platform-tools/adb" {{quote(target)}} shell am start \
        -n {{application_id}}/.MainActivity

# Build this worktree, start a virtual device, install the app, and open it.
emulator device="Pixel_10a": debug
    #!/usr/bin/env bash
    set -euo pipefail

    emulator_bin="{{android_home}}/emulator/emulator"
    just_bin={{quote(just_executable())}}
    "$emulator_bin" -avd {{quote(device)}} &
    emulator_pid=$!
    trap 'kill "$emulator_pid" 2>/dev/null || true' EXIT INT TERM

    "$just_bin" -- wait-for-android -e
    "$just_bin" -- install -e
    wait "$emulator_pid"

# The release APK is unsigned and will not install.
# Build and install the debug APK, then open it on a connected physical Android device.
install target="-d": debug
    "{{android_home}}/platform-tools/adb" {{quote(target)}} install -r {{debug_apk}}
    {{quote(just_executable())}} -- launch {{quote(target)}}

# Fail if an APK declares a permission outside the exact allowlist. With no
# argument, build and check the debug APK. Pass a path to check a built release.
#
permissions package="":
    #!/usr/bin/env bash
    set -euo pipefail

    package={{quote(package)}}
    if [[ -z "$package" ]]; then
        {{quote(just_executable())}} -- debug
        package={{quote(debug_apk)}}
    fi

    scripts/check-apk-permissions.sh "{{build_tools}}/aapt2" "$package"

# Remove build outputs.
clean: (_gradle "clean")

# Print the single static versionName or versionCode in app/build.gradle.kts.
[private]
_version-field field:
    #!/usr/bin/env bash
    set -euo pipefail

    mapfile -t values < <(sed -nE \
        -e 's/^[[:space:]]*{{field}}[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' \
        -e 's/^[[:space:]]*{{field}}[[:space:]]*=[[:space:]]*([0-9]+).*/\1/p' \
        app/build.gradle.kts)
    if [[ ${#values[@]} -ne 1 ]]; then
        echo "error: expected exactly one static {{field}} in app/build.gradle.kts" >&2
        exit 1
    fi

    printf '%s\n' "${values[0]}"

# Run Gradle with JDK 17, preferring JAVA_HOME when it is already compatible.
[private]
_gradle *args:
    #!/usr/bin/env bash
    set -euo pipefail

    is_jdk_17() {
        local home="$1"
        [[ -x "$home/bin/java" && -x "$home/bin/javac" ]] || return 1
        "$home/bin/java" -XshowSettings:properties -version 2>&1 \
            | grep -Eq '^ *java\.specification\.version = 17$'
    }

    candidates=()
    [[ -z "${JAVA_HOME:-}" ]] || candidates+=("$JAVA_HOME")

    if [[ "$(uname -s)" == "Darwin" ]] && [[ -x /usr/libexec/java_home ]]; then
        mac_home="$(/usr/libexec/java_home -v 17 2>/dev/null || true)"
        [[ -z "$mac_home" ]] || candidates+=("$mac_home")
    fi

    for home in \
        /usr/lib/jvm/java-17-openjdk-amd64 \
        /usr/lib/jvm/java-17-openjdk-* \
        /usr/lib/jvm/jdk-17* \
        /usr/java/jdk-17* \
        /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home \
        /usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home \
        /Library/Java/JavaVirtualMachines/*17*/Contents/Home; do
        [[ -d "$home" ]] && candidates+=("$home")
    done

    for home in "${candidates[@]}"; do
        if is_jdk_17 "$home"; then
            export JAVA_HOME="$home"
            export PATH="$JAVA_HOME/bin:$PATH"
            exec ./gradlew "{{args}}"
        fi
    done

    echo "error: JDK 17 was not found. Install JDK 17 or set JAVA_HOME to its installation directory." >&2
    exit 1
