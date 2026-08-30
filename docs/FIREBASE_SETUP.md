# Firebase Authentication setup

Axis uses Firebase Authentication for Apple and Google identity. Authentication
restores the signed-in user, while scans and preferences remain local and are
partitioned by the Firebase user ID.

The app deliberately shows a clear "sign-in is not configured" state when the
configuration below is absent. Firebase's client values identify the project and
are not server secrets, but this repository keeps environment-specific client
configuration out of source control. Never commit Apple private keys or other
provider secrets.

## Firebase console

1. Create or select a Firebase project.
2. In **Authentication > Sign-in method**, enable Google and Apple.
3. Register a web app and an Apple app.
4. Register the Apple app with the exact bundle identifier
   `com.festyve.AxisFitness`.
5. Add every deployed web hostname under **Authentication > Settings >
   Authorized domains**. Add the local development hostname you actually use as
   well; new Firebase projects may not authorize `localhost` automatically.

## Web configuration

Copy `.env.example` to an untracked local environment file and set the public
Firebase web-app values:

```dotenv
VITE_FIREBASE_API_KEY=...
VITE_FIREBASE_AUTH_DOMAIN=your-project.firebaseapp.com
VITE_FIREBASE_PROJECT_ID=your-project
VITE_FIREBASE_APP_ID=...
```

These values identify the Firebase client; access control still belongs in
Firebase Authentication and its authorized-domain configuration. Do not put
Apple private keys or other server credentials in `VITE_*` variables.

For Apple web sign-in, create an Apple Services ID and configure Firebase's
handler URL as its return URL:

```text
https://your-project.firebaseapp.com/__/auth/handler
```

Then provide the Apple Team ID, key ID, and private key in Firebase's Apple
provider settings.

## iOS configuration

1. Download `GoogleService-Info.plist` for the Firebase Apple app whose bundle
   identifier is `com.festyve.AxisFitness`.
2. Add it to `ios/Axis/Resources/GoogleService-Info.plist` and ensure it belongs
   to the Axis application target.
3. Replace the `GOOGLE_REVERSED_CLIENT_ID` placeholder in `ios/project.yml` with
   the plist's `REVERSED_CLIENT_ID`, regenerate/update the Xcode project, and
   confirm the resulting value appears under the target's URL Types.
4. Enable **Sign in with Apple** for the App ID in the Apple Developer portal
   and for the Axis target. Refresh the provisioning profile after changing the
   capability.
5. Confirm the target uses `ios/Axis/Resources/Axis.entitlements` and contains
   `com.apple.developer.applesignin`.

The checked-in project can compile without the plist so contributors can work
without Firebase client configuration. Provider buttons remain disabled with an
explanatory message until a valid plist is present.

## Verification

Run the local checks:

```sh
npm run verify
xcodebuild -resolvePackageDependencies -project ios/Axis.xcodeproj -scheme Axis
xcodebuild -project ios/Axis.xcodeproj -scheme Axis \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/axis-auth-derived \
  CODE_SIGNING_ALLOWED=NO build
```

Before release, exercise both providers on a real device and on the production
web hostname. Also verify restoration after relaunch, cancellation, sign-out,
account deletion, and switching between two accounts with different local data.

Useful official references:

- [Add Firebase to an Apple project](https://firebase.google.com/docs/ios/setup)
- [Google sign-in on Apple platforms](https://firebase.google.com/docs/auth/ios/google-signin)
- [Apple sign-in on Apple platforms](https://firebase.google.com/docs/auth/ios/apple)
- [Google sign-in on the web](https://firebase.google.com/docs/auth/web/google-signin)
- [Apple sign-in on the web](https://firebase.google.com/docs/auth/web/apple)
