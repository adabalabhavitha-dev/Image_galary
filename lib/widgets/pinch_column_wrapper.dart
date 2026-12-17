import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Wraps a scrollable photo grid so 2-finger pinch gestures adjust the column
/// count between [minColumns] and [maxColumns] without competing with 1-finger
/// vertical scrolling.
class PinchColumnWrapper extends StatefulWidget {
  final int columnCount;
  final ValueChanged<int> onColumnCountChanged;
  final int minColumns;
  final int maxColumns;
  final bool enabled;
  final Widget child;

  const PinchColumnWrapper({
    super.key,
    required this.columnCount,
    required this.onColumnCountChanged,
    this.minColumns = AppConstants.minColumns,
    this.maxColumns = AppConstants.maxColumns,
    this.enabled = true,
    required this.child,
  });

  @override
  State<PinchColumnWrapper> createState() => _PinchColumnWrapperState();
}

class _PinchColumnWrapperState extends State<PinchColumnWrapper> {
  // Track raw pointer positions in a Listener so single-finger vertical scrolling
  // in the child CustomScrollView never loses in the gesture arena.
  final Map<int, Offset> _pointerPositions = {};
  double? _initialPinchDistance;
  DateTime _lastColumnChange = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _badgeTimer;
  int? _badgeColumns;
  bool _showBadge = false;

  static const Duration _cooldown = Duration(milliseconds: 350);
  static const double _pinchOutScaleThreshold = 1.25;
  static const double _pinchInScaleThreshold = 0.78;

  @override
  void dispose() {
    _badgeTimer?.cancel();
    super.dispose();
  }

  double? _computeTwoPointerDistance() {
    if (_pointerPositions.length < 2) return null;
    final positions = _pointerPositions.values.take(2).toList();
    return (positions[0] - positions[1]).distance;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _pointerPositions[event.pointer] = event.position;
    if (_pointerPositions.length >= 2) {
      _initialPinchDistance ??= _computeTwoPointerDistance();
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_pointerPositions.containsKey(event.pointer)) return;
    _pointerPositions[event.pointer] = event.position;

    if (!widget.enabled || _pointerPositions.length < 2) return;

    final initialDistance = _initialPinchDistance;
    final currentDistance = _computeTwoPointerDistance();
    if (initialDistance == null ||
        currentDistance == null ||
        initialDistance <= 10.0) {
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastColumnChange) < _cooldown) return;

    final scale = currentDistance / initialDistance;
    int? targetColumns;

    // Spreading fingers apart zooms in on thumbnails -> fewer columns.
    if (scale >= _pinchOutScaleThreshold) {
      targetColumns =
          (widget.columnCount - 1).clamp(widget.minColumns, widget.maxColumns);
    } else if (scale <= _pinchInScaleThreshold) {
      // Pinching fingers together zooms out -> more columns.
      targetColumns =
          (widget.columnCount + 1).clamp(widget.minColumns, widget.maxColumns);
    }

    if (targetColumns != null && targetColumns != widget.columnCount) {
      _lastColumnChange = now;
      _initialPinchDistance = currentDistance;
      widget.onColumnCountChanged(targetColumns);
      _displayColumnBadge(targetColumns);
    }
  }

  void _handlePointerUpOrCancel(int pointerId) {
    _pointerPositions.remove(pointerId);
    if (_pointerPositions.length < 2) {
      _initialPinchDistance = null;
    }
  }

  void _displayColumnBadge(int columns) {
    _badgeTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _badgeColumns = columns;
      _showBadge = true;
    });
    _badgeTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() {
          _showBadge = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (event) => _handlePointerUpOrCancel(event.pointer),
      onPointerCancel: (event) => _handlePointerUpOrCancel(event.pointer),
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  opacity: _showBadge ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.inverseSurface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.grid_view_rounded,
                          size: 16,
                          color: colorScheme.onInverseSurface,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_badgeColumns ?? widget.columnCount} columns',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onInverseSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
