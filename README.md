# QRify — QR code generator

<img src="docs/flyer.png" alt="qrify flyer" width="420">

**[Download the Android APK](https://github.com/kwyankson10-crypto/qrify/releases/latest)**

Clean slate/blue QR code generator.

## Features
- Types: Text, URL (auto `https://`), Wi-Fi (standard `WIFI:` format), Email, Phone
- Live QR preview; validates that the content fits in a QR code
- Six foreground colours
- **Save** to an in-app library (persisted locally)
- **Share** as a 1184×1184 PNG with a white quiet zone via the system share sheet
  (from there you can save it to Files, Drive, Photos or send it)
- Copy encoded content

## Dependencies
`qr_flutter`, `share_plus`, `path_provider`, `shared_preferences`

## Limitations
- There's no direct "save to gallery" (it would need extra storage permissions). Use Share → Save instead.

## Run
```
flutter pub get
flutter run
flutter test
flutter build apk --release
```
