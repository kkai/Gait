# Gait and Gait Pro — submission runbook

## Next release: Gait 3.3 (8) and Gait Pro 2.3 (7), STAGED 2026-11-21, not submitted

Both drafts READY_FOR_REVIEW (readiness gate passed), release type **MANUAL**.
To submit: `PATCH reviewSubmissions/{id}` with `{"attributes":{"submitted":true}}`.

| | Gait | Gait Pro |
|---|---|---|
| Version | 3.3, id `43f312b9-30b8-4a3a-b771-076225937982` | 2.3, id `c157a565-3eae-4694-a1a1-78f20ab9752b` |
| Build | **8**, id `09d407b8-d33b-4947-b64f-f1d3e8a1f584` | **7**, id `2e0db367-de87-44d4-8e19-2e16653d0741` |
| Draft review submission | `ca518f6a-2712-4fb6-aac6-c30e984401ae` | `e99220d9-ee04-4afc-9f2a-4fdfe88f096e` |
| Branch | `release-3.3` at 131baf5 (local) | same |

Archived with `build/3.3-8/archive.sh` (ignored), IPA checklist clean, privacy
manifests OK, validated and uploaded. AppShip pushed description, keywords,
promo and What's New (`whatsnew.txt` = `whatsnew-3.3.txt` / `-2.3.txt`) and
6+6 screenshots per app (only APP_IPHONE_65 and APP_IPAD_PRO_3GEN_129 sets
exist). Review notes replaced from `metadata/review-notes.txt`; Gait subtitle
now "iPhone steps, no Health access". Still untested on a device: cues in a
pocket, the Live Activity on the Lock Screen, haptics, review prompt.

## Previous release: Gait 3.2 (7) and Gait Pro 2.2 (6), released 2026-11-10

Both WAITING_FOR_REVIEW (Gait submitted 2026-11-05 23:55 UTC, Gait Pro 00:06 UTC
the next morning), release type **MANUAL** on both. Press Release in ASC after
approval, or `POST appStoreVersionReleaseRequests` with the version id.

