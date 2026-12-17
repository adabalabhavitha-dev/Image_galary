import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import '../models/album_item.dart';
import '../models/photo_item.dart';

/// Service encapsulating all device media, camera, and sharing plugin calls
/// (`photo_manager`, `image_picker`, and `share_plus`).
class MediaService {
  final ImagePicker _picker;

  MediaService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  /// Loads all device image albums (including the root "All / Recent" collection)
  /// in parallel for fast startup across large libraries.
  ///
  /// Errors are propagated so callers can display explicit error states.
  Future<List<AlbumItem>> loadAlbums() async {
    final pathList = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: true,
    );

    // Fetch each album's asset count and cover thumbnail concurrently.
    return Future.wait(
      pathList.map((path) async {
        final count = await path.assetCountAsync;
        AssetEntity? cover;
        if (count > 0) {
          final firstAssets = await path.getAssetListPaged(page: 0, size: 1);
          if (firstAssets.isNotEmpty) {
            cover = firstAssets.first;
          }
        }
        return AlbumItem(
          pathEntity: path,
          name: path.name,
          count: count,
          coverAsset: cover,
        );
      }),
    );
  }

  /// Loads a single page of image assets from [album].
  Future<List<AssetEntity>> loadPhotosPage(
    AssetPathEntity album, {
    required int page,
    int size = 60,
  }) {
    return album.getAssetListPaged(page: page, size: size);
  }

  /// Resolves a list of asset IDs across the entire device library.
  ///
  /// Missing or deleted assets are silently skipped so stale IDs never crash.
  Future<List<AssetEntity>> loadAssetsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];

    final resolved = await Future.wait(
      ids.map((id) async {
        try {
          return await AssetEntity.fromId(id);
        } catch (_) {
          return null;
        }
      }),
    );

    return resolved.whereType<AssetEntity>().toList();
  }

  /// Permanently deletes the specified asset IDs from the device MediaStore / PhotoKit.
  ///
  /// Returns the list of IDs confirmed deleted by the platform.
  Future<List<String>> deletePhotosByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    return PhotoManager.editor.deleteWithIds(ids);
  }

  /// Synchronizes favorite status with the native OS media library when supported.
  Future<void> toggleSystemFavorite(AssetEntity asset, bool favorite) async {
    if (kIsWeb) return;
    try {
      if (Platform.isAndroid) {
        await PhotoManager.editor.android.favoriteAsset(
          entity: asset,
          favorite: favorite,
        );
      } else if (Platform.isIOS || Platform.isMacOS) {
        await PhotoManager.editor.darwin.favoriteAsset(
          entity: asset,
          favorite: favorite,
        );
      }
    } catch (_) {
      // Ignored if the device OS requires an interactive dialog or lacks support.
    }
  }

  /// Captures a photo via the device camera and saves it into the MediaStore.
  ///
  /// Returns the saved [AssetEntity], or `null` if the user cancelled.
  Future<AssetEntity?> capturePhotoFromCamera() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 95,
    );
    if (photo == null) return null;

    return PhotoManager.editor.saveImageWithPath(
      photo.path,
      title: p.basenameWithoutExtension(photo.name),
    );
  }

  /// Shares one or more [PhotoItem]s using the native share sheet.
  Future<void> sharePhotos(List<PhotoItem> photos, {String? text}) async {
    if (photos.isEmpty) return;

    final files = <XFile>[];
    for (final photo in photos) {
      final file = await photo.file;
      if (file != null && await file.exists()) {
        files.add(XFile(file.path));
      }
    }

    if (files.isNotEmpty) {
      await SharePlus.instance.share(
        ShareParams(
          files: files,
          text: text,
        ),
      );
    }
  }

  /// Registers a callback to be notified when the device media library changes.
  void addChangeCallback(ValueChanged<MethodCall> callback) {
    try {
      PhotoManager.addChangeCallback(callback);
      PhotoManager.startChangeNotify();
    } catch (e) {
      debugPrint('Unable to start media change notifications: $e');
    }
  }

  /// Unregisters a previously registered media library change callback.
  void removeChangeCallback(ValueChanged<MethodCall> callback) {
    try {
      PhotoManager.removeChangeCallback(callback);
      PhotoManager.stopChangeNotify();
    } catch (e) {
      debugPrint('Unable to stop media change notifications: $e');
    }
  }
}
