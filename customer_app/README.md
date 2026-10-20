# LaundryPal Customer App

The customer-facing Flutter app for LaundryPal. The current build is an early UI prototype featuring a home screen for discovering laundry services.

## Current Features

- LaundryPal home screen with service cards for Wash & Fold, Ironing, Dry Cleaning, and Pickup
- Introductory pickup and delivery information
- Empty-state display for customer orders
- Booking button with a placeholder message
- Live order tracking with an OpenStreetMap map and simulated rider position updates

Booking, full order management, customer accounts, payments, and backend-connected
live tracking are not implemented yet. The live tracking screen currently uses
sample order and rider-location data.

## Tech Stack

- Flutter
- Dart
- Material 3

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- An Android/iOS device or emulator, or a supported desktop/web target

### Install dependencies

Run these commands from the project root:

```bash
flutter pub get
```

### Run the app

```bash
flutter run
```

### Analyze and test

```bash
flutter analyze
flutter test
```

## Project Structure

```text
lib/        Flutter application source
test/       Widget tests
android/    Android platform project
ios/        iOS platform project
web/        Web platform project
windows/    Windows platform project
macos/      macOS platform project
linux/      Linux platform project
```

## Development Notes

The app entry point and current home screen are in `lib/main.dart`. The widget test in `test/` verifies that the app starts without errors.