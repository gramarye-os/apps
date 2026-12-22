#!/bin/bash
# Build the F-Droid repo from the latest GitHub releases of the apps in apps.txt.
#
#   fdroid/build.sh <output directory>
#
# Needs fdroid, gh, git and jq, and these variables: ANDROID_HOME,
# FDROID_KEYSTORE and FDROID_KEYSTORE_PASSWORD (the key that signs the index).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

apksigner=$(ls "$ANDROID_HOME"/build-tools/*/apksigner | sort -V | tail -1)
aapt2=$(ls "$ANDROID_HOME"/build-tools/*/aapt2 | sort -V | tail -1)

install -m 600 "$here/config.yml" "$work/config.yml"
cp "$here/icon.png" "$work/"
mkdir "$work/repo" "$work/metadata"

while read -r package repo pattern certificate; do
  case $package in ''|'#'*) continue;; esac
  cp "$here/metadata/$package.yml" "$work/metadata/"

  # The newest three releases, newest first. F-Droid shows the publishing date, taken from the file's time.
  newest=
  builds=
  while IFS=$'\t' read -r tag published; do
    mkdir "$work/download"
    gh release download "$tag" --repo "$repo" --pattern "$pattern" --dir "$work/download"
    for apk in "$work"/download/*.apk; do
      "$apksigner" verify --print-certs "$apk" | grep -q "certificate SHA-256 digest: $certificate" \
        || { echo "$repo $tag: $(basename "$apk") is not signed with the expected key" >&2; exit 1; }
      badging=$("$aapt2" dump badging "$apk")
      grep -q "^package: name='$package' " <<< "$badging" \
        || { echo "$repo $tag: $(basename "$apk") is not $package" >&2; exit 1; }
      code=$(sed -n "s/^package:.* versionCode='\([0-9]*\)'.*/\1/p" <<< "$badging")
      name=$(sed -n "s/^package:.* versionName='\([^']*\)'.*/\1/p" <<< "$badging")
      touch -d "$published" "$apk"
      mv "$apk" "$work/repo/${package}_$code.apk"
      # F-Droid wants the oldest version first.
      builds=$(printf "  - versionName: '%s'\n    versionCode: %s\n    commit: '%s'\n%s" "$name" "$code" "$tag" "$builds")
      if [ -z "$newest" ]; then
        newest=$tag
        printf "CurrentVersion: '%s'\nCurrentVersionCode: %s\n" "$name" "$code" >> "$work/metadata/$package.yml"
      fi
    done
    rmdir "$work/download"
  done < <(gh release list --repo "$repo" --exclude-drafts --exclude-pre-releases --limit 3 \
             --json tagName,publishedAt --jq 'sort_by(.publishedAt) | reverse | .[] | [.tagName, .publishedAt] | @tsv')
  [ -n "$newest" ] || { echo "$repo has no release" >&2; exit 1; }
  printf 'Builds:\n%s\n' "$builds" >> "$work/metadata/$package.yml"

  # Name, description, screenshots and changelogs, kept in the app's own repo.
  git clone -q --depth 1 "https://github.com/$repo.git" "$work/source" < /dev/null
  cp -r "$work/source/fastlane/metadata/android" "$work/metadata/$package"
  rm -rf "$work/source"
done < "$here/apps.txt"

(cd "$work" && fdroid update --use-date-from-apk --pretty < /dev/null)
rm -rf "$out/repo"
mv "$work/repo" "$out/repo"
