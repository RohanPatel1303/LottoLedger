# Sales Report App 📊

A Flutter mobile app to track daily scratch-off lottery ticket sales.

---

## Features

- **Auto-populated opening numbers** – Today's opening is automatically set from yesterday's closing number (zero manual work)
- **Live sales preview** – See ticket count and dollar total update as you type
- **Wraparound support** – If closing < opening, the app correctly calculates across a new book (e.g. open at 7, close at 2 on a 1–8 lot = 3 tickets sold)
- **Editable lot prices** – Change ticket prices anytime from Settings
- **History view** – Expandable daily records with all-time totals and averages

---

## Lot Configuration

| Lot   | Range | Price      |
|-------|-------|------------|
| Lot 1 | 1–44  | Set in app |
| Lot 2 | 1–52  | Set in app |
| Lot 3 | 1–8   | Set in app |

---

## Sales Formula

```
Sales = (Closing # – Opening #) × Ticket Price
```

**With new book (wraparound):**
```
Sales = (Max # – Opening #  +  Closing #) × Ticket Price
```

Example – Lot 3 (max=8): Open at 7, close at 2
→ (8 − 7) + 2 = 3 tickets sold

---

## Setup Instructions

### Prerequisites
- Flutter SDK 3.x installed
- Android Studio or Xcode (for device/emulator)

### Steps

```bash
# 1. Navigate to project folder
cd sales_report_app

# 2. Get dependencies
flutter pub get

# 3. Run on device or emulator
flutter run
```

### Build APK (Android)
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Build IPA (iOS)
```bash
flutter build ios --release
```

---

## Project Structure

```
lib/
├── main.dart                    # App entry point & theme
├── models/
│   ├── lot.dart                 # Lot data model
│   └── daily_record.dart        # Daily record + sales calculations
├── services/
│   └── storage_service.dart     # SharedPreferences persistence
└── screens/
    ├── home_screen.dart          # Dashboard with today's summary
    ├── daily_entry_screen.dart   # Enter closing numbers
    ├── settings_screen.dart      # Edit lot prices
    └── history_screen.dart       # Past records & totals
```

---

## Future Additions (Planned)
- Lottery numbers section
- Cash/register totals
- PDF export
- Weekly/monthly charts
