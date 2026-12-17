import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_gallery_app/models/album_item.dart';
import 'package:image_gallery_app/models/photo_item.dart';
import 'package:image_gallery_app/providers/gallery_provider.dart';
import 'package:image_gallery_app/screens/home_screen.dart';
import 'package:image_gallery_app/screens/main_nav_scaffold.dart';
import 'package:image_gallery_app/screens/permission_screen.dart';
import 'package:image_gallery_app/screens/settings_screen.dart';
import 'package:image_gallery_app/services/media_service.dart';
import 'package:image_gallery_app/services/permission_service.dart';
import 'package:image_gallery_app/services/preferences_service.dart';
import 'package:image_gallery_app/widgets/empty_state.dart';
import 'package:image_gallery_app/widgets/error_state.dart';
import 'package:image_gallery_app/widgets/photo_details_sheet.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestPermissionService extends PermissionService {
  final PermissionStatusResult result;

  _TestPermissionService({
    required super.preferencesService,
    required this.result,
  });

  @override
  Future<PermissionStatusResult> checkStartupPermission() async => result;

  @override
  Future<PermissionStatusResult> requestPermission() async => result;

  @override
  Future<bool> openSettings() async => true;
}

class _TestMediaService extends MediaService {
  final List<AlbumItem> albums;
  final List<AssetEntity> assets;

  _TestMediaService({
    this.albums = const [],
    this.assets = const [],
  });

  @override
  Future<List<AlbumItem>> loadAlbums() async => albums;

  @override
  Future<List<AssetEntity>> loadPhotosPage(
    AssetPathEntity album, {
    required int page,
    int size = 60,
  }) async {
    return page == 0 ? assets : [];
  }

  @override
  Future<List<AssetEntity>> loadAssetsByIds(List<String> ids) async => [];

  @override
  void addChangeCallback(ValueChanged<MethodCall> callback) {}

  @override
  void removeChangeCallback(ValueChanged<MethodCall> callback) {}
}

Future<GalleryProvider> _createAuthorizedProvider({
  List<AlbumItem> albums = const [],
  List<AssetEntity> assets = const [],
}) async {
  final prefs = await SharedPreferences.getInstance();
  final prefsService = PreferencesService(prefs: prefs);
  final provider = GalleryProvider(
    preferencesService: prefsService,
    permissionService: _TestPermissionService(
      preferencesService: prefsService,
      result: const PermissionStatusResult(
        permissionState: PermissionState.authorized,
        isPermanentlyDenied: false,
      ),
    ),
    mediaService: _TestMediaService(albums: albums, assets: assets),
  );
  await provider.init();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PermissionScreen', () {
    testWidgets('renders normal permission request state', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => GalleryProvider(),
            child: const PermissionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Access Your Photos'), findsOneWidget);
      expect(find.text('Grant Permission'), findsOneWidget);
      expect(find.text('Open Settings'), findsOneWidget);
    });

    testWidgets('renders permanently denied guidance state', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final prefsService = PreferencesService(prefs: prefs);
      final provider = GalleryProvider(
        preferencesService: prefsService,
        permissionService: _TestPermissionService(
          preferencesService: prefsService,
          result: const PermissionStatusResult(
            permissionState: PermissionState.denied,
            isPermanentlyDenied: true,
          ),
        ),
        mediaService: _TestMediaService(),
      );
      await provider.init();

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider.value(
            value: provider,
            child: const PermissionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Permission Required in Settings'), findsOneWidget);
      expect(find.text('Open Settings'), findsOneWidget);
      expect(find.text('Grant Permission'), findsNothing);
    });
  });

  testWidgets('MainNavScaffold contains 3 navigation destinations',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => GalleryProvider(),
          child: const MainNavScaffold(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
  });

  testWidgets('HomeScreen displays Photos and Albums tabs and switches tabs',
      (tester) async {
    final albumPath = AssetPathEntity(id: 'cam', name: 'Camera');
    final provider = await _createAuthorizedProvider(
      albums: [
        AlbumItem(pathEntity: albumPath, name: 'Camera', count: 0),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: provider,
          child: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Albums'), findsOneWidget);

    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();

    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('0 photos'), findsOneWidget);
  });

  testWidgets('SettingsScreen updates theme mode and default column count',
      (tester) async {
    final provider = await _createAuthorizedProvider();

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: provider,
          child: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Theme Mode'), findsOneWidget);
    expect(find.text('Default Column Count'), findsOneWidget);
    expect(find.text('Refresh Media Library'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(provider.themeMode, ThemeMode.dark);

    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    expect(provider.columnCount, 4);
  });

  testWidgets('PhotoDetailsSheet displays album name, resolution, name, and date',
      (tester) async {
    final created = DateTime(2026, 12, 17, 15, 30);
    final modified = DateTime(2026, 12, 17, 16, 45);
    final asset = AssetEntity(
      id: '99',
      typeInt: 1,
      width: 1920,
      height: 1080,
      title: 'Sunset.jpg',
      createDateSecond: created.millisecondsSinceEpoch ~/ 1000,
      modifiedDateSecond: modified.millisecondsSinceEpoch ~/ 1000,
      relativePath: 'DCIM/Vacation',
    );
    final photo = PhotoItem(asset: asset, isFavorite: true, cachedFileSize: 1024);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PhotoDetailsSheet(photo: photo),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Photo Details'), findsOneWidget);
    expect(find.text('Sunset.jpg'), findsNWidgets(2));
    expect(find.text('Vacation'), findsOneWidget);
    expect(find.text('1920 × 1080'), findsOneWidget);
    expect(find.text('${photo.formattedDate} at ${photo.formattedTime}'),
        findsOneWidget);
    expect(find.text('Marked as Favorite'), findsOneWidget);
  });

  testWidgets('ErrorStateWidget and EmptyStateWidget render and handle actions',
      (tester) async {
    var retried = false;
    var primaryTriggered = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: ErrorStateWidget(
                  message: 'Disk read failed',
                  onRetry: () => retried = true,
                ),
              ),
              Expanded(
                child: EmptyStateWidget(
                  icon: Icons.photo_outlined,
                  title: 'Nothing here',
                  subtitle: 'Add a photo',
                  primaryButtonText: 'Add Photo',
                  onPrimaryAction: () => primaryTriggered = true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Disk read failed'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);

    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.text('Add Photo'));
    expect(primaryTriggered, isTrue);
  });
}
