import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/album_item.dart';
import '../models/photo_item.dart';
import '../services/media_service.dart';
import '../services/permission_service.dart';
import '../services/preferences_service.dart';
import '../utils/constants.dart';

/// Main state management provider for the Image Gallery application.
///
/// Coordinates [PermissionService], [PreferencesService], and [MediaService]
/// to manage permissions, persisted user settings, device albums, paginated photos,
/// favorites across the full library, multi-selection, and real media deletion.
class GalleryProvider extends ChangeNotifier {
  final PreferencesService _preferencesService;
  final PermissionService _permissionService;
  final MediaService _mediaService;

  /// Creates a [GalleryProvider], accepting optional service instances for testing.
  GalleryProvider({
    PermissionService? permissionService,
    PreferencesService? preferencesService,
    MediaService? mediaService,
  }) : this._internal(
          preferencesService: preferencesService ?? PreferencesService(),
          mediaService: mediaService ?? MediaService(),
          permissionService: permissionService,
        );

  GalleryProvider._internal({
    required this._preferencesService,
    required this._mediaService,
    PermissionService? permissionService,
  }) : _permissionService = permissionService ??
            PermissionService(preferencesService: _preferencesService);

  PermissionStatusResult _permissionResult = const PermissionStatusResult(
    permissionState: PermissionState.notDetermined,
    isPermanentlyDenied: false,
  );

  List<AlbumItem> _albums = [];
  AlbumItem? _currentAlbum;

  List<PhotoItem> _photos = [];
  final Set<String> _favoriteIds = {};
  final Map<String, PhotoItem> _resolvedFavorites = {};
  final Set<String> _selectedIds = {};

  bool _isMultiSelectMode = false;
  bool _isGridView = true;
  int _columnCount = AppConstants.defaultColumns;
  SortOption _currentSort = SortOption.dateDesc;
  String _searchQuery = '';
  ThemeMode _themeMode = ThemeMode.system;

  bool _isLoading = false;
  bool _isLoadingAlbums = false;
  bool _isLoadingMore = false;
  bool _hasMorePhotos = true;
  int _currentPage = 0;
  static const int _pageSize = 60;

  String? _photosError;
  String? _albumsError;

  bool _isChangeCallbackRegistered = false;

  // Permission Getters
  PermissionState get permissionState => _permissionResult.permissionState;

  /// Exposes whether the app holds permission to read device media.
  bool get hasPermission => _permissionResult.hasPermission;

  /// True when permission was permanently denied and must be enabled in Settings.
  bool get isPermanentlyDenied => _permissionResult.isPermanentlyDenied;

  // Data & State Getters
  List<AlbumItem> get albums => _albums;
  AlbumItem? get currentAlbum => _currentAlbum;
  List<PhotoItem> get photos => _photos;
  Set<String> get selectedIds => _selectedIds;
  Set<String> get favoriteIds => _favoriteIds;
  bool get isMultiSelectMode => _isMultiSelectMode;
  bool get isGridView => _isGridView;
  int get columnCount => _columnCount;
  SortOption get currentSort => _currentSort;
  String get searchQuery => _searchQuery;
  ThemeMode get themeMode => _themeMode;
  bool get isLoading => _isLoading;
  bool get isLoadingAlbums => _isLoadingAlbums || _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMorePhotos => _hasMorePhotos;
  String? get photosError => _photosError;
  String? get albumsError => _albumsError;

  int get totalCount => _photos.length;
  int get favoriteCount => _resolvedFavorites.length;
  int get selectedCount => _selectedIds.length;

  /// Returns all resolved favorite photos across the entire device library,
  /// filtered and sorted according to active query and sort settings.
  List<PhotoItem> get favoritePhotos {
    final byId = <String, PhotoItem>{};
    for (final entry in _resolvedFavorites.entries) {
      byId[entry.key] = entry.value.copyWith(isFavorite: true);
    }
    // Prefer in-memory photo instances if present so cached metadata is reused.
    for (final photo in _photos) {
      if (_favoriteIds.contains(photo.id)) {
        byId[photo.id] = photo.copyWith(isFavorite: true);
      }
    }
    return _filterAndSortPhotos(byId.values.toList());
  }

  /// Returns photos filtered by search query and sorted according to [currentSort].
  List<PhotoItem> get filteredPhotos {
    return _filterAndSortPhotos(_photos);
  }

