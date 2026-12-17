import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';
import '../models/photo_item.dart';
import '../providers/gallery_provider.dart';
import '../utils/constants.dart';
import '../widgets/date_section_header.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/photo_tile.dart';
import '../widgets/pinch_column_wrapper.dart';
import 'albums_screen.dart';
import 'full_screen_viewer.dart';
import 'permission_screen.dart';

/// Primary gallery home screen with Material 3 tabs for **Photos** (timeline
/// grouped by date) and **Albums** (device media folders).
///
/// Supports search, sorting, grid/list toggle, 2-finger pinch column scaling
/// (2-5 columns), multi-select batch actions, quick slideshow, and camera capture.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchExpanded = false;
  String _albumSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging && mounted) {
      setState(() {});
    }
  }

  /// Lazy loading listener: loads next page when scrolling within 400px of bottom.
  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.position.pixels;
      if (maxScroll - currentScroll <= 400) {
        final provider = Provider.of<GalleryProvider>(context, listen: false);
        if (!provider.isLoadingMore && provider.hasMorePhotos) {
          provider.loadNextPage();
        }
      }
    }
  }

  /// Opens the full-screen photo viewer (optionally auto-starting slideshow).
  void _openViewer(
    BuildContext context,
    List<PhotoItem> photos,
    int index, {
    bool autoStartSlideshow = false,
  }) {
    if (photos.isEmpty) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return FadeTransition(
            opacity: animation,
            child: FullScreenViewer(
              initialPhotos: photos,
              initialIndex: index,
              autoStartSlideshow: autoStartSlideshow,
            ),
          );
        },
      ),
    );
  }

  /// Captures a photo using the device camera and adds it to the gallery.
  Future<void> _clickPhoto(BuildContext context, GalleryProvider provider) async {
    try {
      final added = await provider.capturePhotoFromCamera();
      if (added && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo clicked and added to gallery!'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Camera error: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Confirmation dialog for deleting multi-selected photos.
  Future<void> _confirmDeleteSelected(GalleryProvider provider) async {
    final count = provider.selectedCount;
    if (count == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Selected Photos?'),
        content: Text(
          'Are you sure you want to permanently delete $count selected photo${count > 1 ? 's' : ''} from your device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final deletedCount = await provider.deleteSelected();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            deletedCount > 0
                ? 'Deleted $deletedCount photo${deletedCount == 1 ? '' : 's'}'
                : 'No photos were deleted.',
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSearchInput(String value, GalleryProvider provider) {
    if (_tabController.index == 0) {
      provider.setSearchQuery(value);
    } else {
      setState(() {
        _albumSearchQuery = value;
      });
    }
  }

  void _clearSearch(GalleryProvider provider) {
    _searchController.clear();
    provider.setSearchQuery('');
    setState(() {
      _albumSearchQuery = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final provider = Provider.of<GalleryProvider>(context);

    if (!provider.hasPermission) {
      return const PermissionScreen();
    }

    final photos = provider.filteredPhotos;
    final isMultiSelect = provider.isMultiSelectMode;
    final isPhotosTab = _tabController.index == 0;

    final double bottomHeight =
        (isMultiSelect ? 0.0 : 46.0) +
        (_isSearchExpanded && !isMultiSelect ? 56.0 : 0.0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        leading: isMultiSelect
            ? IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Exit selection',
                onPressed: provider.clearSelection,
              )
            : null,
        title: isMultiSelect
            ? Text(
                '${provider.selectedCount} Selected',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.appName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    isPhotosTab
                        ? '${provider.totalCount} photo${provider.totalCount == 1 ? '' : 's'}'
                        : '${provider.albums.length} device album${provider.albums.length == 1 ? '' : 's'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
        actions: isMultiSelect
            ? [
                IconButton(
                  icon: const Icon(Icons.select_all_rounded),
                  tooltip: 'Select All',
                  onPressed: provider.selectAll,
                ),
                IconButton(
                  icon: const Icon(Icons.favorite_outline_rounded),
                  tooltip: 'Favorite Selected',
                  onPressed: provider.toggleFavoriteSelected,
                ),
                IconButton(
                  icon: const Icon(Icons.share_rounded),
                  tooltip: 'Share Selected',
                  onPressed: provider.shareSelected,
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  tooltip: 'Delete Selected',
                  onPressed: () => _confirmDeleteSelected(provider),
                ),
              ]
            : [
                IconButton(
                  icon: Icon(
                    _isSearchExpanded
                        ? Icons.search_off_rounded
                        : Icons.search_rounded,
                  ),
                  tooltip: _isSearchExpanded ? 'Close Search' : 'Search',
                  onPressed: () {
                    setState(() {
                      _isSearchExpanded = !_isSearchExpanded;
                      if (!_isSearchExpanded) {
                        _clearSearch(provider);
                      }
                    });
                  },
                ),
                if (isPhotosTab) ...[
                  if (photos.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.slideshow_rounded),
                      tooltip: 'Start Slideshow',
                      onPressed: () => _openViewer(
                        context,
                        photos,
                        0,
                        autoStartSlideshow: true,
                      ),
                    ),
                  IconButton(
                    icon: Icon(
                      provider.isGridView
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                    ),
                    tooltip:
                        provider.isGridView ? 'Switch to List' : 'Switch to Grid',
                    onPressed: provider.toggleViewMode,
                  ),
                  PopupMenuButton<SortOption>(
                    icon: const Icon(Icons.sort_rounded),
                    tooltip: 'Sort photos',
                    onSelected: provider.setSortOption,
                    itemBuilder: (context) => SortOption.values.map((sort) {
                      final isSelected = provider.currentSort == sort;
                      return PopupMenuItem(
                        value: sort,
                        child: Row(
                          children: [
                            Icon(
                              sort.icon,
                              size: 18,
                              color: isSelected ? colorScheme.primary : null,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              sort.label,
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected ? colorScheme.primary : null,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ] else
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Refresh Albums',
                    onPressed: provider.loadAlbums,
                  ),
              ],
        bottom: bottomHeight > 0
            ? PreferredSize(
                preferredSize: Size.fromHeight(bottomHeight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isSearchExpanded && !isMultiSelect)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: (val) => _handleSearchInput(val, provider),
                          decoration: InputDecoration(
                            hintText: isPhotosTab
                                ? 'Search photos by name...'
                                : 'Search albums by name...',
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 20),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () => _clearSearch(provider),
                                  )
                                : null,
                            filled: true,
                            fillColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    if (!isMultiSelect)
                      TabBar(
                        controller: _tabController,
                        dividerColor:
                            colorScheme.outlineVariant.withValues(alpha: 0.4),
                        tabs: const [
                          Tab(
                            height: 44,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.photo_library_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Photos'),
                              ],
                            ),
                          ),
                          Tab(
                            height: 44,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.photo_album_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Albums'),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              )
            : null,
      ),
      body: TabBarView(
        controller: _tabController,
        physics: isMultiSelect
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        children: [
          _buildPhotosTab(context, provider, photos, isMultiSelect),
          AlbumsGridBody(searchQuery: _albumSearchQuery),
        ],
      ),
      floatingActionButton: isMultiSelect
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _clickPhoto(context, provider),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Click Photo'),
            ),
    );
  }

  Widget _buildPhotosTab(
    BuildContext context,
    GalleryProvider provider,
    List<PhotoItem> photos,
    bool isMultiSelect,
  ) {
    final grouped = provider.dateGroupedPhotos;
    final columns = provider.columnCount;

    return PinchColumnWrapper(
      columnCount: columns,
      onColumnCountChanged: provider.setColumnCount,
      enabled: provider.isGridView && !isMultiSelect,
      child: RefreshIndicator(
        onRefresh: provider.refreshGallery,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            if (provider.isLoading && photos.isEmpty)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else if (provider.photosError != null && photos.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorStateWidget(
                  title: 'Unable to Load Photos',
                  message: provider.photosError!,
                  onRetry: provider.refreshGallery,
                ),
              )
            else if (photos.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateWidget(
                  icon: provider.searchQuery.isNotEmpty
                      ? Icons.search_off_rounded
                      : Icons.camera_alt_outlined,
                  title: provider.searchQuery.isNotEmpty
                      ? 'No matching photos'
                      : 'No photos yet',
                  subtitle: provider.searchQuery.isNotEmpty
                      ? 'No photos matched "${provider.searchQuery}". Try a different keyword.'
                      : 'Click a photo with your camera to view it in your gallery.',
                  primaryButtonText:
                      provider.searchQuery.isNotEmpty ? null : 'Click Photo',
                  primaryButtonIcon: Icons.camera_alt_rounded,
                  onPrimaryAction: provider.searchQuery.isNotEmpty
                      ? null
                      : () => _clickPhoto(context, provider),
                ),
              )
            else ...[
              for (final entry in grouped.entries) ...[
                SliverDateSectionHeader(
                  title: entry.key,
                  count: entry.value.length,
                ),
                if (provider.isGridView)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverMasonryGrid.count(
                      crossAxisCount: columns,
                      mainAxisSpacing: AppConstants.gridSpacing,
                      crossAxisSpacing: AppConstants.gridSpacing,
                      itemBuilder: (context, index) {
                        final photo = entry.value[index];
                        final globalIndex = photos.indexOf(photo);
                        final isSelected =
                            provider.selectedIds.contains(photo.id);

                        return PhotoTile(
                          key: ValueKey(photo.id),
                          photo: photo,
                          index: globalIndex,
                          isGridView: true,
                          isSelected: isSelected,
                          isMultiSelectMode: isMultiSelect,
                          onTap: () {
                            if (isMultiSelect) {
                              provider.toggleSelect(photo.id);
                            } else {
                              _openViewer(context, photos, globalIndex);
                            }
                          },
                          onLongPress: () {
                            if (!isMultiSelect) {
                              provider.enterMultiSelect(photo.id);
                            }
                          },
                          onToggleFavorite: () =>
                              provider.toggleFavorite(photo.id),
                        );
                      },
                      childCount: entry.value.length,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final photo = entry.value[index];
                          final globalIndex = photos.indexOf(photo);
                          final isSelected =
                              provider.selectedIds.contains(photo.id);

                          return PhotoTile(
                            key: ValueKey(photo.id),
                            photo: photo,
                            index: globalIndex,
                            isGridView: false,
                            isSelected: isSelected,
                            isMultiSelectMode: isMultiSelect,
                            onTap: () {
                              if (isMultiSelect) {
                                provider.toggleSelect(photo.id);
                              } else {
                                _openViewer(context, photos, globalIndex);
                              }
                            },
                            onLongPress: () {
                              if (!isMultiSelect) {
                                provider.enterMultiSelect(photo.id);
                              }
                            },
                            onToggleFavorite: () =>
                                provider.toggleFavorite(photo.id),
                          );
                        },
                        childCount: entry.value.length,
                      ),
                    ),
                  ),
              ],
              if (provider.isLoadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 80),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
