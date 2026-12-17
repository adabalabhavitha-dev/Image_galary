import 'package:flutter_test/flutter_test.dart';
import 'package:image_gallery_app/models/photo_item.dart';
import 'package:photo_manager/photo_manager.dart';

AssetEntity _makeAsset({
  String id = '1',
  int width = 1920,
  int height = 1080,
  String? title = 'sample.jpg',
  DateTime? createDate,
  String? relativePath,
}) {
  final seconds =
      createDate != null ? createDate.millisecondsSinceEpoch ~/ 1000 : null;
  return AssetEntity(
    id: id,
    typeInt: 1,
    width: width,
    height: height,
    title: title,
    createDateSecond: seconds,
    modifiedDateSecond: seconds,
    relativePath: relativePath,
  );
}

void main() {
  group('PhotoItem', () {
    test('dateHeader returns Today, Yesterday, and Month Year accurately', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10, 30);
      final yesterday = today.subtract(const Duration(days: 1));
      final older = DateTime(2025, 11, 15, 14, 0);

      final todayItem = PhotoItem(asset: _makeAsset(createDate: today));
      final yesterdayItem = PhotoItem(asset: _makeAsset(createDate: yesterday));
      final olderItem = PhotoItem(asset: _makeAsset(createDate: older));

      expect(todayItem.dateHeader, 'Today');
      expect(yesterdayItem.dateHeader, 'Yesterday');
      expect(olderItem.dateHeader, 'November 2025');
    });

    test('albumName extracts last path segment or falls back to Device Storage',
        () {
      expect(
        PhotoItem(asset: _makeAsset(relativePath: 'DCIM/Camera/')).albumName,
        'Camera',
      );
      expect(
        PhotoItem(asset: _makeAsset(relativePath: r'Pictures\Screenshots'))
            .albumName,
        'Screenshots',
      );
      expect(
        PhotoItem(asset: _makeAsset(relativePath: null)).albumName,
        'Device Storage',
      );
      expect(
        PhotoItem(asset: _makeAsset(relativePath: '   /  ')).albumName,
        'Device Storage',
      );
    });

    test('resolutionString formats dimensions or returns fallback', () {
      expect(
        PhotoItem(asset: _makeAsset(width: 1920, height: 1080))
            .resolutionString,
        '1920 × 1080',
      );
      expect(
        PhotoItem(asset: _makeAsset(width: 0, height: 1080)).resolutionString,
        'Resolution unknown',
      );
    });

    test('aspectRatio clamps extreme ratios to 0.5..2.0 and handles zero size',
        () {
      expect(
        PhotoItem(asset: _makeAsset(width: 4000, height: 1000)).aspectRatio,
        2.0,
      );
      expect(
        PhotoItem(asset: _makeAsset(width: 100, height: 1000)).aspectRatio,
        0.5,
      );
      expect(
        PhotoItem(asset: _makeAsset(width: 1920, height: 1080)).aspectRatio,
        closeTo(1920 / 1080, 0.0001),
      );
      expect(
        PhotoItem(asset: _makeAsset(width: 0, height: 0)).aspectRatio,
        1.0,
      );
    });

    test('sortableSize prefers cachedFileSize and falls back to pixel area',
        () {
      final withoutCache =
          PhotoItem(asset: _makeAsset(width: 1000, height: 500));
      expect(withoutCache.sortableSize, 500000);

      final withCache = PhotoItem(
        asset: _makeAsset(width: 1000, height: 500),
        cachedFileSize: 2048000,
      );
      expect(withCache.sortableSize, 2048000);
    });
  });
}
