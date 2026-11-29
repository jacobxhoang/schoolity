# Schoolity for iPhone

Native SwiftUI app for iOS 17 and later. Includes required Anoka-Hennepin sign-in, saved sessions, reporting periods, grade history, local hypothetical editing, term-aware schedule, student information, attendance, course history with graduation progress and subject details, expandable inbox with senders, and document/mail attachment downloads with Apple's preview and sharing controls. No web view or third-party Swift dependencies.

## Saved sign-in and Face ID

Sign in once with your school username and password. On a device with a passcode, Schoolity saves the session and credentials in a protected, device-only Keychain entry, immediately requests local authentication (including the iOS Face ID permission when applicable), and reads the saved entry back before displaying records. Cancelling leaves the original saved-sign-in retry screen. A full app restart restores saved sign-in with Face ID, Touch ID, or the device passcode; credentials do not need to be retyped. Ordinary app switches retain the active session and current screen without another sign-in prompt. If you cancel or a connection fails, **Sign in** retries without another automatic prompt loop. If the school session expired, the same authenticated operation signs in again using the saved credentials. Allow Face ID when iOS asks. Cancelling keeps sign-in saved for retry. **Sign in again** and **Sign out** erase the saved session and credentials.

Schoolity keeps an authenticated workspace and its session in memory when sent to the background, then resumes the current screen on return. Explicit sign-out and session rejection still clear the workspace; a full restart still requires protected saved-session restoration. The current screen remains visible when switching apps. Apple's own authentication prompt does not cause an unlock loop. A rejected saved password returns to school credentials; transient network errors retain the protected entry for retry. Late network responses cannot activate a backgrounded workspace or restore an explicitly forgotten account. Backgrounding during a passcode-free startup check invalidates that attempt; returning restarts it with the saved cookie, so startup cannot remain stranded.

A separate device-only Keychain item stores only discovery flags and expiry, never the username, password, or cookie. Startup can discover saved sign-in without reading a protected secret. Authentication restrictions or temporary Keychain errors do not mean the account is missing and must not delete it. An unreadable entry stays available for retry rather than being silently erased. Old attribute-only metadata is migrated after authentication.

Existing saved sessions are upgraded to require local authentication on the first successful unlock. Devices without a passcode retain the original saved-sign-in behavior; setting up a passcode enables the protected flow on the next reopen. Protected sessions are never retrieved without successful local authentication, even if biometrics become unavailable. Face ID permission denial can fall back to the device passcode or school credentials. Removing the device passcode invalidates protected Keychain entries.

Older installations stored only a session. Enter your school credentials once after updating to enable renewal; a password cannot be recovered from an old session. Devices without a passcode save only the expiring session, never the password.

## Native interface

Course History categories render the district's class details as tables that fit the available screen width with aligned headers and wrapping values, including term, course title/ID, mark, and attempted/completed credits when supplied. Credit strings retain the district's precision. At accessibility text sizes, each course stacks its labeled fields vertically; no horizontal scrolling is used. Category class lists preload with the signed-in workspace and share in-flight requests with expansion. Refreshing Course History invalidates the subject cache, and sign-out cancels and clears it. Empty in-progress groups stay hidden.

Account → Settings contains Grade Colors, Class Names and Icons, and Accent Color. Grade colors support editable minimum-score thresholds, a fallback/ungraded color, saving, and reset. Class names/icons are reusable templates that can be linked to multiple district class titles; deleting a template removes its links. Long-press a course in Grades or Schedule to change its appearance. Accent colors include presets, a custom color picker, and the website's ink default. Settings persist locally in UserDefaults, including user-created names, icons, and their class-title matching links; grades and messages are not saved there. They do not modify district records. The user excluded photo and app-icon customization, so those options are not included. The sign-in screens follow the same appearance setting as the workspace.

The gradebook course rows omit the district-grade caption, and course details keep an About estimates disclosure on the course screen. Inactive/background content is covered with a plain system background without Schoolity text. These settings and UI changes compile; they still need interaction and visual verification.

The gradebook matches the website: a course-average and course-count summary above the courses (a flat panel card pairing a tinted grade ring with the exact figure), a recent assignment list across every course in the reporting period, and the last-updated time for each section. Course details show teacher, period, and room, and assignments that carry no possible points are labelled as extra credit. Grade labels use the same two decimals as the web, always with a period before them whatever region the iPhone is set to. The website's own interface elements are carried over one for one: an explicit **Refresh** control in the toolbar of the gradebook and every record screen, count badges beside "Your courses" and "Assignments", placeholder course cards while the first gradebook loads, a **Dismiss** action beside **Try again** on failures, and the **Connection details** disclosure on the privacy screen. Navigation that the website renders as a sidebar or slide-out menu (brand mark, grouped nav, avatar) is expressed through the native tab bar instead, and the website's wide-screen login index has no phone equivalent.

