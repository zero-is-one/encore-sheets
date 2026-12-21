# Test builds for iPad and iPhone

    gh workflow run testflight.yml -f version=0.9.0-beta.1

or Actions › **iPad and iPhone test build** › Run workflow. It builds `main`,
uploads to TestFlight, waits until Apple has accepted the build, then tags
the commit `v0.9.0-beta.1` as a GitHub pre-release. When Apple rejects a
build, it emails the reason to the App Store Connect account. For the next build, raise the beta number: Apple
never takes the same build number twice.

When a run ends with "not acquired by Runner", GitHub had no Mac free: start it
again with `-f runner=macos-26-intel`. From April 2027 Apple only takes builds
made with Xcode 27: move `runner` in the workflow to a macOS image that has it.

The build number comes from the version: 0.9.0-beta.1 is 90001, and 90099 is
kept for 0.9.0 itself.

## Testers

In App Store Connect › Encore Sheets › TestFlight. The internal group
**Internal** gets every build by itself; its members must be users of the App
Store Connect account. Anyone else goes in an external group, whose first
build of each version Apple reviews. A build stops working after 90 days.

## What it uses

The app id is `com.encoresheets.encoreSheets`. GitHub Actions secrets:

- `APPLE_DISTRIBUTION_P12`, `APPLE_DISTRIBUTION_P12_PASSWORD`: the Apple
  Distribution certificate with its key (base64), and its password.
- `APPLE_PROVISIONING_PROFILE`: the App Store profile (base64).
- `APPLE_API_KEY_P8`: the App Store Connect API key, role App Manager.
- `ENCORE_IDS`: a copy of the `ENCORE_*` variables, which the workflow can't
  read without showing them in its public log. After changing a variable,
  copy them again:

      gh variable list --json name,value --jq '.[] | select(.name | startswith("ENCORE_")) | select(.name != "ENCORE_CLOUDFLARE_ACCOUNT_ID") | "\(.name)=\(.value)"' | gh secret set ENCORE_IDS

Variables: `APPLE_API_KEY_ID`, `APPLE_API_ISSUER_ID`, `APPLE_TEAM_ID`.

## Every year

The certificate and the profile end on 2027-12-21. Before then, in
developer.apple.com › Certificates, Identifiers & Profiles, make a new Apple
Distribution certificate and a new App Store profile with it, and set the
three secrets again. Builds already in TestFlight keep working.

## Turning on the share extension, widget or iCloud

These are off (share-extension.md, setlist-widget.md, icloud-backup.md). Each
extension also needs its own app id and App Store profile, added to the
signing step of the workflow; iCloud needs a new profile for the app.
