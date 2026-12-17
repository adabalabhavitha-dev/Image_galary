import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:photo_manager/photo_manager.dart';
import 'preferences_service.dart';

/// Result returned when checking or requesting media library permissions.
class PermissionStatusResult {
  /// The underlying `photo_manager` authorization state.
  final PermissionState permissionState;

  /// True when the user has permanently denied access (e.g. "Don't ask again"
  /// on Android or denied in iOS Settings), so only Settings can re-enable it.
  final bool isPermanentlyDenied;

  const PermissionStatusResult({
    required this.permissionState,
    this.isPermanentlyDenied = false,
  });

  /// Whether the app currently has access (full or limited) to device photos.
  bool get hasPermission =>
      permissionState == PermissionState.authorized ||
      permissionState == PermissionState.limited;
}

/// Service coordinating media permission checks, requests, and system settings
/// navigation across `photo_manager`, `permission_handler`, and [PreferencesService].
class PermissionService {
  final PreferencesService _preferencesService;

  static const PermissionRequestOption _requestOption =
      PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: true,
    ),
  );

  PermissionStatusResult _lastResult = const PermissionStatusResult(
    permissionState: PermissionState.notDetermined,
    isPermanentlyDenied: false,
  );

  PermissionService({PreferencesService? preferencesService})
      : _preferencesService = preferencesService ?? PreferencesService();

  /// Most recent permission state observed by this service.
  PermissionState get permissionState => _lastResult.permissionState;

  /// Whether the most recent check indicates photo access is granted/limited.
  bool get hasPermission => _lastResult.hasPermission;

  /// Whether the most recent check indicates permanent denial.
  bool get isPermanentlyDenied => _lastResult.isPermanentlyDenied;

  /// Silently checks current permission status without triggering any OS dialog.
  ///
  /// Used on app startup and resume so previously granted or denied users are
  /// never unexpectedly re-prompted; ungranted users see `PermissionScreen`
  /// and tap "Grant Permission" to trigger [requestPermission].
  Future<PermissionStatusResult> checkStartupPermission() async {
    try {
      // Check photo_manager state first without displaying a prompt.
      final state = await PhotoManager.getPermissionState(
        requestOption: _requestOption,
      );

      final granted = state == PermissionState.authorized ||
          state == PermissionState.limited;

      bool permanentlyDenied = false;
      if (!granted) {
        permanentlyDenied = await _checkIsPermanentlyDenied();
      }

      await _preferencesService.setPermissionGranted(granted);

      _lastResult = PermissionStatusResult(
        permissionState: state,
        isPermanentlyDenied: permanentlyDenied,
      );
      return _lastResult;
    } catch (e) {
      debugPrint('Error checking startup permission: $e');
      _lastResult = const PermissionStatusResult(
        permissionState: PermissionState.denied,
        isPermanentlyDenied: false,
      );
      return _lastResult;
    }
  }

  /// Explicitly requests media library permission from the OS, updating
  /// persisted permission flags and permanent-denial state.
  Future<PermissionStatusResult> requestPermission() async {
    try {
      await _preferencesService.setHasAskedPermission(true);

      final state = await PhotoManager.requestPermissionExtend(
        requestOption: _requestOption,
      );

      final granted = state == PermissionState.authorized ||
          state == PermissionState.limited;

      bool permanentlyDenied = false;
      if (!granted) {
        permanentlyDenied = await _checkIsPermanentlyDenied();
      }

      await _preferencesService.setPermissionGranted(granted);

      _lastResult = PermissionStatusResult(
        permissionState: state,
        isPermanentlyDenied: permanentlyDenied,
      );
      return _lastResult;
    } catch (e) {
      debugPrint('Error requesting permission: $e');
      _lastResult = const PermissionStatusResult(
        permissionState: PermissionState.denied,
        isPermanentlyDenied: false,
      );
      return _lastResult;
    }
  }

  /// Opens the platform app settings page so the user can grant permissions manually.
  Future<bool> openSettings() async {
    try {
      final opened = await ph.openAppSettings();
      if (!opened) {
        await PhotoManager.openSetting();
      }
      return opened;
    } catch (e) {
      debugPrint('Error opening app settings: $e');
      try {
        await PhotoManager.openSetting();
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Checks `permission_handler` status for permanent denial across Android and iOS.
  Future<bool> _checkIsPermanentlyDenied() async {
    if (kIsWeb) return false;
    try {
      if (Platform.isAndroid) {
        // Android 13+ uses Permission.photos (READ_MEDIA_IMAGES);
        // Android 12 and below uses Permission.storage (READ_EXTERNAL_STORAGE).
        final photosStatus = await ph.Permission.photos.status;
        final storageStatus = await ph.Permission.storage.status;
        return photosStatus.isPermanentlyDenied ||
            storageStatus.isPermanentlyDenied;
      } else if (Platform.isIOS || Platform.isMacOS) {
        final photosStatus = await ph.Permission.photos.status;
        return photosStatus.isPermanentlyDenied || photosStatus.isRestricted;
      }
    } catch (e) {
      debugPrint('Error checking permanently denied status: $e');
    }
    return false;
  }
}