Every signed-in screen sits on `SchoolityBackdrop`, the system's grouped background, and every surface is a secondary grouped panel with no border or shadow of its own. Labels, separators and fills are the system's semantic colors, so Light, Dark and Increase Contrast come from iOS; the ink accent is the label color, and a reader-chosen accent replaces it. Primary actions are one filled capsule whose label is chosen for contrast with the accent — the ink by default, so the fill is black in Light Mode and white in Dark Mode with the page's background on it — and count, category and letter-grade chips use a system fill. Motion comes from a small set of named springs (reveal, value, shape) that fall back to short fades under Reduce Motion: grade figures roll to their new value with numeric transitions and rings grow into place, and a successful load lands with a success haptic. Settings adds **Appearance** (System, Light, or Dark, persisted locally; System keeps following iOS) and **Privacy & Connection**, which describes the direct district connection, the protected Keychain sign-in, and what stays in memory. Unlike the website, grades and records are not cached across launches; only preferences and hashed notification flags are written to the device.

The app icon matches the website favicon's white Georgia “S” on #111111. `AppIcon.appiconset` includes a dedicated dark Home Screen appearance with a #000000 background, selected through the catalog's luminosity appearance metadata on supported iOS versions. Both images are opaque 1024×1024 RGB PNGs; iOS supplies the rounded corner mask. Editable sources are in `Brand/AppIcon.svg` and `Brand/AppIconDark.svg`. Home Screen switching still needs simulator/device verification.

Entering the signed-in workspace preloads the profile, schedule, inbox, document listing, student information, attendance, and course history concurrently. Grades continue loading immediately. Each section shares its existing loading/cache guards with tab navigation; failed sections retain their retry states. Sign-out cancels the workspace task, and generation checks reject late responses. File contents still download when selected.

The signed-in interface keeps the Schoolity website's information order in native grouped list sections: one section per group on the system canvas, system row separators and link chevrons, tight page titles, section headings with count badges, course symbols and course scores on opposite edges, metric rows for averages and attendance totals, category and letter-grade chips, circular period markers, and icon-led information rows. A course, a record, a message, a document and Settings are native list links; the reporting period, the schedule term and the course-history filters are native menu pickers; empty lists are the system's unavailable state; and the failure card floats above its section in Liquid Glass on iOS 26. Schoolity keeps its five tabs, hypothetical tools, inbox, documents, attendance, history, and direct Account barcode. The five tab bar symbols come from one outline family (`chart.bar`, `calendar`, `tray`, `list.bullet.rectangle`, `person.crop.circle`), and the tab bar takes the system material on iOS 26 and the app's panel below it, matching the navigation bar. Student Info also links to the ID screen. Login and saved sign-in keep the workspace's dark canvas, bordered panels, ink primary action, and compact StudentVUE context. It compiles for the simulator; its screenshots and interaction still need validation.

The Add hypothetical score button is a filled capsule that takes the workspace accent (ink by default), with a label chosen for contrast against it. Data rows, forms, and the student barcode keep standard opaque surfaces. Verify both appearances, Dark Mode, and accessibility text sizes on a simulator or iPhone before release; the revamped screens compile but have not been rendered or exercised.

The login and saved-sign-in screens use the workspace's system canvas, an S brand mark, a StudentVUE district eyebrow, the Anoka-Hennepin dashboard headline, one credential card drawn as Liquid Glass (a material before iOS 26), and and a filled Sign in capsule beneath it whose label is the page's background, so it stays legible in Dark Mode. They follow the same Light, Dark, or System appearance as the workspace, so both appearances exist on the credential screens. Grades use the reader's grade colors. The barcode remains black on white. Saved sign-in starts automatically; **Sign in** remains a retry action. Grades open first; Home is removed, leaving Grades, Schedule, Inbox, Records and Account. Records groups Student Info, Attendance, Course History and Documents. Schedule can switch among the district's terms, and Course History exposes graduation progress, year/school filters, course records, and on-demand completed/in-progress subject classes. Account is the fifth tab and displays the student number, Settings and Sign out directly, with no extra navigation. Charts and local calculators retain their functions. No Pupil source code, images, branding, SwiftVue, or credential-storage dependencies are bundled.

