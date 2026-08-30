# Firebase Authentication setup

Axis uses Firebase Authentication for Apple and Google identity. Authentication
restores the signed-in user, while scans and preferences remain local and are
partitioned by the Firebase user ID.

**None of this is needed to develop.** Without `GoogleService-Info.plist` a
debug build signs in to a local development account, so every tab is reachable
with no Firebase project at all. Dropping a real plist into the target switches
back to real Apple and Google sign-in with no code change; the development
account is compiled out of release builds entirely. Follow this document when
you need real identity -- a device build, a TestFlight build, or testing
account linking and deletion against a real provider. Firebase's client values identify the project and
are not server secrets, but this repository keeps environment-specific client
configuration out of source control. Never commit Apple private keys or other
provider secrets.

## Firebase console

1. Create or select a Firebase project.
2. In **Authentication > Sign-in method**, enable Google and Apple.
3. Register an Apple app with the exact bundle identifier
   `com.festyve.AxisFitness`.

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

The plist is gitignored and never committed. A debug build without it signs in
to the local development account instead; a release build without it shows the
provider buttons disabled with an explanatory message.

## Verification

```sh
make verify
```

Real identity cannot be exercised in the simulator against a development
account, so before release, on a real device with the real plist:

- Sign in with each provider, and cancel each one part-way.
- Relaunch and confirm the session restores.
- Connect the second provider under **You > Ways to sign in**, and confirm the
  history is the same history rather than a new empty one.
- Attempt to connect a provider that is already its own Axis account, and
  confirm Axis refuses and explains rather than stranding that history.
- Revoke the session from another device and confirm the app signs out on
  foreground rather than at next launch.
- Sign out, then sign in again, and confirm the history is still there.
- Delete the account and confirm the directory, the keychain items, the budget
  ledger and the diagnostics are all gone.
- Switch between two accounts with different local data and confirm neither can
  read the other's.

Useful official references:

- [Add Firebase to an Apple project](https://firebase.google.com/docs/ios/setup)
- [Google sign-in on Apple platforms](https://firebase.google.com/docs/auth/ios/google-signin)
- [Apple sign-in on Apple platforms](https://firebase.google.com/docs/auth/ios/apple)
- [Google sign-in on the web](https://firebase.google.com/docs/auth/web/google-signin)
- [Apple sign-in on the web](https://firebase.google.com/docs/auth/web/apple)
