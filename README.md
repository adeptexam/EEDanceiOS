# EE Dance — iOS (Xcode)

Full SwiftUI port of the EE Dance Android app. Same studio palette, four tabs, and the live API at `https://api.eedanceco.com`.

## Open in Xcode 27.3

1. Unzip this folder.
2. Double-click `EEDance.xcodeproj`.
3. Select the **EEDance** target → **Signing & Capabilities**.
4. Choose your Apple Team. If `com.eedance.app` is already registered to another account, change the bundle identifier.
5. Pick an iPhone simulator or a connected device and press Run.

Deployment target is iOS 17. No third-party packages.

## Archive for App Store / TestFlight

1. Set the scheme to **EEDance** and the destination to **Any iOS Device (arm64)**.
2. **Product → Archive**.
3. In the Organizer, **Distribute App** → App Store Connect or Ad Hoc.

Version is 6.0 (build 6), matching the Android release.

## What is included

- Courses, lesson playback, and member/paid gating
- Galleries with photos, videos, Drive and Dropbox links
- Studio events, journal, and contact form
- Account: sign in, register, profile, password, sign out
- Staff user-role editor when the signed-in account is admin, staff, or super admin
- Membership plans with Square checkout (`/api/v1/payments/square/checkout`), falling back to the website checkout
- Keychain session and refresh-token retry