## Build on GitHub (works from Windows)

Open the repository's **Actions → iOS IPA → Run workflow** on `main` for a manual build, or **Actions → iOS → Run workflow** for simulator checks. On pushes to `main`, the IPA workflow packages the app and runs simulator checks in parallel. It updates the [nightly prerelease](https://github.com/jacobxhoang/schoolity/releases/tag/nightly) after both succeed. Download **Schoolity.ipa** there. A manual **iOS IPA** run uploads the artifact and runs checks without publishing.

The **iOS IPA** workflow generates the Xcode project, compiles an unsigned Release archive for iPhone, and uploads the IPA artifact. The **iOS** workflow runs unit and native UI tests in parallel with packaging. Only after those tests pass does the release job publish **Schoolity.ipa** from a `main` push. If tests fail, the IPA remains available as a workflow artifact when packaging succeeds. Simulator test builds use local ad-hoc signing and simulator-only Keychain entitlements, so tests exercise real Keychain save/reopen/delete and old-entry migration rather than only mocked storage. This local simulator signature does not sign the release IPA for a physical iPhone. The rolling `nightly` tag points to the packaged commit. The nightly page and IPA download keep their URLs as new builds replace the asset. The app's build number follows the workflow run number.

Pull requests run only the **iOS** checks. Manual **iOS IPA** runs upload an artifact and run checks without publishing; manual **iOS** runs perform checks only. Build and test jobs have read-only repository access; only the main-branch nightly job in **iOS IPA** receives permission to publish a release. No Apple credentials or repository secrets are needed.

The release IPA does not expire with Actions artifacts. The workflow's IPA artifact is kept for seven days; it is the same file published from `main` pushes. Test evidence is retained for one day only on failure, or when **Keep simulator screenshots and test results for one day** is checked for a manual run. No simulator ZIP or archive ZIP is published.

### SideStore, Feather, and AltStore

Every published nightly replaces the entry for the rolling IPA in [`app.json`](../app.json). Add this URL as a source in SideStore, Feather, or AltStore:

```
https://raw.githubusercontent.com/jacobxhoang/schoolity/main/app.json
```

The newest build is first in the list, and each entry points at its release IPA with its version, build number, size, and SHA-256. The IPA stays unsigned, so the sideloading app signs it with your own certificate during install.

The IPA is **unsigned** and requires Apple signing before installation; downloading it alone will not install it on an iPhone. The workflow uses GitHub-hosted macOS runner minutes; availability follows your account's Actions allowance.

## Student ID

Open the **Account** tab to immediately see the district-provided student number and a black-on-white Code 128 barcode. The value stays text to preserve leading zeros. Summary/detail profile data is combined, using explicit district student-number fields; account usernames, GUIDs, and child indexes are never substituted. If no ID is supplied, the app shows an unavailable state with Retry. Profile and ID data remain in memory and clear when the app locks or signs out.

The barcode uses Core Image at integer pixel scales with quiet zones. An automated Vision decoding test checks the exact encoded value. This is a Schoolity display of district data, not a district-issued credential; live Anoka ID-field compatibility and campus scanner acceptance still need private verification. No student photo or manually invented ID is included.

## Open in Xcode

`ios/Schoolity.xcodeproj` is part of this workspace, so the app opens and runs with no setup: choose the `Schoolity` scheme, pick an iPhone simulator, and press Run. Its sources are a synchronized folder group, which means a Swift, asset, or resource file added under `Schoolity/` joins the target without a project change.

The project on disk mirrors `project.yml`, so a fresh clone opens and runs without XcodeGen. Regenerate it after changing the spec. On a Mac with Xcode and Homebrew:

```sh
brew install xcodegen
cd ios
xcodegen generate
open Schoolity.xcodeproj
```

Choose the `Schoolity` scheme and an iPhone simulator, then Run. For an actual iPhone, choose your Apple development team under **Signing & Capabilities** and a bundle identifier you own. Xcode manages signing for local device builds. Distribution through TestFlight or the App Store requires Apple Developer membership and App Store Connect setup; these are not configured here.

Two differences from the project CI generates, both deliberate: the project on disk has the app target only, so the unit and UI tests run from the generated one, and it uses Xcode's generated Info.plist, so the background-refresh identifiers declared in `project.yml` live in the CI project. Foreground graded-assignment checks run either way.

`project.yml` stays the source of truth: CI regenerates the project from it before every build, so a change to the spec needs the same regeneration locally. The app targets iPhone (also runs in iPhone compatibility mode on iPad); it does not claim a separate iPad layout.

