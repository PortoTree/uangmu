import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A centralized state representing the visual transform of a single card
/// in the [WavyCardStack].
class CardTransformState {
  final int index;
  final int diff; // index - activeIndex (0 = active center, <0 = above, >0 = below)
  final bool isActive;
  final double scale;
  final double rotation; // In radians
  final double opacity;
  final double translateX;
  final double translateY;
  final double depth; // Shadow elevation / blur
  final int zIndex;

  const CardTransformState({
    required this.index,
    required this.diff,
    required this.isActive,
    required this.scale,
    required this.rotation,
    required this.opacity,
    required this.translateX,
    required this.translateY,
    required this.depth,
    required this.zIndex,
  });
}

typedef WavyCardItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  int index,
  bool isActive,
  int diff,
);

/// An interactive, animated centered wavy card stack inspired by Revolut & Apple Wallet.
///
/// Features:
/// - Active card is prominently centered in the foreground.
/// - Previous cards peek above the active card; next cards peek below.
/// - Bi-directional vertical swipe/scroll gestures (drag up = next, drag down = previous).
/// - Rubber-band spring resistance at stack boundaries (first and last cards).
/// - Tap-to-activate any peeking card with smooth continuous rearrangement.
/// - Top-anchored layout eliminating dead space below headers.
/// - Preserves rigid wavy card clipping without shape distortion.
class WavyCardStack<T> extends StatefulWidget {
  final List<T> items;
  final WavyCardItemBuilder<T> itemBuilder;
  final int activeIndex;
  final ValueChanged<int>? onIndexChanged;
  final double? cardWidth;
  final double cardHeight;
  final double stackSpacing;
  final double scaleFactor;
  final Duration animationDuration;
  final Curve animationCurve;
  final double swipeThreshold;
  final bool enableSwipe;
  final bool enableHover;

  const WavyCardStack({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.activeIndex = 0,
    this.onIndexChanged,
    this.cardWidth,
    this.cardHeight = 185.0,
    this.stackSpacing = 42.0,
    this.scaleFactor = 0.045,
    this.animationDuration = const Duration(milliseconds: 360),
    this.animationCurve = Curves.easeOutCubic,
    this.swipeThreshold = 65.0,
    this.enableSwipe = true,
    this.enableHover = true,
  });

  @override
  State<WavyCardStack<T>> createState() => _WavyCardStackState<T>();
}

