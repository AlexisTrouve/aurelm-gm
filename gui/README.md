# Aurelm desktop app

Flutter app for Windows. It opens the SQLite file directly and starts the Python bot for the
rest (Discord, chat, trash, painted maps).

- State: Riverpod. Navigation: go_router (`lib/core/router/app_router.dart` lists the screens).
- Database: Drift, over a schema built by the migrations of `../database/`. The app writes notes,
  favourites, corrections and maps.
- Secrets: `lib/services/key_store.dart`, in the operating system's secure storage.
- Starting the bot: `lib/services/bot_service.dart`.
- Optional addresses of a build: `lib/core/constants/service_endpoints.dart`.

## Develop

```bash
flutter create --platforms=windows .
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # again after any table or DAO change
flutter run -d windows
flutter analyze --no-fatal-infos
flutter test
```

The integration tests drive the real app on Windows:

```bash
python integration_test/fixtures/build_fixture.py
flutter test integration_test/app_boot_test.dart -d windows
```
