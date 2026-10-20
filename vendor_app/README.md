# LaundryPal Vendor App

The Flutter vendor workspace for LaundryPal laundry partners. It provides a starting point for managing incoming customer orders, service availability, store earnings, and business details.

## Current prototype

- **Overview:** revenue and order metrics, order activity, and store availability toggle
- **Orders:** filter by status, review order details, and advance an order through its workflow
- **Services:** review sample service pricing, pause or enable services, and add a service
- **Earnings:** sample balance, payout date, and transaction history
- **Business profile:** sample store details and account settings entry points

The app currently uses in-memory sample data. Changes are not persisted, and there is no authentication, backend/API connection, or real payment processing yet.

## Run locally

Prerequisites: Flutter SDK and an emulator, simulator, or supported device.

From this project directory:

```bash
flutter pub get
flutter run
```

## Validate

```bash
flutter analyze
flutter test
```

## Project layout

```text
lib/main.dart       Vendor app UI and sample interactions
test/               Widget tests
android/            Android platform project
ios/                iOS platform project
web/                Web platform project
windows/            Windows platform project
macos/              macOS platform project
linux/              Linux platform project
```