  /// Returns the list of currently selected [PhotoItem]s from loaded photos or favorites.
  List<PhotoItem> get selectedPhotos {
    final selectedMap = <String, PhotoItem>{};
    for (final photo in _photos) {
      if (_selectedIds.contains(photo.id)) {
        selectedMap[photo.id] = photo;
      }
    }
    for (final fav in _resolvedFavorites.values) {
      if (_selectedIds.contains(fav.id)) {
        selectedMap.putIfAbsent(fav.id, () => fav);
      }
    }
    return selectedMap.values.toList();
  }

  /// Groups currently filtered photos by date headers (`Today`, `Yesterday`, or month/year).
  Map<String, List<PhotoItem>> get dateGroupedPhotos {
    final Map<String, List<PhotoItem>> groups = {};
    for (final photo in filteredPhotos) {
      final header = photo.dateHeader;
      groups.putIfAbsent(header, () => []).add(photo);
    }
    return groups;
  }

  /// Clears any recorded photo or album error messages.
  void clearErrors() {
    _photosError = null;
    _albumsError = null;
    notifyListeners();
  }

  /// Initializes persisted preferences, registers media change listeners,
  /// and silently checks permission state on startup.
  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    try {
      _themeMode = await _preferencesService.getThemeMode();
      _isGridView = await _preferencesService.getIsGridView();
      _columnCount = await _preferencesService.getColumnCount();

      final savedFavs = await _preferencesService.getFavoriteIds();
      _favoriteIds
        ..clear()
        ..addAll(savedFavs);

      _setupChangeNotify();

      _permissionResult = await _permissionService.checkStartupPermission();

      if (hasPermission) {
        await _resolveFavorites();
        await refreshGallery();
      }
    } catch (e) {
      debugPrint('Error loading gallery initialization: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Explicitly requests media permission from the user (triggered by UI button).
  Future<PermissionState> requestPermission() async {
    _permissionResult = await _permissionService.requestPermission();
    notifyListeners();

    if (hasPermission) {
      await _resolveFavorites();
      await refreshGallery();
    }
    return _permissionResult.permissionState;
  }

  /// Silently re-checks permission on app resume without prompting the user.
  ///
  /// Refreshes the gallery automatically if permission was just granted in Settings.
  Future<void> checkPermissionOnResume() async {
    final wasGranted = hasPermission;
    _permissionResult = await _permissionService.checkStartupPermission();

    if (hasPermission && !wasGranted) {
      await _resolveFavorites();
      await refreshGallery();
    } else if (!hasPermission && wasGranted) {
      _photos = [];
      _albums = [];
      _currentAlbum = null;
      clearSelection();
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  /// Opens the OS app settings screen so the user can manage permissions.
  Future<bool> openSettings() => _permissionService.openSettings();

  /// Registers auto-refresh listener when the device media library changes.
  void _setupChangeNotify() {
    if (_isChangeCallbackRegistered) return;
    _isChangeCallbackRegistered = true;
    _mediaService.addChangeCallback(_onGalleryChanged);
  }

  void _onGalleryChanged(MethodCall call) {
    debugPrint('Device MediaStore change detected: ${call.method}');
    if (hasPermission) {
      refreshGallery();
    }
  }

  /// Reloads albums, first page of photos, and favorite assets from the device library.
  Future<void> refreshGallery() async {
    _isLoading = true;
    _photosError = null;
    _albumsError = null;
    notifyListeners();

    try {
      await _resolveFavorites();
      await loadAlbums();
      await _loadFirstPagePhotos();
    } catch (e) {
      debugPrint('Error refreshing gallery: $e');
      _photosError ??= 'Failed to refresh gallery: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Loads device albums via [MediaService] and updates [currentAlbum].
  Future<void> loadAlbums() async {
    _isLoadingAlbums = true;
    _albumsError = null;
    notifyListeners();

    try {
      final loadedAlbums = await _mediaService.loadAlbums();
      _albums = loadedAlbums;

      if (_albums.isNotEmpty) {
        if (_currentAlbum == null ||
            !_albums.any((a) => a.id == _currentAlbum!.id)) {
          _currentAlbum = _albums.first;
        } else {
          _currentAlbum =
              _albums.firstWhere((a) => a.id == _currentAlbum!.id);
        }
      } else {
        _currentAlbum = null;
      }
    } catch (e) {
      debugPrint('Error loading albums: $e');
      _albumsError = 'Unable to load albums. Please try again.';
    } finally {
      _isLoadingAlbums = false;
      notifyListeners();
    }
  }

  /// Selects a specific album to display on the main gallery view.
  Future<void> selectAlbum(AlbumItem album) async {
    if (_currentAlbum?.id == album.id) return;
    _currentAlbum = album;
    _photos.clear();
    _currentPage = 0;
    _hasMorePhotos = true;
    _photosError = null;
    notifyListeners();
    await _loadFirstPagePhotos();
  }

  /// Loads a page of [PhotoItem]s for a given [AssetPathEntity] (used by album view).
  Future<List<PhotoItem>> loadAlbumPhotosPage(
    AssetPathEntity album, {
    required int page,
    int size = _pageSize,
  }) async {
    final assets = await _mediaService.loadPhotosPage(
      album,
      page: page,
      size: size,
    );
    return assets
        .map((asset) => PhotoItem(
              asset: asset,
              isFavorite: _favoriteIds.contains(asset.id),
            ))
        .toList();
  }

  Future<void> _loadFirstPagePhotos() async {
    if (_currentAlbum == null) {
      _photos = [];
      _hasMorePhotos = false;
      _photosError = null;
      notifyListeners();
      return;
    }

    _currentPage = 0;
    _hasMorePhotos = true;
    _photosError = null;

    try {
      final assets = await _mediaService.loadPhotosPage(
        _currentAlbum!.pathEntity,
        page: 0,
        size: _pageSize,
      );

      _photos = assets
          .map((asset) => PhotoItem(
                asset: asset,
                isFavorite: _favoriteIds.contains(asset.id),
              ))
          .toList();

      _hasMorePhotos = assets.length == _pageSize;
      _currentPage = 1;
    } catch (e) {
      debugPrint('Error loading first page of photos: $e');
      _photosError = 'Unable to load photos. Please try again.';
    } finally {
      notifyListeners();
    }
  }

  /// Loads the next page of photos for the current album.
  Future<void> loadMorePhotos() async {
    if (_isLoadingMore || !_hasMorePhotos || _currentAlbum == null) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final assets = await _mediaService.loadPhotosPage(
        _currentAlbum!.pathEntity,
        page: _currentPage,
        size: _pageSize,
      );

      if (assets.isNotEmpty) {
        final newPhotos = assets
            .map((asset) => PhotoItem(
                  asset: asset,
                  isFavorite: _favoriteIds.contains(asset.id),
                ))
            .toList();

        _photos.addAll(newPhotos);
        _currentPage++;
        _hasMorePhotos = assets.length == _pageSize;
      } else {
        _hasMorePhotos = false;
      }
    } catch (e) {
      debugPrint('Error loading more photos: $e');
      _photosError = 'Unable to load more photos.';
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Alias for [loadMorePhotos].
  Future<void> loadNextPage() => loadMorePhotos();

  /// Resolves all saved favorite IDs across the whole device library so
  /// [favoritePhotos] works regardless of which photos are currently paged.
  Future<void> _resolveFavorites() async {
    if (_favoriteIds.isEmpty) {
      _resolvedFavorites.clear();
      return;
    }

    try {
      final assets = await _mediaService.loadAssetsByIds(_favoriteIds.toList());
      final existingIds = <String>{};
      final nextMap = <String, PhotoItem>{};

      for (final asset in assets) {
        existingIds.add(asset.id);
        final cached = _resolvedFavorites[asset.id]?.cachedFileSize;
        nextMap[asset.id] = PhotoItem(
          asset: asset,
          isFavorite: true,
          cachedFileSize: cached,
        );
      }

      _resolvedFavorites
        ..clear()
        ..addAll(nextMap);

      // Prune IDs whose assets were permanently deleted outside the app.
      if (existingIds.length != _favoriteIds.length) {
        _favoriteIds
          ..clear()
          ..addAll(existingIds);
        await _preferencesService.setFavoriteIds(_favoriteIds);
      }
    } catch (e) {
      debugPrint('Error resolving favorite assets: $e');
    }
  }

  /// Toggles favorite status of a photo by [id] and persists the change.
  Future<void> toggleFavorite(String id, {AssetEntity? asset}) async {
    final bool nowFavorite;
    if (_favoriteIds.contains(id)) {
      _favoriteIds.remove(id);
      nowFavorite = false;
    } else {
      _favoriteIds.add(id);
      nowFavorite = true;
    }
    await _preferencesService.setFavoriteIds(_favoriteIds);

    AssetEntity? targetAsset = asset;
    final index = _photos.indexWhere((p) => p.id == id);
    if (index != -1) {
      targetAsset ??= _photos[index].asset;
      _photos[index] = _photos[index].copyWith(isFavorite: nowFavorite);
    }

    if (nowFavorite) {
      if (targetAsset == null) {
        final loaded = await _mediaService.loadAssetsByIds([id]);
        if (loaded.isNotEmpty) {
          targetAsset = loaded.first;
        }
      }
      if (targetAsset != null) {
        _resolvedFavorites[id] = PhotoItem(
          asset: targetAsset,
          isFavorite: true,
          cachedFileSize: index != -1 ? _photos[index].cachedFileSize : null,
        );
      }
    } else {
      targetAsset ??= _resolvedFavorites[id]?.asset;
      _resolvedFavorites.remove(id);
    }

    notifyListeners();

    if (targetAsset != null) {
      await _mediaService.toggleSystemFavorite(targetAsset, nowFavorite);
    }
  }

  /// Toggles favorite status for all currently selected photos.
  Future<void> toggleFavoriteSelected() async {
    if (_selectedIds.isEmpty) return;

    final anyNotFavorite =
        _selectedIds.any((id) => !_favoriteIds.contains(id));

    for (final id in _selectedIds) {
      if (anyNotFavorite) {
        _favoriteIds.add(id);
      } else {
        _favoriteIds.remove(id);
      }
    }
    await _preferencesService.setFavoriteIds(_favoriteIds);

    for (var i = 0; i < _photos.length; i++) {
      if (_selectedIds.contains(_photos[i].id)) {
        _photos[i] = _photos[i].copyWith(isFavorite: anyNotFavorite);
      }
    }

    if (anyNotFavorite) {
      final missingIds = <String>[];
      for (final id in _selectedIds) {
        final idx = _photos.indexWhere((p) => p.id == id);
        if (idx != -1) {
          _resolvedFavorites[id] = _photos[idx].copyWith(isFavorite: true);
        } else if (!_resolvedFavorites.containsKey(id)) {
          missingIds.add(id);
        }
      }
      if (missingIds.isNotEmpty) {
        final resolved = await _mediaService.loadAssetsByIds(missingIds);
        for (final asset in resolved) {
          _resolvedFavorites[asset.id] =
              PhotoItem(asset: asset, isFavorite: true);
        }
      }
    } else {
      for (final id in _selectedIds) {
        _resolvedFavorites.remove(id);
      }
    }

    clearSelection();
  }

  /// Permanently deletes a single photo and refreshes album counts.
  Future<bool> deletePhoto(String id) async {
    try {
      final deletedIds = await _mediaService.deletePhotosByIds([id]);
      if (deletedIds.contains(id)) {
        _photos.removeWhere((p) => p.id == id);
        _selectedIds.remove(id);
        _favoriteIds.remove(id);
        _resolvedFavorites.remove(id);
        await _preferencesService.setFavoriteIds(_favoriteIds);
        if (_selectedIds.isEmpty) {
          _isMultiSelectMode = false;
        }
        notifyListeners();
        await loadAlbums();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error deleting photo $id: $e');
      return false;
    }
  }

  /// Permanently deletes all currently selected photos and refreshes album counts.
  Future<int> deleteSelected() async {
    if (_selectedIds.isEmpty) return 0;
    try {
      final idsToDelete = _selectedIds.toList();
      final deletedIds = await _mediaService.deletePhotosByIds(idsToDelete);
      final deletedSet = deletedIds.toSet();

      _photos.removeWhere((p) => deletedSet.contains(p.id));
      _selectedIds.removeAll(deletedSet);
      _favoriteIds.removeAll(deletedSet);
      for (final id in deletedSet) {
        _resolvedFavorites.remove(id);
      }
      await _preferencesService.setFavoriteIds(_favoriteIds);

      if (_selectedIds.isEmpty) {
        _isMultiSelectMode = false;
      }
      notifyListeners();
      if (deletedIds.isNotEmpty) {
        await loadAlbums();
      }
      return deletedIds.length;
    } catch (e) {
      debugPrint('Error deleting selected photos: $e');
      return 0;
    }
  }

  /// Filters and sorts a photo list based on [_searchQuery] and [_currentSort].
  List<PhotoItem> _filterAndSortPhotos(List<PhotoItem> source) {
    var result = List<PhotoItem>.from(source);

    if (_searchQuery.isNotEmpty) {
      result = result.where((photo) {
        return photo.name.toLowerCase().contains(_searchQuery);
      }).toList();
    }

    switch (_currentSort) {
      case SortOption.dateDesc:
        result.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
        break;
      case SortOption.dateAsc:
        result.sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
        break;
      case SortOption.nameAsc:
        result
            .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case SortOption.nameDesc:
        result
            .sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case SortOption.sizeDesc:
        result.sort((a, b) => b.sortableSize.compareTo(a.sortableSize));
        break;
    }

    return result;
  }

  /// Captures a new photo via camera, saves it to MediaStore, and refreshes gallery.
  Future<bool> capturePhotoFromCamera() async {
    try {
      final savedAsset = await _mediaService.capturePhotoFromCamera();
      if (savedAsset == null) return false;
      await refreshGallery();
      return true;
    } catch (e) {
      debugPrint('Error capturing photo from camera: $e');
      return false;
    }
  }

  /// Shares a single [PhotoItem] via the native share sheet.
  Future<void> sharePhoto(PhotoItem photo) async {
    try {
      await _mediaService.sharePhotos([photo], text: photo.name);
    } catch (e) {
      debugPrint('Error sharing photo: $e');
    }
  }

  /// Shares all currently selected photos (or a provided list of [PhotoItem]s).
  Future<void> shareSelected({List<PhotoItem>? photos}) async {
    final toShare = photos ?? selectedPhotos;
    if (toShare.isEmpty) return;
    try {
      await _mediaService.sharePhotos(toShare);
    } catch (e) {
      debugPrint('Error sharing selected photos: $e');
    }
  }

  /// Toggles multi-select membership for [id].
  void toggleSelect(String id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
      if (_selectedIds.isEmpty) {
        _isMultiSelectMode = false;
      }
    } else {
      _selectedIds.add(id);
      _isMultiSelectMode = true;
    }
    notifyListeners();
  }

  /// Enters multi-select mode with [initialId] selected.
  void enterMultiSelect(String initialId) {
    _isMultiSelectMode = true;
    _selectedIds.add(initialId);
    notifyListeners();
  }

  /// Selects all provided [photos], or all currently [filteredPhotos] if omitted.
  void selectAll({List<PhotoItem>? photos}) {
    final targets = photos ?? filteredPhotos;
    _isMultiSelectMode = true;
    _selectedIds.clear();
    for (final photo in targets) {
      _selectedIds.add(photo.id);
    }
    notifyListeners();
  }

  /// Clears all selections and exits multi-select mode.
  void clearSelection() {
    _selectedIds.clear();
    _isMultiSelectMode = false;
    notifyListeners();
  }

  /// Toggles grid vs. list view and persists the choice.
  Future<void> toggleViewMode() async {
    _isGridView = !_isGridView;
    notifyListeners();
    await _preferencesService.setIsGridView(_isGridView);
  }

  /// Updates the grid column count (clamped to 2..5) and persists it.
  Future<void> setColumnCount(int count) async {
    final clamped =
        count.clamp(AppConstants.minColumns, AppConstants.maxColumns);
    if (_columnCount == clamped) return;
    _columnCount = clamped;
    notifyListeners();
    await _preferencesService.setColumnCount(clamped);
  }

  /// Updates active sorting option.
  void setSortOption(SortOption sort) {
    _currentSort = sort;
    notifyListeners();
  }

  /// Updates search filter query.
  void setSearchQuery(String query) {
    _searchQuery = query.trim().toLowerCase();
    notifyListeners();
  }

  /// Updates theme mode and persists the choice.
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _preferencesService.setThemeMode(mode);
  }

  /// Clears in-memory photo list and selection.
  Future<void> clearAllPhotos() async {
    _photos.clear();
    clearSelection();
  }

  @override
  void dispose() {
    if (_isChangeCallbackRegistered) {
      _mediaService.removeChangeCallback(_onGalleryChanged);
      _isChangeCallbackRegistered = false;
    }
    super.dispose();
  }
}
