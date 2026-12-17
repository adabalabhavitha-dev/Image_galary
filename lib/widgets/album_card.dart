import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/album_item.dart';
import '../utils/constants.dart';

/// A Material 3 card representing a single device album with a cover thumbnail,
/// graceful folder fallback, album name, photo count, and tap ripple.
class AlbumCard extends StatelessWidget {
  final AlbumItem album;
  final int index;
  final VoidCallback onTap;

  const AlbumCard({
    super.key,
    required this.album,
    this.index = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    // Cap stagger delay so large album lists remain snappy.
    final animDelay = ((index % 6) * 25).ms;
    final coverProvider = album.coverThumbnailProvider;

    return Card(
      elevation: 3,
      shadowColor: isDark ? Colors.black54 : Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Album cover thumbnail area
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (coverProvider != null)
                    Image(
                      image: coverProvider,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildCoverFallback(colorScheme),
                    )
                  else
                    _buildCoverFallback(colorScheme),

                  // Bottom gradient overlay for visual depth
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 48,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black54,
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Folder badge top-left
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.folder_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Album title and photo count
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.photo_library_outlined,
                        size: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${album.count} photo${album.count == 1 ? '' : 's'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(
          duration: 200.ms,
          delay: animDelay,
          curve: Curves.easeOut,
        );
  }

  Widget _buildCoverFallback(ColorScheme colorScheme) {
    return Container(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.folder_rounded,
          size: 42,
          color: colorScheme.primary.withValues(alpha: 0.65),
        ),
      ),
    );
  }
}