## Direct district connection and privacy

The iOS app connects directly to `https://synergyportal.anoka.k12.mn.us`. It does not contact Vercel, Redis, or the Schoolity web server. Internet access to StudentVUE is still required. Authentication, protected saved sign-in, resource loading, parsing, file downloads, and hypothetical calculations run on the device. The website retains its existing server architecture.

The app uses the district mobile API for grades, profile, schedule, attendance, inbox, and documents. The district web cookie loads complete student information, course history, and subject details. A browser-cookie failure stays local to that feature and does not expire the mobile token. File downloads check the authenticated student's document/inbox listing first. Redirects are refused; credentials and tokens are sent only to the fixed HTTPS district host. No third-party analytics or server credentials are included.

The district token, expiration, and browser cookie are stored in device-only Keychain storage. Devices with a passcode can also save credentials under user-presence protection so successful local authentication can renew expired sessions. Passwords are absent from the active in-memory session and never persisted on devices without a passcode. Explicit sign-out discards all local authentication secrets; a previously issued district token expires according to district policy. Temporary downloads use complete file protection and clear on sign-out.

Older Schoolity server sessions cannot be used directly with StudentVUE. After Face ID, saved credentials migrate by signing in directly. Installations with only an old session cookie need to enter their school credentials once. The app never sends an old Schoolity cookie as a district token.

The app ships a local JavaScriptCore parser bundle derived from the same pure data/HTML parsers used by the website. It does not load JavaScript remotely or execute district page scripts. HTML parsing uses parse5 and entities; their licenses ship in `Resources/ThirdPartyNotices.txt`. No web view or third-party Swift dependency is required. To regenerate after parser changes, run `npm ci` then `npm run ios:parser` from the repository root and commit `ios/Schoolity/Resources/`. CI checks that the shipped bundle matches its source. Xcode builds use the committed bundle and do not need Node or a running server.

Estimates never write to school records. Hypothetical changes last only while the course screen is open. Live district compatibility and Face ID behavior still require private testing on a signed iPhone.

## Graded assignment notifications

Enable **Account → Settings → Notifications → Graded assignments** and allow iOS notification permission. Existing assignments establish a silent baseline. Subsequent ungraded-to-graded assignments (including zero scores) and newly published graded assignments generate one local alert with the course, assignment, and score. Hypothetical and excluded assignments never notify. Account and reporting-period baselines are separate; repeated refreshes, score corrections, and temporary omissions do not repeat an alert. Disabling clears the baseline and pending/delivered alerts; signing out clears alerts and cancels background requests.

While the app is active, checks run every two minutes against the current district reporting period, independently of the period being viewed. iOS background app refresh can also check using the active in-memory district session. It is opportunistic, not real-time push: iOS chooses timing, and Background App Refresh settings, Low Power Mode, session expiry, or app termination can stop checks. A new process never bypasses Face ID to read credentials; reopen and unlock Schoolity to resume. No Vercel or notification server is used.

Only hashed assignment/account/period identifiers and previously-graded flags are persisted for duplicate detection, with file protection until the first device unlock. Course names, assignment names, and scores are not written to this baseline. Alert content is managed by iOS under the student's notification/preview settings. Notification delivery and background timing still need verification on a signed physical iPhone.

## Verification

Unit coverage includes points/weighted calculations, excluded and ungraded work, zero and extra credit, category redistribution, target scores, chronology, decoded API models, session expiry, and filename safety. UI tests use original synthetic records in DEBUG builds only; Release has no test/demo entry point. Tests cover login gating, gradebook/chart navigation, hypothetical editing, collapsed messages/senders, schedule, documents, student information, account, and light/dark screenshots. Unit coverage also decodes the term-aware schedule, student information, course history, attendance and subject-detail payloads. At the largest accessibility text size in Dark Mode, screenshots cover Login, the gradebook, course details, Schedule, and the Records screens; the Schedule and Records captures also run at the default size.

Successful compilation and fixture tests do not verify real district credentials, live files, physical-device behavior, or App Store readiness. Real-account compatibility should be checked privately on a signed device build.

Saved-sign-in tests inject a local-authentication provider and server client to check success, cancellation, migration, unavailable authentication, expiry/revocation, logout, and background races without real credentials. DEBUG UI fixtures exercise the saved-sign-in screen and password fallback in light/dark appearances; they do not simulate an actual Face ID scan or prove hardware Keychain authentication. Verify Face ID permission, recognition, cancellation, and passcode fallback on a signed iPhone build.
