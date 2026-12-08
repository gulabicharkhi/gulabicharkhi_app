# Gulabi Charkhi - iOS Setup (Mac + Xcode required)

1. Replace your project's `ios/` folder with the `ios/` folder from this zip. `lib/`, `pubspec.yaml` and the backend need no change.
2. Firebase Console > Project Settings > iOS app (bundle id `com.example.gulabiCharkhi`) > download `GoogleService-Info.plist`.
   Open `ios/Runner.xcworkspace` in Xcode and drag it into the Runner folder (tick "Copy items if needed", target Runner).
3. Push notifications: Firebase Console > Project Settings > Cloud Messaging > Apple app configuration > upload your APNs Auth Key (.p8) from developer.apple.com (Keys). Without this, iOS push will NOT arrive.
4. Xcode > Runner target > Signing & Capabilities: choose your Team. "Push Notifications" and "Background Modes" (Remote notifications) should show up from the entitlements/Info.plist - add them with "+ Capability" if missing.
5. Terminal:
   flutter clean && flutter pub get
   cd ios && pod install --repo-update   (only if Flutter creates a Podfile)
   cd .. && flutter run   (use a REAL iPhone: camera/QR and push do not work on the simulator)
6. Release: for `aps-environment` change `development` to `production` in Runner.entitlements (Xcode Archive does this automatically with automatic signing).

Before App Store submission:
- Change the bundle id from `com.example.*` to your own, then add a new iOS app in Firebase and re-run `flutterfire configure`.
- Apple rule 3.1.1: paid subscriptions for digital features must use In-App Purchase. Your payment_screen (UPI/card) can get the app rejected.
- Apple rule 5.1.1(v): apps with account creation must offer in-app account deletion. I did not find one.
