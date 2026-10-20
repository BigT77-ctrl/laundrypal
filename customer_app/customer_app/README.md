# Customer App

Customer-facing Flutter application for LaundryPal. This project is intended to power the mobile experience for customers who want to explore laundry services, place orders, and track their requests from pickup to delivery.

## Overview

This repository contains the Flutter client for the customer app. It is set up as a multi-platform Flutter project, so the same codebase can be run on:

- Android
- iOS
- Web
- Windows
- macOS
- Linux

## Tech Stack

- Flutter
- Dart
- Material 3

## Project Status

The app is currently in an early-stage scaffold. The codebase is ready for local development and expansion as customer workflows are implemented.

## Getting Started

### Prerequisites

Make sure you have the following installed:

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- Dart SDK (included with Flutter)
- An editor such as VS Code or Android Studio
- A connected device, emulator, or simulator

### Installation

1. Clone the repository.
2. Open the project folder.
3. Install dependencies:

```bash
flutter pub get
```

### Run the App

```bash
flutter run
```

### Run Tests

```bash
flutter test
```

## Project Structure

```text
lib/        Application source code
test/       Widget and unit tests
android/    Android platform files
ios/        iOS platform files
web/        Web platform files
windows/    Windows platform files
macos/      macOS platform files
linux/      Linux platform files
```

## Useful Flutter Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Next Steps

Typical areas to build next for this app include:

- Authentication and customer profiles
- Service catalog and pricing
- Cart or booking flow
- Order tracking
- Notifications and status updates
- Payment integration

## Support

If you are contributing to this app, use the standard Flutter workflow:

1. Pull the latest changes
2. Run `flutter pub get`
3. Validate with `flutter analyze` and `flutter test`
4. Launch with `flutter run`