class _WavyCardStackState<T> extends State<WavyCardStack<T>>
    with SingleTickerProviderStateMixin {
  late int _activeIndex;
  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;
  bool _isHovered = false;

  late AnimationController _snapController;
  late Animation<Offset> _snapAnimation;

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.activeIndex.clamp(0, math.max(0, widget.items.length - 1));

    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(() {
        setState(() {
          _dragOffset = _snapAnimation.value;
        });
      });
  }

  @override
  void didUpdateWidget(covariant WavyCardStack<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.isEmpty) {
      _activeIndex = 0;
    } else if (_activeIndex >= widget.items.length) {
      _activeIndex = widget.items.length - 1;
    } else if (widget.activeIndex != oldWidget.activeIndex &&
        widget.activeIndex != _activeIndex) {
      _activeIndex = widget.activeIndex.clamp(0, widget.items.length - 1);
    }
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _setActiveIndex(int newIndex) {
    if (widget.items.isEmpty) return;
    final clamped = newIndex.clamp(0, widget.items.length - 1);
    if (clamped == _activeIndex) return;
    HapticFeedback.lightImpact();
    setState(() {
      _activeIndex = clamped;
      _dragOffset = Offset.zero;
      _isDragging = false;
    });
    widget.onIndexChanged?.call(_activeIndex);
  }

  void _onPanStart(DragStartDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    _snapController.stop();
    setState(() {
      _isDragging = true;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    final dy = details.delta.dy;

    // Apply physical rubber-band resistance at list boundaries
    double factor = 0.85;
    if (_activeIndex == 0 && (_dragOffset.dy + dy) > 0) {
      // First card, dragging down
      factor = 0.20;
    } else if (_activeIndex == widget.items.length - 1 && (_dragOffset.dy + dy) < 0) {
      // Last card, dragging up
      factor = 0.20;
    }

    setState(() {
      _dragOffset = Offset(0, _dragOffset.dy + dy * factor);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    setState(() {
      _isDragging = false;
    });

    final velocityDy = details.velocity.pixelsPerSecond.dy;
    final isFlingUp = velocityDy < -450;
    final isFlingDown = velocityDy > 450;
    final isThresholdUp = _dragOffset.dy < -widget.swipeThreshold;
    final isThresholdDown = _dragOffset.dy > widget.swipeThreshold;

    if ((isThresholdUp || isFlingUp) && _activeIndex < widget.items.length - 1) {
      // User swiped up / scrolled down: advance to next card
      _setActiveIndex(_activeIndex + 1);
    } else if ((isThresholdDown || isFlingDown) && _activeIndex > 0) {
      // User swiped down / scrolled up: step back to previous card
      _setActiveIndex(_activeIndex - 1);
    } else {
      // Return smoothly to center resting position
      _snapAnimation = Tween<Offset>(
        begin: _dragOffset,
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _snapController,
          curve: Curves.easeOutBack,
        ),
      );
      _snapController.forward(from: 0.0);
    }
  }

  CardTransformState _computeCardState({
    required int index,
    required int totalCards,
    required double activeTop,
    required double dragProgress,
  }) {
    final int diff = index - _activeIndex;
    final bool isActive = diff == 0;

    if (isActive) {
      final double hoverScale = _isHovered && !_isDragging ? 1.02 : 1.0;
      final double hoverTranslateY = _isHovered && !_isDragging ? -4.0 : 0.0;
      final double dragRotation = (_dragOffset.dy / 1200.0).clamp(-0.035, 0.035);
      final double topPos = activeTop + _dragOffset.dy + hoverTranslateY;

      return CardTransformState(
        index: index,
        diff: 0,
        isActive: true,
        scale: hoverScale,
        rotation: dragRotation,
        opacity: 1.0,
        translateX: 0.0,
        translateY: topPos,
        depth: _isHovered ? 24.0 : 16.0,
        zIndex: 100,
      );
    }

    if (diff < 0) {
      // Cards ABOVE the active card (diff = -1, -2, ...)
      final int dist = diff.abs();
      if (dist == 1) {
        // Immediate previous card: rests at top: 0.0
        final double followDrag = _dragOffset.dy > 0
            ? _dragOffset.dy * 0.55
            : _dragOffset.dy * 0.25;
        final double topPos = 0.0 + followDrag;
        final double progress = (_dragOffset.dy / widget.swipeThreshold).clamp(0.0, 1.0);
        final double scale = (0.95 + (0.05 * progress)).clamp(0.90, 1.0);
        final double opacity = (0.92 + (0.08 * progress)).clamp(0.60, 1.0);

        return CardTransformState(
          index: index,
          diff: diff,
          isActive: false,
          scale: scale,
          rotation: -0.015,
          opacity: opacity,
          translateX: 0.0,
          translateY: topPos,
          depth: 8.0,
          zIndex: 90,
        );
      } else {
        // Cards further above: tucked under diff == -1 with zero opacity
        return CardTransformState(
          index: index,
          diff: diff,
          isActive: false,
          scale: 0.90,
          rotation: -0.025,
          opacity: 0.0,
          translateX: 0.0,
          translateY: 0.0,
          depth: 4.0,
          zIndex: 80 - dist,
        );
      }
    } else {
      // Cards BELOW the active card (diff = 1, 2, ...)
      final int dist = diff;
      if (dist == 1) {
        // Immediate next card: rests at activeTop + stackSpacing
        final double baseTop = activeTop + widget.stackSpacing;
        final double followDrag = _dragOffset.dy < 0
            ? _dragOffset.dy * 0.55
            : _dragOffset.dy * 0.25;
        final double topPos = baseTop + followDrag;
        final double progress = (-_dragOffset.dy / widget.swipeThreshold).clamp(0.0, 1.0);
        final double scale = (0.95 + (0.05 * progress)).clamp(0.90, 1.0);
        final double opacity = (0.92 + (0.08 * progress)).clamp(0.60, 1.0);

        return CardTransformState(
          index: index,
          diff: diff,
          isActive: false,
          scale: scale,
          rotation: 0.012,
          opacity: opacity,
          translateX: 0.0,
          translateY: topPos,
          depth: 8.0,
          zIndex: 90,
        );
      } else if (dist == 2) {
        // Second card below: peeking further down
        final double baseTop = activeTop + (2 * widget.stackSpacing);
        final double followDrag = _dragOffset.dy < 0
            ? _dragOffset.dy * 0.35
            : _dragOffset.dy * 0.15;
        final double topPos = baseTop + followDrag;

        return CardTransformState(
          index: index,
          diff: diff,
          isActive: false,
          scale: 0.90,
          rotation: 0.022,
          opacity: 0.82,
          translateX: 0.0,
          translateY: topPos,
          depth: 6.0,
          zIndex: 85,
        );
      } else {
        // Cards further below: tucked under diff == 2 with zero opacity
        final double baseTop = activeTop + (2 * widget.stackSpacing);
        return CardTransformState(
          index: index,
          diff: diff,
          isActive: false,
          scale: 0.85,
          rotation: 0.030,
          opacity: 0.0,
          translateX: 0.0,
          translateY: baseTop,
          depth: 4.0,
          zIndex: 80 - dist,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();

    final bool hasAbove = _activeIndex > 0;
    final int cardsBelow = count - 1 - _activeIndex;
    final int visibleBelow = math.min(2, math.max(0, cardsBelow));

    // Active card sits at stackSpacing if cards exist above, otherwise at 0.0
    final double activeTop = hasAbove ? widget.stackSpacing : 0.0;

    // Total container height dynamically hugs the visible stack
    final double totalContainerHeight = activeTop + widget.cardHeight + (visibleBelow * widget.stackSpacing);

    final double dragProgress = _isDragging
        ? (_dragOffset.dy.abs() / widget.swipeThreshold).clamp(0.0, 1.0)
        : 0.0;

    final states = List.generate(count, (index) {
      return _computeCardState(
        index: index,
        totalCards: count,
        activeTop: activeTop,
        dragProgress: dragProgress,
      );
    });

    final sortedStates = List<CardTransformState>.from(states)
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = widget.cardWidth ?? constraints.maxWidth;

        return AnimatedContainer(
          duration: widget.animationDuration,
          curve: widget.animationCurve,
          width: width,
          height: totalContainerHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: sortedStates.map((state) {
              final item = widget.items[state.index];
              final isCurrentActive = state.isActive;

              Widget cardWidget = SizedBox(
                width: width,
                height: widget.cardHeight,
                child: widget.itemBuilder(context, item, state.index, isCurrentActive, state.diff),
              );

              if (widget.enableHover && isCurrentActive) {
                cardWidget = MouseRegion(
                  onEnter: (_) => setState(() => _isHovered = true),
                  onExit: (_) => setState(() => _isHovered = false),
                  child: cardWidget,
                );
              }

              if (isCurrentActive) {
                cardWidget = GestureDetector(
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  behavior: HitTestBehavior.opaque,
                  child: cardWidget,
                );
              } else {
                cardWidget = GestureDetector(
                  onTap: () => _setActiveIndex(state.index),
                  behavior: HitTestBehavior.opaque,
                  child: cardWidget,
                );
              }

              final Duration duration = (isCurrentActive && _isDragging)
                  ? Duration.zero
                  : widget.animationDuration;

              return AnimatedPositioned(
                key: ValueKey('wavy_card_${state.index}'),
                duration: duration,
                curve: widget.animationCurve,
                left: 0,
                right: 0,
                top: state.translateY,
                height: widget.cardHeight,
                child: AnimatedScale(
                  duration: duration,
                  curve: widget.animationCurve,
                  scale: state.scale,
                  alignment: state.diff < 0 ? Alignment.bottomCenter : Alignment.topCenter,
                  child: AnimatedRotation(
                    duration: duration,
                    curve: widget.animationCurve,
                    turns: state.rotation / (2 * math.pi),
                    alignment: Alignment.center,
                    child: AnimatedOpacity(
                      duration: duration,
                      curve: widget.animationCurve,
                      opacity: state.opacity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: (0.04 * (state.depth / 8.0)).clamp(0.02, 0.2),
                              ),
                              blurRadius: state.depth,
                              offset: Offset(0, state.depth * 0.4),
                            ),
                          ],
                        ),
                        child: cardWidget,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
