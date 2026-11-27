import 'dart:math' as math;
import 'package:flutter/material.dart';

enum StackDirection {
  up,
  down,
}

/// A centralized state representing the visual properties of a single card
/// in the [WavyCardStack].
class CardTransformState {
  final int index;
  final int relativeIndex; // 0 = active front card, 1 = next card, etc.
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
    required this.relativeIndex,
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

/// An interactive, animated wavy card stack inspired by premium physical card decks.
///
/// Features:
/// - Pure vertical swipe gesture on the active card with spring snapback.
/// - Top-anchored layout eliminating unnecessary spacing below headers.
/// - Dynamic depth, subtle rotation, scaling, and elevation per stack layer.
/// - Hover elevation on desktop / pointer platforms.
/// - Tap-to-activate any background card with continuous stack rearrangement.
/// - Preserves rigid wavy card clipping without shape distortion.
class WavyCardStack<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index, bool isActive) itemBuilder;
  final int activeIndex;
  final ValueChanged<int>? onIndexChanged;
  final double? cardWidth;
  final double cardHeight;
  final double stackSpacing;
  final double scaleFactor;
  final int maxVisibleCards;
  final Duration animationDuration;
  final Curve animationCurve;
  final double swipeThreshold;
  final bool enableSwipe;
  final bool enableHover;
  final StackDirection stackDirection;

  const WavyCardStack({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.activeIndex = 0,
    this.onIndexChanged,
    this.cardWidth,
    this.cardHeight = 185.0,
    this.stackSpacing = 36.0,
    this.scaleFactor = 0.045,
    this.maxVisibleCards = 4,
    this.animationDuration = const Duration(milliseconds: 380),
    this.animationCurve = Curves.easeOutCubic,
    this.swipeThreshold = 75.0,
    this.enableSwipe = true,
    this.enableHover = true,
    this.stackDirection = StackDirection.down,
  });

  @override
  State<WavyCardStack<T>> createState() => _WavyCardStackState<T>();
}

class _WavyCardStackState<T> extends State<WavyCardStack<T>>
    with TickerProviderStateMixin {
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
      duration: const Duration(milliseconds: 300),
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
    setState(() {
      _activeIndex = clamped;
      _dragOffset = Offset.zero;
      _isDragging = false;
    });
    widget.onIndexChanged?.call(_activeIndex);
  }

  void _onSwipeNext() {
    if (widget.items.length <= 1) return;
    final nextIndex = (_activeIndex + 1) % widget.items.length;
    _setActiveIndex(nextIndex);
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
    setState(() {
      // Pure vertical swipe tracking with smooth physical resistance
      _dragOffset = Offset(0, _dragOffset.dy + details.delta.dy * 0.85);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    setState(() {
      _isDragging = false;
    });

    final velocityDy = details.velocity.pixelsPerSecond.dy;
    final isFling = velocityDy.abs() > 650;
    final isPastThreshold = _dragOffset.dy.abs() > widget.swipeThreshold;

    if (isPastThreshold || isFling) {
      _onSwipeNext();
    } else {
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
    required int maxK,
    required double dragProgress,
  }) {
    int relativeIndex = (index - _activeIndex) % totalCards;
    if (relativeIndex < 0) relativeIndex += totalCards;

    final bool isActive = relativeIndex == 0;

    if (isActive) {
      final double hoverScale = _isHovered && !_isDragging ? 1.02 : 1.0;
      final double hoverTranslateY = _isHovered && !_isDragging ? -6.0 : 0.0;
      final double dragRotation = (_dragOffset.dy / 1000.0).clamp(-0.04, 0.04);
      final double topPos = (maxK * widget.stackSpacing) + _dragOffset.dy + hoverTranslateY;

      return CardTransformState(
        index: index,
        relativeIndex: 0,
        isActive: true,
        scale: hoverScale,
        rotation: dragRotation,
        opacity: 1.0,
        translateX: 0.0,
        translateY: topPos,
        depth: _isHovered ? 24.0 : 16.0,
        zIndex: totalCards + 10,
      );
    }

    if (relativeIndex <= maxK) {
      // Background cards subtly advance as active card is pulled vertically
      final double effectiveK = relativeIndex - (dragProgress * 0.35);
      final double topPos = (maxK - effectiveK) * widget.stackSpacing;
      final double scale = (1.0 - (effectiveK * widget.scaleFactor)).clamp(0.7, 1.0);
      final double rotation = (relativeIndex.isOdd ? -0.012 : 0.012) * relativeIndex;
      final double opacity = (1.0 - (relativeIndex * 0.12)).clamp(0.4, 1.0);
      final double depth = (12.0 - relativeIndex * 2.5).clamp(2.0, 12.0);

      return CardTransformState(
        index: index,
        relativeIndex: relativeIndex,
        isActive: false,
        scale: scale,
        rotation: rotation,
        opacity: opacity,
        translateX: 0.0,
        translateY: topPos,
        depth: depth,
        zIndex: totalCards - relativeIndex,
      );
    }

    // Hidden cards beyond max visible
    return CardTransformState(
      index: index,
      relativeIndex: relativeIndex,
      isActive: false,
      scale: 1.0 - (widget.maxVisibleCards * widget.scaleFactor),
      rotation: 0.0,
      opacity: 0.0,
      translateX: 0.0,
      translateY: 0.0,
      depth: 0.0,
      zIndex: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();

    final double dragProgress = _isDragging
        ? (_dragOffset.dy.abs() / widget.swipeThreshold).clamp(0.0, 1.0)
        : 0.0;

    // Number of background cards actually visible
    final int maxK = math.max(0, math.min(count - 1, widget.maxVisibleCards - 1));
    // Dynamic height based strictly on the visible cards - zero extra dead space!
    final double totalContainerHeight = widget.cardHeight + (maxK * widget.stackSpacing);

    final states = List.generate(count, (index) {
      return _computeCardState(
        index: index,
        totalCards: count,
        maxK: maxK,
        dragProgress: dragProgress,
      );
    });

    final sortedStates = List<CardTransformState>.from(states)
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = widget.cardWidth ?? constraints.maxWidth;

        return SizedBox(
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
                child: widget.itemBuilder(context, item, state.index, isCurrentActive),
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
                  alignment: Alignment.topCenter,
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
