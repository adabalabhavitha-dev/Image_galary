import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_gallery_app/services/preferences_service.dart';
import 'package:image_gallery_app/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PreferencesService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    service = PreferencesService(prefs: prefs);
  });

  group('PreferencesService', () {
    test('themeMode defaults to system and persists updates', () async {
      expect(await service.getThemeMode(), ThemeMode.system);

      await service.setThemeMode(ThemeMode.dark);
      expect(await service.getThemeMode(), ThemeMode.dark);

      await service.setThemeMode(ThemeMode.light);
      expect(await service.getThemeMode(), ThemeMode.light);
    });

    test('isGridView defaults to true and persists updates', () async {
      expect(await service.getIsGridView(), isTrue);

      await service.setIsGridView(false);
      expect(await service.getIsGridView(), isFalse);
    });

    test('columnCount defaults to 3 and clamps between 2 and 5', () async {
      expect(await service.getColumnCount(), AppConstants.defaultColumns);

      await service.setColumnCount(1);
      expect(await service.getColumnCount(), AppConstants.minColumns);

      await service.setColumnCount(99);
      expect(await service.getColumnCount(), AppConstants.maxColumns);

      await service.setColumnCount(4);
      expect(await service.getColumnCount(), 4);
    });

    test('favoriteIds persists a set of IDs', () async {
      expect(await service.getFavoriteIds(), isEmpty);

      await service.setFavoriteIds({'a1', 'b2', 'c3'});
      expect(await service.getFavoriteIds(), {'a1', 'b2', 'c3'});
    });

    test('permission flags default to false and persist updates', () async {
      expect(await service.getPermissionGranted(), isFalse);
      expect(await service.getHasAskedPermission(), isFalse);

      await service.setPermissionGranted(true);
      await service.setHasAskedPermission(true);

      expect(await service.getPermissionGranted(), isTrue);
      expect(await service.getHasAskedPermission(), isTrue);
    });
  });
}
