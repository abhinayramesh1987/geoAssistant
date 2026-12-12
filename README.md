# Manage

A Flutter app for Android and iOS that learns home, a regular place, and quiet places, then asks once before it marks them.

Saved learning is versioned. Older saves migrate forward. A save from a newer app stays locked so an update cannot wipe it.

```bash
flutter test
flutter run
```

Quiet-place lookup uses OpenStreetMap first. Set `PLACES_API_KEY` as a dart-define to fall back to Google Places.
