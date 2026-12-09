# COMS — Cable Operator Management System

A Flutter mobile app for a single cable / set-top box operator built with a normalized **Riverpod** state store (`flutter_riverpod`), **Cloud Firestore** (`cloud_firestore`), **`fl_chart`**, and Material 3 UI.

## Features
- **Home (Insights):** Total collected revenue (Cash & UPI), editable operational expenses with Net Profit/Loss, 6-month revenue bar chart, Best-Seller Plans ranking, Overdue & Expired alerts, New Payment flow, and Excel (`.xlsx`) / PDF (`.pdf`) report export.
- **Customers & Profile:** Searchable/filterable subscriber list (`All`, `Overdue`, `Overpaid`, `Active`, `Expired`), multi-cycle subscriptions, automatic/manual payment entry, full plan & payment history, and customer deletion.
- **Plans & Local Brochures:** Create and edit plans (HD/Non-HD channels, price, cycle days) without affecting historical payment snapshots, plus local phone-storage PDF/image brochure attachments and an in-app viewer.

---

## Setup Required Before Running or Building

> **Important:** Backend and Firebase configuration files (`lib/firebase_options.dart`, `firebase.json`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`) are intentionally excluded via `.gitignore`. You must connect your own Firebase project before the app will compile and run against Firestore.

### 1. Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.13.7`)
- [Firebase CLI](https://firebase.google.com/docs/cli) (`npm install -g firebase-tools`)
- FlutterFire CLI:
  ```bash
  dart pub global activate flutterfire_cli
  ```

### 2. Configure Your Firebase Project
1. Create a project in the [Firebase Console](https://console.firebase.google.com/).
2. Go to **Build → Firestore Database → Create database**.
3. Open **Firestore Database → Rules**, publish rules allowing access to `plans`, `customers`, `payments`, and `settings/operator`:
   ```javascript
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /plans/{planId} { allow read, write: if true; }
       match /customers/{customerId} { allow read, write: if true; }
       match /payments/{paymentId} { allow read, write: if true; }
       match /settings/operator { allow read, write: if true; }
       match /{document=**} { allow read, write: if false; }
     }
   }
   ```
   *(For production deployments, add Firebase Authentication and require `request.auth != null`.)*

### 3. Install Dependencies & Generate Firebase Config
Run inside the project root:

```bash
flutter pub get
firebase login
flutterfire configure
```

Select your Firebase project and target platforms (`android` / `ios`). This generates `lib/firebase_options.dart`, `firebase.json`, and `android/app/google-services.json` locally.

### 4. Run, Test & Build
```bash
flutter test
flutter run
flutter build apk --release
```

> **First-Launch Sample Data:** When launched against an empty Firestore database, the app automatically seeds sample plans, customers, and payments (`settings/operator` with `seeded: true`). To start with an empty ledger, create `settings/operator` (`seeded: true`, `operationalExpenses: 0`) in Firestore before opening the app.