| | Gait | Gait Pro |
|---|---|---|
| Version | 3.2 (renamed from the 3.1 draft), id `fc4a1492-afad-45f6-b3fd-6b655e4215dc` | 2.2 (renamed from 2.1), id `26640b6f-1c81-4453-903b-668eeb4cd586` |
| Build | **7**, id `143e3912-ba56-499a-bd5a-b0a17a1ca8d7` | **6**, id `a2b44050-4385-40c9-8f3b-2ec8ca4edadd` |
| Review submission | `4a55b50c-16fb-4dfd-91ff-0ea0f9068159` | `2b7a72d5-ef8e-4609-8006-264ba9392428` |
| Branch | `gait-3.3-free` at e080ae8 (local only; the repo's `main` is behind) | same |

What shipped: everything in 3.1 / 2.1 below (never submitted; its versions
were renamed rather than recreated, so metadata, review detail and age rating
carried over), plus widgets, Pro goal days / goal picker / Health primer, the
free app's yesterday line, last seven days and brisk minutes, and (build 7 / 6)
pull to refresh replaying the trail walk-in. What's New merged from
`gait/metadata/whatsnew.txt` and `gaitpro/metadata/whatsnew.txt`; review
notes gained a WIDGETS section each; screenshots recaptured
(`capture_screenshots.py`, 4+4 and 6+6) and uploaded with AppShip `--replace`.

Traps met this round: AppShip's upload leaves assets in `UPLOAD_COMPLETE`, and
`POST reviewSubmissionItems` 409s with `ASSET_IN_POST_PROCESSING.APP_SCREENSHOT`
until every one reads `COMPLETE`, which took Apple over an hour for 20 images.
Create the submission, then retry the item POST on a timer rather than waiting
by hand. `simctl recordVideo` did not catch an idb swipe; screenshots taken
during the swipe did. `devicectl device process launch` needs `--` before app
arguments.

Next: the repo's `main` must be fast-forwarded to `gait-3.3-free` and pushed
once the review is through.

## Previous staging: Gait 3.1 (5) and Gait Pro 2.1 (4) (never submitted; folded into 3.2 / 2.2)

The trail update: the trail walks in on open, a goal-reached moment (wave, gate
swell, one success haptic, once a day), the pedometer restarting at midnight and
on return to the foreground, a review prompt on the third goal day, and for Pro
the CSV export, History days anchored to local midnight, and pull to refresh on
Today. 3.0 and 2.0 both went live after the 2026-08-08 round.

| | Gait | Gait Pro |
|---|---|---|
| Version | 3.1, id `fc4a1492-afad-45f6-b3fd-6b655e4215dc` | 2.1, id `26640b6f-1c81-4453-903b-668eeb4cd586` |
| State | `PREPARE_FOR_SUBMISSION`, release **MANUAL** | same |
| Build | **5**, id `509ad87f-3aba-480f-83c4-43da636ac654`, VALID, attached 2026-10-31 (replaces 4 `f7a00e64-…`) | **4**, id `b289fc0d-2041-443b-b09f-781912fd7e3b`, VALID, attached 2026-10-31 (replaces 3 `b205401b-…`) |
| Review detail | `b8f70414-0877-47e3-b764-b28fedbe954e` | `f5411f83-444c-412b-a04e-a5207cb144df` |
| Pending appInfo | `0b83b294-7130-4cf8-9953-fd58c0e87cc6` | `ab3f4b29-e521-415f-8c4c-efa0fabe8415` |
| Price | Free | **$4.99** since 2026-09-19 (was $0.99; US manual, rest equalized) |

**Builds 5 / 4 (merged to `main` 2026-10-31) are uploaded and attached in place
of 4 / 3.** What's New for both and Pro's review notes ("WITHOUT HEALTH") now
cover the fix. Gait Pro 2.1 (3), like the
live 2.0, falls back to invented mobility values (fixtures, including an "OK"
steadiness label) when Health is unavailable; build 4 shows "not available"
instead and gives Today and Mobility real empty states (no Health, Health not
yet allowed, no data yet, Motion refused or unsupported). Both builds also let
VoiceOver reach Open Settings and hear why the trail is empty. To ship: archive
and upload Gait 3.1 (5) and Gait Pro 2.1 (4) as below, attach them to the
versions above in place of 4 / 3, then submit. Checked 2026-10-31: Gait Pro **is**
offered on Apple silicon Macs (macOS 15+) and Vision Pro, so the live 2.0 shows
fixture data on Macs today. Ship 2.1 (4) soon. Left to do: Kai's device test
(Health allowed / not allowed, Motion off, VoiceOver, iPad), then submit both.

Done and read back through the API: description, keywords, promo and What's New
match `*/metadata/*.txt`; review notes match `review-notes.txt` (Pro's gained
an EXPORT section); subtitle set from `subtitle.txt` (Gait had a stale 2024 one,
Pro had none); **privacy policy URL** corrected on both from
`kaikunze.de/blanks-privacy.html` (Blanks' page) to
`https://kaikunze.de/Gait/gait-privacy.html`; age rating declarations carried
over with no required field null; builds report `usesNonExemptEncryption` false.
Screenshots recaptured (the Today hero changed) and uploaded: Gait 4 iPhone 6.5"
+ 4 iPad 12.9", Pro 6 + 6, only those two sets per version, all `COMPLETE`.

A simulator can wedge so that `simctl launch` hangs forever, even for Settings,
with the app installed and the home screen showing. `capture_screenshots.py`
then sits silent after its first build. Fix: `simctl shutdown all`, kill
`com.apple.CoreSimulator.CoreSimulatorService`, boot again.

`.ipa` checks, both passing: versions 3.1 (4) and 2.1 (3); HealthKit linked 0
times in Gait and **once** in Gait Pro (the same as the live 2.0, so the "2"
below was never right); 0 HealthKit symbols in Gait; no `.storekit` or debug
dylibs; none of the debug launch-argument strings; `verify_privacy.py` passes.
Note that `verify_privacy.py` needs the unpacked `.app`, not the `.ipa`.

### To submit

App Privacy needs no change: Gait stays **Data Not Collected**, and Pro's CSV is
written only when the user taps Share, which is user-initiated sharing, not
collection. Then, per app, with `appstoreconnect/asc.py`:

1. `POST reviewSubmissions` with the app and `platform: IOS`.
2. `POST reviewSubmissionItems` relating it to the version id above. A 409 here
   lists anything still missing; nothing is sent to Apple yet.
3. `PATCH reviewSubmissions/{id}` with `submitted: true`. This is the actual
   submission. Release stays manual after approval.

Or press Submit for Review on each version in the web UI.

## 3.0 / 2.0 round (2026-08-08, both live)

## Record facts

| | Gait | Gait Pro |
|---|---|---|
| ASC app id | `765009072` | `6502754730` |
| SKU | `4223` | `gaitpro` |
| Bundle ID | `de.kaikunze.Gait` | `de.kaikunze.Gait-Pro` |
| Version | 3.0, id `7e40615c-b269-4f38-abdc-961aefa72a0d` | 2.0, id `10bc1221-1e8e-4086-809c-0f2c10b8b5bd` |
| en-US localization | `e6572117-43b2-4062-bb68-b32f07ef75a7` | `c1fea87e-7074-4b5f-b54f-6526f571951d` |
| Review detail | `d4642f13-9bf9-4661-8639-fef231d67177` | `1158b93a-9a40-49ee-bfd9-2927eeb94836` |
| appInfo | `e700b5d3-8cb2-43e8-8d2b-9ad019e06570` | `b962b89b-29c6-49c8-807f-777b45a19d78` |
| Previous live | 2.4, build 2 (2024) | 1.0, build 1 (2024) |
| Price | Free | $0.99 at the time |
| Category | Health & Fitness / Utilities | Health & Fitness / Sports |
| IAP | "Coffee" `01`, consumable, APPROVED | none |

Team `8H42EZRCCP`. API key `<KEY_ID> (see appstoreconnect/credentials.txt)`, issuer
`<ISSUER_ID>`, `.p8` at
`~/.appstoreconnect/private_keys/`.

## Left to do (as of 2026-08-08, all since resolved)

- [x] App Privacy, both apps (both apps went live).
- [x] Raise Gait Pro's price to $4.99 (done 2026-09-19).
- [x] Submit, both apps (3.0 and 2.0 are `READY_FOR_SALE`).

## Why Gait's first two builds vanished

Gait's builds 1 and 2 both reported `UPLOAD SUCCEEDED` and both passed
`--validate-app`, and neither ever appeared. Build 3 processed in under two
minutes. The difference:

**The free binary was linking HealthKit.** Both targets synchronize one source
folder, so `HealthStore.swift` and the whole `GaitPro/` tree compiled into Gait
as well — 16 HealthKit symbols in an app with no HealthKit entitlement and no
health purpose strings. App Store Connect rejects that during processing
(ITMS-90683, the same family of error that stopped Gait Pro's first attempt at
validation), and **`altool --validate-app` does not catch it**, so it costs a
full upload round trip each time.

The fix is `#if GAITPRO` around `Shared/Store/HealthStore.swift` and every file
under `GaitPro/`. Verify it stayed fixed with:

```bash
otool -L "<Gait.app>/Gait" | grep -c HealthKit     # must be 0
otool -L "<Gait Pro.app>/Gait Pro" | grep -c HealthKit   # 1
nm -u "<Gait.app>/Gait" | grep -c HK                    # must be 0
```

This also makes `ROADMAP.md`'s paywall thesis literally true rather than
half-true: the free binary cannot read Health because the code is not in it.

A scheduled App Store Connect maintenance window (2026-08-08, 06:00 PDT, up to
two hours) overlapped this and briefly made every API endpoint return `500`,
which made the failure look like infrastructure. It was not. **Two lessons, not
one:** check Apple's system status before diagnosing a missing build, and do not
let an outage talk you out of a diagnosis that was correct.

## Already done

| | Gait | Gait Pro |
|---|---|---|
| Version created | 3.0, `PREPARE_FOR_SUBMISSION` | 2.0, `PREPARE_FOR_SUBMISSION` |
| Description | 1183 chars | 1495 |
| Keywords | 87 / 100 | 85 / 100 |
| Promotional text | 117 / 170 | 131 / 170 |
| What's New | 629 chars | 805 |
| Review notes | 867 chars | 1666 |
| Screenshots | 4 iPhone 6.5", 4 iPad 12.9", all `COMPLETE` | 6 and 6, all `COMPLETE` |
| Stale cloned sets | 4 deleted | 2 deleted |
| Build attached | **build 3**, VALID | **build 2**, VALID |
| Review contact | Kai Kunze, `<phone>` | Kai Kunze, `<phone>` |
| Export compliance | answered in the build | same |
| Privacy manifest | present, verified | present, verified |
| Support URL | `https://kaikunze.de/Gait/`, live | same, plus marketing URL |
| Website | published to `kaikunze.de/Gait/` | same |

Subtitle is **not** set: it lives on `appInfoLocalizations`, which AppShip does
not touch. `gait/metadata/subtitle.txt` and `gaitpro/metadata/subtitle.txt` hold
the text, to be PATCHed or typed in.

**Both support URLs currently 404.** App Review resolves them, so
`kaikunze.de/gait/` and a privacy page must be live before submitting. How the
sibling projects publish theirs is undocumented across all three of them; it had
to be left here as the one thing this runbook cannot tell you.

## What bit, this time

**Gait Pro's bundle ID did not match its record.** App Store Connect has
`de.kaikunze.Gait-Pro`; the rebuilt project had `de.kaikunze.GaitPro`. Both
existed as separate registered Bundle IDs, and no ASC record anywhere in the
account used the hyphen-less one, so a build signed that way had nowhere to
land. A live record's bundle ID cannot be changed, so the project moved. This
would have burned an upload and looked like a mystery.

**HealthKit needs both purpose strings, even read-only.** Gait Pro requests
`toShare: []` and writes nothing, but the entitlement alone makes
`NSHealthUpdateUsageDescription` mandatory. `--validate-app` caught it (error
90683) before the upload, which is precisely why validation always runs first.
The string says plainly that the app never writes.

**Version numbers had to clear what the store already consumed.** The rebuilt
project said 1.0/build 1 for both apps while Gait had already shipped 1.0
through 2.4. Bumped to 3.0 and 2.0.

**Cloned versions drag stale screenshot sets across.** `--replace` only clears
the display types it is uploading, so the legacy `APP_IPHONE_35`, `_40`, `_55`
and `APP_IPAD_PRO_129` sets survived, still holding the pre-rebrand design.
Deleted by hand.

**Screenshots carried a back-link from the previously running app.** Gait's
first set said "Just Hashi" in the status bar and Gait Pro's said "Gait". iOS
adds that return-to-app affordance when one app launches over another, and
`simctl status_bar override` sets the clock and the radios while leaving it
alone. The capture script now shuts the simulator down and cold-boots it per
device, which leaves no previous app to return to. Worth checking on any future
capture: it is invisible unless you look at the top-left corner.

**The tip jar asked for a product that does not exist.** `productIds` listed
`01` and `02`, but only Coffee was ever created, so the second button never
appeared. `02` removed.

Inherited from the sibling projects and honoured here: `APP_IPHONE_67` uploads
are accepted and then never display, so the sizes are 6.5" (1242x2688) and iPad
12.9" (2048x2732); artwork is flattened to RGB because alpha is rejected under
ITMS-90717; `NSPrivacyAccessedAPITypeReasons` contains the word "Type" and
nothing local catches its absence, which is what `tools/verify_privacy.py` is
for; and success is verified through the API rather than a tool's exit code,
which is exactly what turned up the stale screenshot sets.

## Regenerating

```bash
# Screenshots (both apps, both sizes, light and dark)
python3 AppStore/capture_screenshots.py all

# Metadata
APPSHIP=/Users/kai/work/areas/ios/studio/appstoreconnect/appship/.build/release/AppShip
$APPSHIP metadata --bundle-id de.kaikunze.Gait --platform IOS \
  --description-file AppStore/gait/metadata/description.txt \
  --keywords-file AppStore/gait/metadata/keywords.txt \
  --promo-file AppStore/gait/metadata/promo.txt \
  --whats-new-file AppStore/gait/metadata/whatsnew.txt

$APPSHIP screenshots --bundle-id de.kaikunze.Gait --platform IOS --replace \
  --iphone-dir AppStore/gait/screenshots/iphone-65 \
  --ipad-dir AppStore/gait/screenshots/ipad
```

Always pass `--platform IOS`: AppShip's editable-version lookup takes no
platform argument and returns whichever the API lists first.

## Build and upload

```bash
KEY=~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8
KID=$(sed -n 4p appstoreconnect/credentials.txt); ISS=$(sed -n 2p appstoreconnect/credentials.txt)

xcodebuild archive -project Gait.xcodeproj -scheme "Gait" -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/Gait.xcarchive \
  -allowProvisioningUpdates -authenticationKeyPath "$KEY" \
  -authenticationKeyID "$KID" -authenticationKeyIssuerID "$ISS"

xcodebuild -exportArchive -archivePath build/Gait.xcarchive \
  -exportOptionsPlist ExportOptions.plist -exportPath build/export-gait \
  -allowProvisioningUpdates -authenticationKeyPath "$KEY" \
  -authenticationKeyID "$KID" -authenticationKeyIssuerID "$ISS"

xcrun altool --validate-app -f build/export-gait/Gait.ipa -t ios --apiKey "$KID" --apiIssuer "$ISS"
xcrun altool --upload-app   -f build/export-gait/Gait.ipa -t ios --apiKey "$KID" --apiIssuer "$ISS"
```

The key goes to **both** xcodebuild steps: the archive signs with the
development identity and distribution signing happens at export, and the key is
what lets Xcode mint an App Store profile and use a Cloud Managed distribution
certificate. There is no distribution certificate in this machine's keychain.

`destination = export` in `ExportOptions.plist` produces a local `.ipa` so it
can be checked before anything is sent. Check: no `.storekit`, no
`__preview.dylib` or `*.debug.dylib`, `PrivacyInfo.xcprivacy` present and
passing `tools/verify_privacy.py`, `ITSAppUsesNonExemptEncryption` false, and
`strings` clean of `GaitUIPreviewData`, `GaitShowGallery`, `GaitUIScene` and
`GaitProTab`.

`CURRENT_PROJECT_VERSION` must increase for every upload against the same
`MARKETING_VERSION`.

## The website

`AppStore/index.html` and `AppStore/gait-privacy.html`, with `AppStore/assets/`.
Modelled on `aimemo-site/` and `numeriqo-gh/`, in Gait's own palette rather than
theirs: the sky gradient and periwinkle are the values sampled from the icons,
and the same contrast rule applies as in the app, so periwinkle is used for
marks and large type but never for body copy.

The hero trail is **generated**, not drawn: `tools/emit_trail_svg.py` reads the
glyph outline out of `FootprintShape.swift` and repeats the arc maths from
`FootprintTrailLayout.swift`. The site's trail and the app's trail are the same
construction, so they cannot drift apart. Regenerate with:

```bash
python3 tools/emit_trail_svg.py     # then re-inline hero-trail.svg into index.html
```

Type is `ui-rounded` for display and system-ui for body, which resolves to SF
Pro Rounded and SF on the reader's own device. Everyone visiting an App Store
landing page is on an Apple device, so the page is set in the same faces as the
app.

### Publishing

Now documented. `kaikunze.de` is a custom domain on the `kkai` GitHub account,
and every app is a **project repo whose name becomes the path**. The site lives
on that repo's `gh-pages` branch at the root, with a `.nojekyll` file. There is
no `CNAME` in the project repos; the domain is set at the account level.

Gait's working copy is `/Users/kai/work/areas/ios/tools/gait-site`, cloned from
`kkai/Gait` on `gh-pages`, matching `just-puzzles/numeriqo-site` and `tools/aimemo-site`. To publish
a change:

```bash
cd tools/gait-site   # from the workspace root
cp ../gait/Gait/AppStore/{index.html,gait-privacy.html} .
cp ../gait/Gait/AppStore/assets/*.png assets/
git add -A && git commit -m "…" && git push origin gh-pages
```

Pages rebuilds in well under a minute.

**The path is `/Gait/`, with a capital G.** The repo has been called `Gait`
since 2013 while every sibling is lowercase, and the custom domain is
case-sensitive: `kaikunze.de/Numeriqo/` 404s where `/numeriqo/` serves. Both
store records were originally pointed at `/gait/` and have been corrected. The
alternative is renaming the repo to `gait`, which would match the siblings and
free the lowercase URL, at the cost of renaming a public repo that has existed
for thirteen years.

**Gait Pro's price on the site is $4.99**, above the $0.99 the store currently
charges. That was a deliberate call, but it means the App Store Connect price
must be raised before the site is published, or the page misstates the price to
anyone App Review sends there.

## Analytics reports (since 2026-11-14)

ONGOING `analyticsReportRequests` exist for both records (Gait
`b6e85810-0b71-422f-b838-4e92d55c9fde`, Gait Pro
`b5134b7d-e2e3-42a1-86d0-63738cf7b4ce`). Apple fills them with a day or two of
delay; read with `asc.py GET analyticsReportRequests/<id>/reports`, then
`analyticsReports/<id>/instances` and the instance's `segments` (gzip CSV
URLs). Downloads are under the "App Store Downloads" category. No vendor
number is on file, so the sales-report endpoint is not an option.
