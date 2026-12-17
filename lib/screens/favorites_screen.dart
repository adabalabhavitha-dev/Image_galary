import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';
import '../models/photo_item.dart';
import '../providers/gallery_provider.dart';
import '../utils/constants.dart';
import '../widgets/empty_state.dart';
import '../widgets/photo_tile.dart';
import '../widgets/pinch_column_wrapper.dart';
import 'full_screen_viewer.dart';

/// Screen dedicated to displaying photos marked as favorites across the entire
/// device library, with pinch-to-resize columns, slideshow, and batch multi-select.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  /// Opens the full-screen photo viewer using the favorites collection.
  void _openViewer(
    BuildContext context,
    List<PhotoItem> favorites,
    int index, {
    bool autoStartSlideshow = false,
  }) {
    if (favorites.isEmpty) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return FadeTransition(
            opacity: animation,
            child: FullScreenViewer(
              initialPhotos: favorites,
              initialIndex: index,
              autoStartSlideshow: autoStartSlideshow,
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteSelected(
    BuildContext context,
    GalleryProvider provider,
  ) async {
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

    if (confirmed == true && context.mounted) {
      final deletedCount = await provider.deleteSelected();
      if (!context.mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = Provider.of<GalleryProvider>(context);
    final favorites = provider.favoritePhotos;
    final isMultiSelect = provider.isMultiSelectMode;
    final columns = provider.columnCount;

    return Scaffold(
      body: PinchColumnWrapper(
        columnCount: columns,
        onColumnCountChanged: provider.setColumnCount,
        enabled: provider.isGridView && !isMultiSelect,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // Pinned App Bar with title, slideshow, and multi-select actions
            SliverAppBar(
              pinned: true,
              floating: true,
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
                  ? Text('${provider.selectedCount} Selected')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Favorites',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${favorites.length} saved photo${favorites.length == 1 ? '' : 's'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
              actions: isMultiSelect
                  ? [
                      IconButton(
                        icon: const Icon(Icons.select_all_rounded),
                        tooltip: 'Select All',
                        onPressed: () => provider.selectAll(photos: favorites),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.favorite_rounded,
                          color: AppConstants.favoriteColor,
                        ),
                        tooltip: 'Toggle favorite',
                        onPressed: provider.toggleFavoriteSelected,
                      ),
                      IconButton(
                        icon: const Icon(Icons.share_rounded),
                        tooltip: 'Share selected',
                        onPressed: () {
                          final selected = favorites
                              .where((p) => provider.selectedIds.contains(p.id))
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
                        onPressed: () =>
                            _confirmDeleteSelected(context, provider),
                      ),
                    ]
                  : [
                      if (favorites.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.slideshow_rounded),
                          tooltip: 'Start Slideshow',
                          onPressed: () => _openViewer(
                            context,
                            favorites,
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
                        tooltip: provider.isGridView
                            ? 'Switch to List'
                            : 'Switch to Grid',
                        onPressed: provider.toggleViewMode,
                      ),
                    ],
            ),

            // Content
            if (favorites.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateWidget(
                  icon: Icons.favorite_border_rounded,
                  title: 'No favorites yet',
                  subtitle:
                      'Tap the heart icon on any photo in your gallery to collect your favorite memories here.',
                ),
              )
            else if (provider.isGridView)
              SliverPadding(
                padding: AppConstants.screenPadding,
                sliver: SliverMasonryGrid.count(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppConstants.gridSpacing,
                  crossAxisSpacing: AppConstants.gridSpacing,
                  itemBuilder: (context, index) {
                    final photo = favorites[index];
                    final isSelected = provider.selectedIds.contains(photo.id);

                    return PhotoTile(
                      key: ValueKey(photo.id),
                      photo: photo,
                      index: index,
                      isGridView: true,
                      isSelected: isSelected,
                      isMultiSelectMode: isMultiSelect,
                      onTap: () {
                        if (isMultiSelect) {
                          provider.toggleSelect(photo.id);
                        } else {
                          _openViewer(context, favorites, index);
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
                  childCount: favorites.length,
                ),
              )
            else
              SliverPadding(
                padding: AppConstants.screenPadding,
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final photo = favorites[index];
                      final isSelected =
                          provider.selectedIds.contains(photo.id);

                      return PhotoTile(
                        key: ValueKey(photo.id),
                        photo: photo,
                        index: index,
                        isGridView: false,
                        isSelected: isSelected,
                        isMultiSelectMode: isMultiSelect,
                        onTap: () {
                          if (isMultiSelect) {
                            provider.toggleSelect(photo.id);
                          } else {
                            _openViewer(context, favorites, index);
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
                    childCount: favorites.length,
                  ),
                ),
              ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 32),
            ),
          ],
        ),
      ),
    );
  }
}
