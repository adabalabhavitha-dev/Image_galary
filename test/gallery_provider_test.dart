import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_gallery_app/models/album_item.dart';
import 'package:image_gallery_app/providers/gallery_provider.dart';
import 'package:image_gallery_app/services/media_service.dart';
import 'package:image_gallery_app/services/permission_service.dart';
import 'package:image_gallery_app/services/preferences_service.dart';
import 'package:image_gallery_app/utils/constants.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePermissionService extends PermissionService {
  PermissionStatusResult nextResult;

  FakePermissionService({
    required super.preferencesService,
    this.nextResult = const PermissionStatusResult(
      permissionState: PermissionState.authorized,
      isPermanentlyDenied: false,
    ),
  });

  @override
  Future<PermissionStatusResult> checkStartupPermission() async => nextResult;

  @override
  Future<PermissionStatusResult> requestPermission() async => nextResult;

  @override
  Future<bool> openSettings() async => true;
}

class FakeMediaService extends MediaService {
  List<AlbumItem> albumsToReturn;
  List<AssetEntity> assetsToReturn;
  final List<String> deletedHistory = [];

  FakeMediaService({
    required this.albumsToReturn,
    required this.assetsToReturn,
  });

  @override
  Future<List<AlbumItem>> loadAlbums() async => albumsToReturn;

  @override
  Future<List<AssetEntity>> loadPhotosPage(
    AssetPathEntity album, {
    required int page,
    int size = 60,
  }) async {
    if (page > 0) return [];
    return assetsToReturn;
  }

  @override
  Future<List<AssetEntity>> loadAssetsByIds(List<String> ids) async {
    return assetsToReturn.where((a) => ids.contains(a.id)).toList();
  }

  @override
  Future<List<String>> deletePhotosByIds(List<String> ids) async {
    deletedHistory.addAll(ids);
    assetsToReturn.removeWhere((a) => ids.contains(a.id));
    return ids;
  }

  @override
  Future<void> toggleSystemFavorite(AssetEntity asset, bool favorite) async {}

  @override
  void addChangeCallback(ValueChanged<MethodCall> callback) {}

  @override
  void removeChangeCallback(ValueChanged<MethodCall> callback) {}
}

AssetEntity _asset(String id, String title, DateTime created, int w, int h) {
  final sec = created.millisecondsSinceEpoch ~/ 1000;
  return AssetEntity(
    id: id,
    typeInt: 1,
    width: w,
    height: h,
    title: title,
    createDateSecond: sec,
    modifiedDateSecond: sec,
    relativePath: 'DCIM/Camera',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PreferencesService prefsService;
  late FakePermissionService permissionService;
  late FakeMediaService mediaService;
  late GalleryProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    prefsService = PreferencesService(prefs: prefs);

    final pathEntity = AssetPathEntity(id: 'all', name: 'Recent', isAll: true);
    final a1 = _asset('1', 'Beta.jpg', DateTime(2026, 12, 10), 1000, 1000);
    final a2 = _asset('2', 'Alpha.jpg', DateTime(2026, 12, 12), 3000, 2000);
    final a3 = _asset('3', 'Gamma.jpg', DateTime(2026, 12, 11), 500, 500);

    mediaService = FakeMediaService(
      albumsToReturn: [
        AlbumItem(pathEntity: pathEntity, name: 'Recent', count: 3, coverAsset: a2),
      ],
      assetsToReturn: [a1, a2, a3],
    );
    permissionService = FakePermissionService(preferencesService: prefsService);
    provider = GalleryProvider(
      preferencesService: prefsService,
      permissionService: permissionService,
      mediaService: mediaService,
    );
  });

  group('GalleryProvider', () {
    test('init loads albums and first page when permission is granted',
        () async {
      await provider.init();

      expect(provider.hasPermission, isTrue);
      expect(provider.albums.length, 1);
      expect(provider.totalCount, 3);
      expect(provider.isLoading, isFalse);
    });

    test('setThemeMode and setColumnCount update state and persist clamped values',
        () async {
      await provider.init();

      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, ThemeMode.dark);
      expect(await prefsService.getThemeMode(), ThemeMode.dark);

      await provider.setColumnCount(10);
      expect(provider.columnCount, AppConstants.maxColumns);
      expect(await prefsService.getColumnCount(), AppConstants.maxColumns);

      await provider.setColumnCount(1);
      expect(provider.columnCount, AppConstants.minColumns);
      expect(await prefsService.getColumnCount(), AppConstants.minColumns);
    });

    test('setSearchQuery and setSortOption filter and sort filteredPhotos',
        () async {
      await provider.init();

      provider.setSortOption(SortOption.nameAsc);
      expect(
        provider.filteredPhotos.map((p) => p.name).toList(),
        ['Alpha.jpg', 'Beta.jpg', 'Gamma.jpg'],
      );

      provider.setSortOption(SortOption.sizeDesc);
      expect(
        provider.filteredPhotos.map((p) => p.id).toList(),
        ['2', '1', '3'],
      );

      provider.setSortOption(SortOption.dateAsc);
      expect(
        provider.filteredPhotos.map((p) => p.id).toList(),
        ['1', '3', '2'],
      );

      provider.setSearchQuery('gam');
      expect(provider.filteredPhotos.map((p) => p.name).toList(), ['Gamma.jpg']);
    });

    test('multi-select enters, toggles, selects all, and clears cleanly',
        () async {
      await provider.init();

      provider.enterMultiSelect('1');
      expect(provider.isMultiSelectMode, isTrue);
      expect(provider.selectedCount, 1);

      provider.toggleSelect('2');
      expect(provider.selectedCount, 2);

      provider.toggleSelect('1');
      provider.toggleSelect('2');
      expect(provider.isMultiSelectMode, isFalse);
      expect(provider.selectedCount, 0);

      provider.selectAll();
      expect(provider.isMultiSelectMode, isTrue);
      expect(provider.selectedCount, 3);

      provider.clearSelection();
      expect(provider.isMultiSelectMode, isFalse);
      expect(provider.selectedCount, 0);
    });

    test('toggleFavorite updates favoriteIds, favoriteCount, and favoritePhotos',
        () async {
      await provider.init();

      await provider.toggleFavorite('2');
      expect(provider.favoriteIds, {'2'});
      expect(provider.favoriteCount, 1);
      expect(provider.favoritePhotos.map((p) => p.id).toList(), ['2']);

      await provider.toggleFavorite('2');
      expect(provider.favoriteIds, isEmpty);
      expect(provider.favoriteCount, 0);
      expect(provider.favoritePhotos, isEmpty);
    });
  });
}
