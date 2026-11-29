# Schoolity

Schoolity is an independent dashboard for Anoka-Hennepin students. Sign in
with your district StudentVUE account to view grades, schedules, attendance,
course history, inbox messages, and school documents. The gradebook shows the
district grade alongside Schoolity's estimate and lets you try hypothetical
scores without changing district records.

## Find your way around

| Path                                                       | What it contains                                              |
| ---------------------------------------------------------- | ------------------------------------------------------------- |
| [`src/`](src/)                                             | SvelteKit web app, district adapters, and server routes       |
| [`tests/`](tests/)                                         | Web tests for grades, authentication, and district data       |
| [`ios/`](ios/README.md)                                    | SwiftUI iPhone app, Xcode setup, signing, and simulator tests |
| [`.github/workflows/`](.github/workflows/)                 | Web checks, iOS tests, and unsigned IPA releases              |
| [`docs/deployment.md`](docs/deployment.md)                 | Vercel setup, environment variables, and deployment checks    |
| [`docs/push-notifications.md`](docs/push-notifications.md) | Optional iOS push service and activation requirements         |
| [`PRODUCT.md`](PRODUCT.md) and [`DESIGN.md`](DESIGN.md)    | Product scope and interface guidance                          |

## Run the web app

Use Node.js 22.18 or newer in the 22.x release line.

```sh
npm ci
npm run dev
```

Open [http://127.0.0.1:5180](http://127.0.0.1:5180) and sign in with your
StudentVUE account. Schoolity connects to the
[Anoka-Hennepin district portal](https://synergyportal.anoka.k12.mn.us).

```sh
npm run format:check
npm run check
npm test
npm run build
```

For a local production run, build the app and run `npm start` with
`HOST=127.0.0.1`, `PORT=5180`, and `ORIGIN=http://127.0.0.1:5180`.

Use `npm run format` to format supported files. If shared district parsing
changes, rebuild the bundled iOS parser with `npm run ios:parser`. Web CI
checks that the generated resources are current.

## Run or install the iPhone app

Open `ios/Schoolity.xcodeproj` in Xcode for simulator development. See the
[iPhone build guide](ios/README.md) for generating the XCTest targets and
signing builds for a device.

On pushes to `main`, **iOS IPA** packages the unsigned app and runs simulator
tests in parallel. It updates the [nightly prerelease](https://github.com/jacobxhoang/schoolity/releases/tag/nightly)
after both succeed. SideStore, Feather, and AltStore users can add the
[app source](app.json).

## Accounts and privacy

Every school-data request requires a session. When you return with a saved
sign-in, the web app shows an opening state while it restores your session. It
opens the sign-in form if your credentials are needed.

On the web, **Keep me signed in** stores an encrypted copy of the district
credentials on the server for up to 30 days. The browser receives an
HTTP-only session cookie. It caches your name and last gradebook for up to
seven days and shows them after the session is verified. Signing out clears
those caches and revokes the saved sign-in and its linked sessions. Other
school records stay in page memory. A hosting operator can access credentials
and data while forwarding requests and can decrypt saved sign-ins if they
control the encryption key.

The iPhone app can keep credentials in the device Keychain, protected by
Face ID, Touch ID, or a passcode. See the [iPhone privacy notes](ios/README.md)
for details.

## What to verify with a district account

Schoolity's grade estimates can differ from district policies. The inbox
shows up to 50 messages and supports reading and attachment downloads. The
document, attachment, attendance, and course-history adapters have fixture
coverage and still need live-account verification. Calendar subscriptions,
two-way calendar sync, and offline access to the full workspace are outside
the current scope.

## Design records and licensing

The local `/design` route shows the evaluation and critique history from
[`.impeccable/`](.impeccable/) in development. Keep product briefs, design
decisions, and critique history in version control.

Schoolity is an independent implementation. No source code, assets, or
branding is imported from Student or GradeCompass. The implementer previously
inspected those projects. No project license has been selected. Third-party
dependencies retain their own licenses.
