# RRB Course App

RRB Exam Preparation Education App built with Flutter.

## Getting Started

### Windows (PowerShell)

PowerShell uses `;` instead of `&&` to chain commands:

```powershell
cd c:\RRB
flutter pub get; flutter run
```

Or use the helper script:

```powershell
.\scripts\run.ps1 get      # flutter pub get
.\scripts\run.ps1 analyze  # pub get + analyze
.\scripts\run.ps1 run      # flutter run
```

### VS Code / Cursor Tasks

Press `Ctrl+Shift+B` to run default task (Flutter Run), or `Ctrl+Shift+P` → "Tasks: Run Task" to pick:

- **Flutter: Pub Get** - Install dependencies
- **Flutter: Analyze** - Run static analysis
- **Flutter: Pub Get + Analyze** - Both
- **Flutter: Run** - Run the app

### Direct Commands

```powershell
# Single commands
flutter pub get
flutter analyze
flutter run

# Chained (use ; not &&)
flutter pub get; flutter analyze
```

### Terminal / build issues

- **PowerShell**: Use `;` to chain commands, not `&&` (e.g. `cd c:\RRB; flutter run`).
- **Gradle daemon crash**: If you see "Gradle build daemon disappeared unexpectedly", stop daemons and retry:
  ```powershell
  cd c:\RRB\android; .\gradlew --stop
  cd c:\RRB; flutter run
  ```
- **Device not found**: Run `flutter devices` and use the correct device id, or run without `-d` to pick from the list.
- **Run on Windows/Chrome**: If the Android device is disconnected, use `flutter run -d windows` or `flutter run -d chrome`.
