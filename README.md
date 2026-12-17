# My Gallery (`image_gallery_app`)

A modern, privacy-first Material 3 photo gallery app built with Flutter. Browse device photos and albums directly from Android MediaStore and iOS PhotoKit with smooth staggered masonry grids, pinch-to-resize columns, full-screen zooming, slideshows, favorites, and batch management.

---

## Features

- **Photos & Albums Tabs on Home**: Switch seamlessly between a date-grouped photo timeline (`Today`, `Yesterday`, or `Month Year`) and a device album browser (`Camera`, `Screenshots`, `Downloads`, etc.).
- **Pinch-to-Resize Grid Columns**: Use a 2-finger pinch gesture on any photo grid (or the Settings selector) to adjust density between **2 and 5 columns** without interfering with vertical scrolling.
- **Grid & List View Modes**: Toggle between a responsive Masonry staggered grid and a detailed metadata list view.
- **Search & Multi-Sort**: Filter photos or albums by name and sort by Newest First, Oldest First, Name (A–Z / Z–A), or Largest Size.
- **Full-Screen Photo Viewer**:
  - Hero transitions from grid/list thumbnails to full-resolution assets
  - Pinch-to-zoom and 2-step double-tap zoom cycle
  - Swipe down to dismiss (when not zoomed)
  - Auto-play **Slideshow** mode (accessible from Home, Album, Favorites, or inside the viewer)
  - Adjacent image precaching and automatic controller pruning for smooth browsing across 1,000+ photos
- **Favorites Across the Library**: Favorite/unfavorite photos from any view; favorites are persisted locally and resolved across the entire device media library.
- **Multi-Select Batch Actions**: Long-press any photo to Select All, Favorite/Unfavorite, Share via native share sheet, or permanently Delete with confirmation.
- **Camera Capture**: Take photos directly via the device camera and save them to the MediaStore.
- **Photo Details Sheet**: Inspect file name, creation/modified timestamps, resolution, file size, album name, favorite status, and copyable file path.
- **Permission & Lifecycle Handling**: Friendly permission onboarding screen that detects permanent denial and directs users to OS App Settings, with automatic silent re-checking on app resume.
- **Light, Dark & System Themes**: Material 3 Deep Purple (`#6750A4`) and Teal (`#00897B`) color scheme with Google Fonts (`Poppins`) and custom app icon & native splash screen.

---

## Tech Stack

- **Framework**: Flutter (Dart SDK `^3.12.2`, Material 3)
- **State Management**: `provider` (`^6.1.5+1`)
- **Device Media & Camera**: `photo_manager` (`^3.12.0`), `photo_manager_image_provider` (`^2.2.0`), `image_picker` (`^1.2.4`)
- **Permissions**: `permission_handler` (`^11.3.1`)
- **UI & Motion**: `flutter_staggered_grid_view` (`^0.7.0`), `photo_view` (`^0.15.0`), `flutter_animate` (`^4.5.2`), `google_fonts` (`^8.2.1`)
- **Persistence & Sharing**: `shared_preferences` (`^2.5.6`), `share_plus` (`^13.3.1`)
- **Utilities**: `intl` (`^0.20.2`), `path` (`^1.9.1`)
- **Branding Tooling**: `flutter_launcher_icons`, `flutter_native_splash`

---

## Project Structure (`lib/`)

```text
lib/
├── main.dart                         # App entry point, Provider setup, MaterialApp themes
├── models/
│   ├── album_item.dart               # Device album wrapper around AssetPathEntity
│   └── photo_item.dart               # Photo wrapper around AssetEntity with metadata helpers
├── providers/
│   └── gallery_provider.dart         # Central ChangeNotifier managing permissions, media, favorites, selection, & settings
├── screens/
│   ├── album_photos_screen.dart      # Photos inside a specific album with search, sort, slideshow, & batch actions
│   ├── albums_screen.dart            # Reusable AlbumsGridBody & standalone AlbumsScreen
│   ├── favorites_screen.dart         # Full-library Favorites view with pinch columns, slideshow, & multi-select
│   ├── full_screen_viewer.dart       # Interactive PhotoViewGallery viewer, slideshow timer, & MediaStore delete
│   ├── home_screen.dart              # Home view with Photos & Albums tabs, search, sort, slideshow, & camera FAB
│   ├── main_nav_scaffold.dart        # Bottom NavigationBar (Home, Favorites with badge, Settings) & lifecycle observer
│   ├── permission_screen.dart        # Permission onboarding & permanent-denial guidance screen
│   └── settings_screen.dart          # Theme mode, column count, stats, library refresh, & gestures guide
├── services/
│   ├── media_service.dart            # photo_manager, image_picker, and share_plus integrations
│   ├── permission_service.dart       # Startup permission check, explicit request, & OS settings navigation
│   └── preferences_service.dart      # SharedPreferences persistence for theme, layout, columns, favorites, & flags
├── utils/
│   ├── constants.dart                # App constants, preference keys, column bounds (2-5), and SortOption enum
│   └── theme.dart                    # Material 3 Light & Dark ThemeData with Poppins typography
└── widgets/
    ├── album_card.dart               # Album grid card with cover thumbnail, folder fallback, & photo count
    ├── date_section_header.dart      # Date group header & SliverDateSectionHeader with count badge
    ├── empty_state.dart              # Reusable empty state illustration & action button
    ├── error_state.dart              # Reusable error state with Retry button
    ├── photo_details_sheet.dart      # Bottom sheet with album, resolution, size, dates, & copyable path
    ├── photo_tile.dart               # Memory-efficient grid/list thumbnail tile with Hero & multi-select overlay
    └── pinch_column_wrapper.dart     # Passive 2-finger pinch gesture wrapper for adjusting grid columns (2-5)
```

---

## Setup & Run

### Prerequisites
- Flutter SDK installed (Dart SDK `^3.12.2`)
- Android Studio / Xcode (for running on Android or iOS emulators/devices)

### 1. Install Dependencies
```bash
flutter pub get
```

### 2. Generate App Icons & Native Splash Screen (Optional / When Updating Assets)
```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

### 3. Platform Permissions Note
- **Android**: `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `ACCESS_MEDIA_LOCATION`, `READ_EXTERNAL_STORAGE` (SDK <= 32), and `CAMERA` are configured in `android/app/src/main/AndroidManifest.xml`.
- **iOS**: Ensure `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, and `NSCameraUsageDescription` are configured in `ios/Runner/Info.plist` before building for iOS devices.

### 4. Run the App
```bash
flutter run
```

### 5. Run Static Analysis & Tests
```bash
flutter analyze --no-pub
flutter test --no-pub
```

---

## Screenshots

| Home (Photos Tab) | Home (Albums Tab) | Full-Screen Viewer | Settings |
| :---: | :---: | :---: | :---: |
| *Screenshot placeholder* | *Screenshot placeholder* | *Screenshot placeholder* | *Screenshot placeholder* |
