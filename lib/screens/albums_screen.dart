import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/gallery_provider.dart';
import '../utils/constants.dart';
import '../widgets/album_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import 'album_photos_screen.dart';
import 'permission_screen.dart';

/// Reusable sliver-based body displaying all device albums in a responsive grid.
///
/// Embedded inside [HomeScreen]'s "Albums" tab and also used by standalone
/// [AlbumsScreen] so album loading, error, empty, and tap navigation live in one place.
class AlbumsGridBody extends StatelessWidget {
  final String searchQuery;

  const AlbumsGridBody({
    super.key,
    this.searchQuery = '',
  });

  int _getColumnCount(double screenWidth) {
    if (screenWidth >= 900) return 4;
    if (screenWidth >= 600) return 3;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<GalleryProvider>(context);
    final albums = provider.albums;
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final filteredAlbums = normalizedQuery.isEmpty
        ? albums
        : albums
            .where((a) => a.name.toLowerCase().contains(normalizedQuery))
            .toList();

    final screenWidth = MediaQuery.of(context).size.width;
    final columns = _getColumnCount(screenWidth);

    return RefreshIndicator(
      onRefresh: provider.loadAlbums,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          if (provider.isLoadingAlbums && albums.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (provider.albumsError != null && albums.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorStateWidget(
                title: 'Unable to Load Albums',
                message: provider.albumsError!,
                onRetry: provider.loadAlbums,
              ),
            )
          else if (filteredAlbums.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateWidget(
                icon: normalizedQuery.isNotEmpty
                    ? Icons.search_off_rounded
                    : Icons.folder_open_rounded,
                title: normalizedQuery.isNotEmpty
                    ? 'No matching albums'
                    : 'No albums found',
                subtitle: normalizedQuery.isNotEmpty
                    ? 'No device albums matched "$normalizedQuery".'
                    : 'No media albums were detected on this device.',
                primaryButtonText: 'Refresh Albums',
                primaryButtonIcon: Icons.refresh_rounded,
                onPrimaryAction: provider.loadAlbums,
              ),
            )
          else
            SliverPadding(
              padding: AppConstants.screenPadding,
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppConstants.gridSpacing + 4,
                  crossAxisSpacing: AppConstants.gridSpacing + 4,
                  childAspectRatio: 0.85,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final album = filteredAlbums[index];
                    return AlbumCard(
                      key: ValueKey(album.id),
                      album: album,
                      index: index,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AlbumPhotosScreen(
                              album: album.pathEntity,
                              albumName: album.name,
                              initialCount: album.count,
                            ),
                          ),
                        );
                      },
                    );
                  },
                  childCount: filteredAlbums.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 80),
          ),
        ],
      ),
    );
  }
}

/// Standalone screen wrapper for displaying detected device albums.
class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchExpanded = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final provider = Provider.of<GalleryProvider>(context);

    if (!provider.hasPermission) {
      return const PermissionScreen();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Albums',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${provider.albums.length} device album${provider.albums.length == 1 ? '' : 's'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isSearchExpanded ? Icons.search_off_rounded : Icons.search_rounded,
            ),
            tooltip: _isSearchExpanded ? 'Close Search' : 'Search Albums',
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
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Albums',
            onPressed: provider.loadAlbums,
          ),
          const SizedBox(width: 4),
        ],
        bottom: _isSearchExpanded
            ? PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search albums by name...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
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
      body: AlbumsGridBody(searchQuery: _searchQuery),
    );
  }
}
