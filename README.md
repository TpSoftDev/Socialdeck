# Socialdeck

A multiplayer mobile card game built with Flutter where players use photos from their camera roll to create playable cards and compete in game sessions.

## Tech Stack

- **Flutter/Dart** (SDK 3.7.2+)
- **Riverpod** (State Management with code generation)
- **Firebase** (Authentication, Firestore, Storage)
- **GoRouter** (Navigation)
- **Widgetbook** (Design System Documentation)

## Prerequisites

Before setting up the project, ensure you have the following installed:

### Required
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.7.2 or higher)
- [Git](https://git-scm.com/downloads)
- IDE: [VS Code](https://code.visualstudio.com/) or [Android Studio](https://developer.android.com/studio)

### Android Development
- [Android Studio](https://developer.android.com/studio)
- Android SDK (minimum SDK 23)
- Java 11 or higher
- Android emulator or physical device

### iOS Development (macOS only)
- [Xcode](https://developer.apple.com/xcode/)
- [CocoaPods](https://cocoapods.org/) (`sudo gem install cocoapods`)
- iOS Simulator or physical device

## Getting Started

### 1. Clone the Repository

```bash
git clone https://github.com/TpSoftDev/Socialdeck.git
cd Socialdeck
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Generate Code (Required)

This project uses Riverpod code generation. You **must** run this step or the app won't compile:

```bash
flutter pub run build_runner build
```

This generates `lib/config/routes/routes.g.dart` from Riverpod annotations.

**Note:** Re-run this command whenever you modify `@riverpod` providers.

### 4. Platform-Specific Setup

#### iOS (macOS only)

```bash
cd ios
pod install
cd ..
```

#### Android

No additional setup required. Dev Firebase config is already included.

### 5. Run the App

```bash
flutter run
```

Make sure you have an emulator running or a physical device connected.

## Firebase Configuration

This project uses two Firebase projects:

| Environment | Project ID | Purpose |
|---|---|---|
| **Dev** | `socialdeck-dev` | All development work — safe to experiment |
| **Prod** | `socialdeck-prod` | Beta/production — real users only |

### Dev Setup (all developers)

The dev config files are committed to the repository — no extra steps needed:
- `lib/firebase_options.dart` — Flutter Firebase initialization
- `android/app/google-services.json` — Android Firebase config
- `ios/Runner/GoogleService-Info.plist` — iOS Firebase config

All configs point to `socialdeck-dev` by default. This is intentional — developers always work against dev.

### Prod Config Files

Prod config files are **not committed** to the repository. They must be obtained securely from the project owner (`socialdeck.development@gmail.com`) when needed for release builds.

### Firebase Project Access

Request Editor access to `socialdeck-dev` from the project owner if you don't have it. Access is managed at [console.firebase.google.com](https://console.firebase.google.com).

## Widgetbook (Design System Documentation)

This project includes Widgetbook for viewing and testing design system components.

### Setup Widgetbook

```bash
cd widgetbook
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### Run Widgetbook

```bash
flutter run -d chrome
```

Widgetbook automatically deploys to GitHub Pages when changes are pushed to `main` branch (see `.github/workflows/deploy_widgetbook.yml`).

## Project Structure

```
lib/
├── config/          # App configuration (routes, constants)
├── design_system/   # Design tokens and reusable components
├── features/        # Feature modules (onboarding, decks, etc.)
│   └── [feature]/
│       ├── data/    # Data layer (repositories, API calls)
│       ├── domain/  # Domain layer (models, state)
│       └── presentation/ # UI layer (pages, widgets)
├── shared/          # Shared providers and utilities
└── test_pages/      # Test/development pages
```

### Architecture

This project follows **Clean Architecture** principles:
- **Feature-based organization** - Each feature is self-contained
- **Separation of concerns** - Data, domain, and presentation layers
- **Design system** - Token-based design system created from Figma

## Development Workflow

### Code Generation

After modifying any `@riverpod` providers, regenerate code:

```bash
flutter pub run build_runner build
```

Or use watch mode for automatic regeneration:

```bash
flutter pub run build_runner watch
```

### Code Style

- Follow the coding style guide in `docs/policies/CODING_STYLE_GUIDE.md`
- Every file should have a header comment block
- Use `SDeck` prefix for design system components
- Match Figma variable names exactly

### Running Tests

```bash
flutter test
```

## Common Issues & Troubleshooting

### App won't compile after cloning

**Solution:** Run code generation:
```bash
flutter pub run build_runner build
```

### iOS build fails

**Solution:** Make sure CocoaPods are installed and up to date:
```bash
cd ios
pod install
cd ..
```

### Firebase errors

**Solution:** Verify Firebase config files exist:
- `lib/firebase_options.dart`
- `android/app/google-services.json` (Android)
- `ios/Runner/GoogleService-Info.plist` (iOS)

### Widgetbook won't run

**Solution:** Make sure you're in the widgetbook directory and have run build_runner:
```bash
cd widgetbook
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

## Verification

To verify your setup is working:

1. ✅ Run `flutter doctor` - Should show no critical issues
2. ✅ Run `flutter pub get` - Should complete without errors
3. ✅ Run `flutter pub run build_runner build` - Should generate files
4. ✅ Run `flutter run` - App should launch on emulator/device
5. ✅ Navigate through onboarding flow - Should work end-to-end

## Documentation

- **Coding Standards:** `docs/policies/CODING_STYLE_GUIDE.md`
- **Design System Process:** `docs/policies/DESIGN_SYSTEM_REFACTOR_PROCESS.md`
- **Figma Integration:** `docs/cursor/Figma Integration Rules.md`
- **Project Plans:** `docs/plans/`

## Contributing

1. Create a feature branch from `main`
2. Make your changes following the coding standards
3. Run code generation if you modified `@riverpod` providers
4. Test your changes
5. Submit a pull request

## Resources

- [Flutter Documentation](https://docs.flutter.dev/)
- [Riverpod Documentation](https://riverpod.dev/)
- [Firebase Documentation](https://firebase.google.com/docs)
- [GoRouter Documentation](https://pub.dev/packages/go_router)


## Real Firebase multiplayer testing (4–8 players)

Build normally with `flutter run` (debug, socialdeck-dev). No teammate setup
script or account file is needed. Remove any old `SOCIALDECK_TEST_ACCOUNTS`
Dart define to use the shared pool.

Sign in with your authorized development account, then open
**Profile → Dev Tools → Prompt'd Dev → Host Lobby Test**:

1. Choose 4–8 players and press **Start fresh at Home**.
2. The backend reserves free players from a pool of 20 in round-robin order,
   skipping accounts already in use. It leaves their old parties and preserves
   their decks. If there are not enough free players, wait or choose fewer.
3. Create a party as Host, then switch players at the top to join by code,
   choose cards, and ready up. Shared game timers keep running.
4. **Resume switcher** keeps the current reservation and player order.
5. **Finish testing** releases your players and signs out. Sign back in with
   your own account to start another session.

Active reservations renew every minute; abandoned ones expire after 30 minutes.
These are shared test accounts: decks and photos stay with the account and may
be seen by the next tester. Normal accounts are not modified. AI calls use the
normal project billing settings. Selection is 20 seconds; voting is 15 seconds.

The optional personal-account workflow remains available through
`node tool/setup-test-players.mjs`, using its printed build command. That mode
is separate from the shared pool. See [shared pool details](docs/shared-test-players.md).
