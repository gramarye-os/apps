# gramarye-os.app

The page at https://gramarye-os.app and the F-Droid repo at
https://gramarye-os.app/fdroid/repo, served by GitHub Pages.

Pushing to `main` publishes both. A daily run picks up new app releases from
GitHub. To publish a release at once, run the Publish workflow by hand.

## The F-Droid repo

`fdroid/build.sh` downloads the newest releases of the apps in
`fdroid/apps.txt`, checks who signed them, and writes a signed index. The APKs
are the same files as in the GitHub releases.

To add an app:

1. Add a line to `fdroid/apps.txt`.
2. Add `fdroid/metadata/<package name>.yml`.
3. In the app's own repo, put the name, description and screenshots in
   `fastlane/metadata/android/en-US/`.

The key that signs the index is in the `fdroid` environment's secrets. Phones
remember its fingerprint, so it has to stay the same:

```
014ACFE1EABBC462AE6B3F2F70A7FAA3EC55CF265DAD0645A7C2711CFB2B54D0
```
