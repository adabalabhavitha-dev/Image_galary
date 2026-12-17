import 'package:flutter/material.dart';

/// Reusable date group header displaying a date label (e.g. "Today",
/// "Yesterday", or "December 2026") alongside a rounded photo count badge.
class DateSectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final EdgeInsetsGeometry padding;

  const DateSectionHeader({
    super.key,
    required this.title,
    required this.count,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sliver wrapper around [DateSectionHeader] for use directly inside [CustomScrollView].
class SliverDateSectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final EdgeInsetsGeometry padding;

  const SliverDateSectionHeader({
    super.key,
    required this.title,
    required this.count,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: DateSectionHeader(
        title: title,
        count: count,
        padding: padding,
      ),
    );
  }
}
