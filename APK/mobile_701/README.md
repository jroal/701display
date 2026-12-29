# mobile_701

A new Flutter project.

## 7" tablet emulator demo

The virtual device approximates the [Carpuride W702 Plus](https://carpuride.com/collections/motorcycle-7-inch-series/products/carpuride-w702-plus-motorcycle-stereo-supports-app-installation): 7", 1024×600 landscape, Android 12, 8 cores, 4 GB RAM, Google Play. The 160 dpi density is an assumption; the vendor does not publish it. Brightness, GPS, cameras, the handlebar controller and vendor UI are not emulated.

Create it once (requires the Android 31 Google Play x86_64 system image):

```powershell
avdmanager create avd -n Carpuride_W702_Plus_API_31 -k "system-images;android-31;google_apis_playstore;x86_64" -d "7in WSVGA (Tablet)"
```

Then set these values in `%USERPROFILE%\.android\avd\Carpuride_W702_Plus_API_31.avd\config.ini`:

```ini
hw.initialOrientation=landscape
hw.cpu.ncore=8
hw.ramSize=4096
hw.gpu.enabled=yes
vm.heapSize=256M
```

Then start it and run the app with simulated, sweeping telemetry (no ESP32 needed):

```powershell
flutter emulators --launch Carpuride_W702_Plus_API_31
flutter run -d emulator-5554 -t lib/main_demo.dart
```

Check the device ID with `flutter devices`. The demo turns on the tablet dashboard. Release builds use `lib/main.dart` and contain no simulated data.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
