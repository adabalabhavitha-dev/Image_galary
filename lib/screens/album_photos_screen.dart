import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../models/photo_item.dart';
import '../providers/gallery_provider.dart';
import '../utils/constants.dart';
import '../widgets/date_section_header.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/photo_tile.dart';
import '../widgets/pinch_column_wrapper.dart';
import 'full_screen_viewer.dart';

/// Screen displaying photos inside a specific device album
/// (e.g. Camera, Screenshots, WhatsApp Images, Downloads).
///
/// Features date section headers above grids, reliable AssetPathEntity paging,
/// explicit loading/empty/error states, grid/list view toggles, search & sort,
/// batch multi-select actions (including Delete), and FullScreenViewer integration.
class AlbumPhotosScreen extends StatefulWidget {
  final AssetPathEntity album;
  final String? albumName;
  final int? initialCount;

  const AlbumPhotosScreen({
    super.key,
    required this.album,
    this.albumName,
    this.initialCount,
  });

  @override
  State<AlbumPhotosScreen> createState() => _AlbumPhotosScreenState();
}

class _AlbumPhotosScreenState extends State<AlbumPhotosScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  List<PhotoItem> _photos = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 0;
  int _totalCount = 0;
  String? _errorMessage;
  static const int _pageSize = 60;

  bool _isSearchExpanded = false;
  String _searchQuery = '';
  SortOption _currentSort = SortOption.dateDesc;
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _totalCount = widget.initialCount ?? 0;
    _scrollController.addListener(_onScroll);
    _loadInitialAlbumData();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.position.pixels;
      if (maxScroll - currentScroll <= 400 &&
          !_isLoadingMore &&
          _hasMore &&
          !_isLoading) {
        _loadNextAlbumPage();
      }
    }
  }

  Future<void> _loadInitialAlbumData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 0;
      _hasMore = true;
    });

    try {
      final provider = Provider.of<GalleryProvider>(context, listen: false);
      final total = await widget.album.assetCountAsync;
      final items = await provider.loadAlbumPhotosPage(
        widget.album,
        page: 0,
        size: _pageSize,
      );

      if (!mounted) return;

      setState(() {
        _photos = items;
        _totalCount = total;
        _isLoading = false;
        _currentPage = 1;
        _hasMore = items.length == _pageSize;
      });
    } catch (e) {
      debugPrint('Error loading album photos: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Could not load photos from this album. Please try again.';
        });
      }
    }
  }

  Future<void> _loadNextAlbumPage() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final provider = Provider.of<GalleryProvider>(context, listen: false);
      final newItems = await provider.loadAlbumPhotosPage(
        widget.album,
        page: _currentPage,
        size: _pageSize,
      );

      if (!mounted) return;

      final existingIds = _photos.map((p) => p.id).toSet();
      final uniqueNewItems =
          newItems.where((item) => !existingIds.contains(item.id)).toList();

      setState(() {
        _photos.addAll(uniqueNewItems);
        _currentPage++;
        _isLoadingMore = false;
        _hasMore = newItems.length == _pageSize;
      });
    } catch (e) {
      debugPrint('Error loading next album page: $e');
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load more photos.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  List<PhotoItem> _getFilteredAndSortedPhotos(Set<String> favoriteIds) {
    var result = _photos
        .map((p) => p.copyWith(isFavorite: favoriteIds.contains(p.id)))
        .toList();

    if (_searchQuery.isNotEmpty) {
      result = result
          .where((p) => p.name.toLowerCase().contains(_searchQuery))
          .toList();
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
              onPhotoDeleted: (deletedId) {
                if (!mounted) return;
                setState(() {
                  _photos.removeWhere((p) => p.id == deletedId);
                  if (_totalCount > 0) {
                    _totalCount--;
                  }
                });
              },
            ),
          );
        },
      ),
    );
  }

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
      final selectedBefore = Set<String>.from(provider.selectedIds);
      final deletedCount = await provider.deleteSelected();
      if (!mounted) return;

      final deletedIds = selectedBefore.difference(provider.selectedIds);
      if (deletedIds.isNotEmpty) {
        setState(() {
          _photos.removeWhere((p) => deletedIds.contains(p.id));
          _totalCount = (_totalCount - deletedIds.length).clamp(0, _totalCount);
        });
      }

      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            deletedCount > 0
                ? 'Deleted $deletedCount photo${deletedCount == 1 ? '' : 's'}'
                : 'No photos were deleted.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final provider = Provider.of<GalleryProvider>(context);
    final isMultiSelect = provider.isMultiSelectMode;
    final displayPhotos = _getFilteredAndSortedPhotos(provider.favoriteIds);
    final columns = provider.columnCount;
    final displayName = widget.albumName ?? widget.album.name;

    // Group photos by dateHeader
    final Map<String, List<PhotoItem>> grouped = {};
    for (final photo in displayPhotos) {
      final header = photo.dateHeader;
      grouped.putIfAbsent(header, () => []).add(photo);
    }

    return Scaffold(
      body: PinchColumnWrapper(
        columnCount: columns,
        onColumnCountChanged: provider.setColumnCount,
        enabled: _isGridView && !isMultiSelect,
        child: RefreshIndicator(
          onRefresh: _loadInitialAlbumData,
          child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // SliverAppBar
            SliverAppBar(
              pinned: true,
              floating: true,
              expandedHeight:
                  isMultiSelect ? 80.0 : (_isSearchExpanded ? 130.0 : 90.0),
              backgroundColor: theme.scaffoldBackgroundColor,
              surfaceTintColor: Colors.transparent,
              leading: isMultiSelect
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Exit selection',
                      onPressed: provider.clearSelection,
                    )
                  : IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
              title: isMultiSelect
                  ? Text(
                      '${provider.selectedCount} Selected',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$_totalCount photo${_totalCount == 1 ? '' : 's'}',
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
                        onPressed: () =>
                            provider.selectAll(photos: displayPhotos),
                      ),
                      IconButton(
                        icon: const Icon(Icons.favorite_outline_rounded),
                        tooltip: 'Favorite Selected',
                        onPressed: provider.toggleFavoriteSelected,
                      ),
                      IconButton(
                        icon: const Icon(Icons.share_rounded),
                        tooltip: 'Share Selected',
                        onPressed: () {
                          final selected = displayPhotos
                              .where(
                                  (p) => provider.selectedIds.contains(p.id))
                              .toList();
                          provider.shareSelected(photos: selected);
                        },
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
                        tooltip: _isSearchExpanded
                            ? 'Close Search'
                            : 'Search Photos',
                        onPressed: () {
                          setState(() {
                            _isSearchExpanded = !_isSearchExpanded;
                            if (!_isSearchExpanded) {
                              _searchController.clear();
                              _searchQuery = '';
                            }
                          });
                        },
                      ),
                      if (displayPhotos.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.slideshow_rounded),
                          tooltip: 'Start Slideshow',
                          onPressed: () => _openViewer(
                            context,
                            displayPhotos,
                            0,
                            autoStartSlideshow: true,
                          ),
                        ),
                      IconButton(
                        icon: Icon(
                          _isGridView
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                        ),
                        tooltip:
                            _isGridView ? 'Switch to List' : 'Switch to Grid',
                        onPressed: () {
                          setState(() {
                            _isGridView = !_isGridView;
                          });
                        },
                      ),
                      PopupMenuButton<SortOption>(
                        icon: const Icon(Icons.sort_rounded),
                        tooltip: 'Sort photos',
                        onSelected: (sort) {
                          setState(() {
                            _currentSort = sort;
                          });
                        },
                        itemBuilder: (context) => SortOption.values.map((sort) {
                          final isSelected = _currentSort == sort;
                          return PopupMenuItem(
                            value: sort,
                            child: Row(
                              children: [
                                Icon(
                                  sort.icon,
                                  size: 18,
                                  color:
                                      isSelected ? colorScheme.primary : null,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  sort.label,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color:
                                        isSelected ? colorScheme.primary : null,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
              bottom: _isSearchExpanded && !isMultiSelect
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(56),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: (val) {
                            setState(() {
                              _searchQuery = val.trim().toLowerCase();
                            });
                          },
                          decoration: InputDecoration(
                            hintText: 'Search photos in $displayName...',
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 20),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon:
                                        const Icon(Icons.clear_rounded, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {
                                        _searchQuery = '';
                                      });
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    )
                  : null,
            ),

            // Loading state
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            // Error state with Retry button
            else if (_errorMessage != null && displayPhotos.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorStateWidget(
                  title: 'Unable to Load Album',
                  message: _errorMessage!,
                  onRetry: _loadInitialAlbumData,
                ),
              )
            // Empty state
            else if (displayPhotos.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateWidget(
                  icon: _searchQuery.isNotEmpty
                      ? Icons.search_off_rounded
                      : Icons.photo_outlined,
                  title: _searchQuery.isNotEmpty
                      ? 'No matching photos'
                      : 'Album is empty',
                  subtitle: _searchQuery.isNotEmpty
                      ? 'No photos matched "$_searchQuery".'
                      : 'This album does not contain any photos.',
                ),
              )
            else ...[
              // Date group sections with sticky/section headers
              for (final entry in grouped.entries) ...[
                SliverDateSectionHeader(
                  title: entry.key,
                  count: entry.value.length,
                ),
                if (_isGridView)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverMasonryGrid.count(
                      crossAxisCount: columns,
                      mainAxisSpacing: AppConstants.gridSpacing,
                      crossAxisSpacing: AppConstants.gridSpacing,
                      itemBuilder: (context, idx) {
                        final photo = entry.value[idx];
                        final globalIndex = displayPhotos.indexOf(photo);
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
                              _openViewer(context, displayPhotos, globalIndex);
                            }
                          },
                          onLongPress: () {
                            if (!isMultiSelect) {
                              provider.enterMultiSelect(photo.id);
                            }
                          },
                          onToggleFavorite: () => provider.toggleFavorite(
                            photo.id,
                            asset: photo.asset,
                          ),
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
                        (context, idx) {
                          final photo = entry.value[idx];
                          final globalIndex = displayPhotos.indexOf(photo);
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
                                _openViewer(
                                  context,
                                  displayPhotos,
                                  globalIndex,
                                );
                              }
                            },
                            onLongPress: () {
                              if (!isMultiSelect) {
                                provider.enterMultiSelect(photo.id);
                              }
                            },
                            onToggleFavorite: () => provider.toggleFavorite(
                              photo.id,
                              asset: photo.asset,
                            ),
                          );
                        },
                        childCount: entry.value.length,
                      ),
                    ),
                  ),
              ],

              // Loading more spinner at bottom
              if (_isLoadingMore)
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
                child: SizedBox(height: 48),
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }
}
