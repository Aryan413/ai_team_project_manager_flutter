# AI-Powered Team Project Manager (Flutter Frontend)

## Packages & Requirements
- **Flutter SDK**: 3.16+ / Dart SDK `>=3.2.0 <4.0.0`
- **supabase_flutter (`^2.8.0`)**: Authentication, PostgreSQL queries/RPC/views, Realtime streams, and private Storage uploads (`project-docs`).
- **http (`^1.2.2`)**: Authenticated HTTP POST calls to n8n Production webhooks (`/generate-plan`, `/confirm-plan`, `/ingest`, `/ask`) carrying `Authorization: Bearer <Supabase JWT>`.
- **file_picker (`^8.1.2`)**: Selecting `.pdf` and `.txt` proposal files on Android/Desktop to upload and index for RAG.
- **flutter_lints (`^4.0.0`)**: Recommended static analysis lints.

## Setup in VS Code
1. Extract this ZIP into your workspace folder (or copy `pubspec.yaml`, `analysis_options.yaml`, and `lib/` into a fresh `flutter create ai_team_project_manager` project so `android/` platform folders are present).
2. Open `lib/core/app_config.dart` and verify `n8nBaseUrl` matches your active n8n Production webhook base URL (e.g. `https://ak-1010.app.n8n.cloud/webhook`).
3. Run `flutter pub get` in the VS Code terminal.
4. Run `flutter run` (or press `F5`) to launch on Android.

## Android Permissions Note (`file_picker` / Internet)
In `android/app/src/main/AndroidManifest.xml`, ensure `<uses-permission android:name="android.permission.INTERNET"/>` is present inside `<manifest>` before building a release APK (`flutter build apk`).
