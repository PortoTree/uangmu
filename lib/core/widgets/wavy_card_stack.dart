import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Centralized visual state representing a single card's continuous transform
/// in [WavyCardStack].
class CardTransformState {
  final int index;
  final double diff; // Continuous distance from scroll position (0.0 = center)
  final bool isActive;
  final double scale;
  final double rotation; // In radians
  final double opacity;
  final double translateX;
  final double translateY;
  final double depth; // Shadow elevation / blur
  final double zPriority; // Continuous paint order priority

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
    required this.zPriority,
  });
}

typedef WavyCardItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  int index,
  bool isActive,
  double diff,
);

/// An interactive, 60fps physics-driven centered wavy card stack.
///
/// Uses a single continuous fractional scroll position driven directly by vertical
/// drag gestures and [SpringSimulation] momentum, eliminating discrete layout jumps
/// and gesture-arena fights with parent scroll views.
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
    this.stackSpacing = 46.0,
    this.scaleFactor = 0.045,
    this.animationDuration = const Duration(milliseconds: 360),
    this.animationCurve = Curves.easeOutCubic,
    this.swipeThreshold = 55.0,
    this.enableSwipe = true,
    this.enableHover = true,
  });

  @override
  State<WavyCardStack<T>> createState() => _WavyCardStackState<T>();
}

class _WavyCardStackState<T> extends State<WavyCardStack<T>>
    with SingleTickerProviderStateMixin {
  static const double _dragStepPixels = 115.0;
  static final SpringDescription _springDescription = SpringDescription(
    mass: 1.0,
    stiffness: 240.0,
    damping: 28.0,
  );

  late AnimationController _controller;
  double _position = 0.0;
  int _lastReportedIndex = 0;
  int _dragStartIndex = 0;
  bool _isDragging = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    final maxIdx = math.max(0, widget.items.length - 1);
    _position = widget.activeIndex.clamp(0, maxIdx).toDouble();
    _lastReportedIndex = _position.round();

    _controller = AnimationController.unbounded(
      value: _position,
      vsync: this,
    )..addListener(_onControllerTick);
  }

  void _onControllerTick() {
    if (!mounted) return;
    setState(() {
      _position = _controller.value;
    });
    _maybeReportNearestIndex();
  }

  void _maybeReportNearestIndex() {
    if (widget.items.isEmpty) return;
    final nearest = _position.round().clamp(0, widget.items.length - 1);
    if (nearest != _lastReportedIndex) {
      _lastReportedIndex = nearest;
      widget.onIndexChanged?.call(nearest);
    }
  }

  @override
  void didUpdateWidget(covariant WavyCardStack<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.isEmpty) {
      _controller.stop();
      _position = 0.0;
      _lastReportedIndex = 0;
      return;
    }

    final maxIdx = widget.items.length - 1;
    if (_position > maxIdx) {
      _controller.stop();
      _position = maxIdx.toDouble();
      _controller.value = _position;
      _lastReportedIndex = maxIdx;
    } else if (!_isDragging &&
        widget.activeIndex != oldWidget.activeIndex &&
        widget.activeIndex != _lastReportedIndex) {
      _animateToIndex(widget.activeIndex);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerTick);
    _controller.dispose();
    super.dispose();
  }

  void _animateToIndex(int targetIndex, {double initialVelocity = 0.0}) {
    if (widget.items.isEmpty) return;
    final clamped = targetIndex.clamp(0, widget.items.length - 1);
    if (clamped != _lastReportedIndex) {
      HapticFeedback.lightImpact();
    }

    _controller.value = _position;
    final simulation = SpringSimulation(
      _springDescription,
      _position,
      clamped.toDouble(),
      initialVelocity.clamp(-5.5, 5.5),
    );
    _controller.animateWith(simulation);
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    _controller.stop();
    setState(() {
      _isDragging = true;
      _dragStartIndex = _position.round().clamp(0, widget.items.length - 1);
    });
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    final maxIdx = (widget.items.length - 1).toDouble();
    double deltaPos = -details.delta.dy / _dragStepPixels;

    // Progressive rubber-band resistance beyond list boundaries
    if (_position < 0.0 && deltaPos < 0.0) {
      final overscroll = (-_position).clamp(0.0, 1.0);
      deltaPos *= (0.32 * (1.0 - overscroll * 0.65)).clamp(0.08, 0.32);
    } else if (_position > maxIdx && deltaPos > 0.0) {
      final overscroll = (_position - maxIdx).clamp(0.0, 1.0);
      deltaPos *= (0.32 * (1.0 - overscroll * 0.65)).clamp(0.08, 0.32);
    }

    setState(() {
      _position += deltaPos;
      _controller.value = _position;
    });
    _maybeReportNearestIndex();
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (!widget.enableSwipe || widget.items.length <= 1) return;
    setState(() {
      _isDragging = false;
    });

    final maxIdx = widget.items.length - 1;
    final velocityStepsPerSec = -details.velocity.pixelsPerSecond.dy / _dragStepPixels;

    int targetIndex;
    if (_position <= 0.0) {
      targetIndex = 0;
    } else if (_position >= maxIdx) {
      targetIndex = maxIdx;
    } else if (velocityStepsPerSec > 1.6) {
      // Quick fling upward -> scroll forward
      final projected = _position + (velocityStepsPerSec * 0.12).clamp(0.0, 1.4);
      targetIndex = math.max(_position.ceil(), projected.round());
    } else if (velocityStepsPerSec < -1.6) {
      // Quick fling downward -> scroll backward
      final projected = _position + (velocityStepsPerSec * 0.12).clamp(-1.4, 0.0);
      targetIndex = math.min(_position.floor(), projected.round());
    } else {
      final deltaFromStart = _position - _dragStartIndex;
      final thresholdFraction = (widget.swipeThreshold / _dragStepPixels).clamp(0.15, 0.48);
      if (deltaFromStart.abs() >= 0.5) {
        targetIndex = _position.round();
      } else if (deltaFromStart > thresholdFraction) {
        targetIndex = _dragStartIndex + 1;
      } else if (deltaFromStart < -thresholdFraction) {
        targetIndex = _dragStartIndex - 1;
      } else {
        targetIndex = _dragStartIndex;
      }
    }

    targetIndex = targetIndex.clamp(0, maxIdx);
    _animateToIndex(targetIndex, initialVelocity: velocityStepsPerSec);
  }

  void _onVerticalDragCancel() {
    if (!_isDragging) return;
    setState(() => _isDragging = false);
    final int maxIdx = math.max(0, widget.items.length - 1);
    final int nearest = _position.round().clamp(0, maxIdx).toInt();
    _animateToIndex(nearest);
  }

  CardTransformState _computeCardState({
    required int index,
    required int totalCards,
    required double clampedPos,
    required double overscroll,
    required double topSpace,
    required double aboveLimit,
  }) {
    final double diff = index - _position;
    final double absDiff = diff.abs();
    final bool isActive = index == _position.round().clamp(0, totalCards - 1);

    // Base vertical position along the roller
    double baseY;
    if (diff < -aboveLimit) {
      baseY = topSpace - aboveLimit * widget.stackSpacing;
    } else if (diff > 2.0) {
      baseY = topSpace + 2.0 * widget.stackSpacing;
    } else {
      baseY = topSpace + diff * widget.stackSpacing;
    }

    // Smooth shuffle arch during the 0 <-> 1 transition so Card 0 lifts naturally
    // with the finger before tucking into the top peek slot
    if (clampedPos > 0.0 && clampedPos < 1.0) {
      final double arch = math.sin(math.pi * clampedPos);
      if (index == 0) {
        baseY -= arch * (widget.stackSpacing * 0.68);
      } else if (index == 1) {
        baseY -= arch * (widget.stackSpacing * 0.14);
      }
    }

    // Elastic rubber-band displacement at stack boundaries
    if (overscroll != 0.0) {
      baseY -= overscroll * 60.0 * (1.0 / (1.0 + absDiff * 0.35));
    }

    // Gentle hover lift on desktop/mouse for the active centered card
    final bool applyHover = _isHovered && !_isDragging && absDiff < 0.05;
    if (applyHover) {
      baseY -= 4.0;
    }

    final double baseScale = (1.0 - absDiff * widget.scaleFactor).clamp(0.84, 1.0);
    final double scale = applyHover ? baseScale * 1.02 : baseScale;

    // Continuous fan tilt: negative when peeking above, 0 at center, positive below
    final double rotation = diff.clamp(-2.0, 2.0) * 0.012;

    // Continuous smooth opacity fade at the far edges of the stack while always keeping >=3 cards visible
    double opacity;
    if (diff < -aboveLimit) {
      opacity = (0.88 * (1.0 - ((-diff - aboveLimit) / 0.75))).clamp(0.0, 0.88);
    } else if (diff > 2.0) {
      opacity = (0.84 * (1.0 - ((diff - 2.0) / 0.75))).clamp(0.0, 0.84);
    } else {
      opacity = (1.0 - absDiff * 0.08).clamp(0.78, 1.0);
    }

    final double depth = applyHover
        ? 24.0
        : (16.0 - absDiff * 4.5).clamp(2.0, 18.0);

    // Paint order: card closest to center (diff == 0) always renders on top
    final double zPriority = -absDiff + (diff >= 0 ? 0.0001 : 0.0);

    return CardTransformState(
      index: index,
      diff: diff,
      isActive: isActive,
      scale: scale,
      rotation: rotation,
      opacity: opacity,
      translateX: 0.0,
      translateY: baseY,
      depth: depth,
      zPriority: zPriority,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();

    final double maxIdx = (count - 1).toDouble();
    final double clampedPos = _position.clamp(0.0, maxIdx);
    final double overscroll = _position - clampedPos;

    // Ensure at least min(3, count) cards are visible regardless of top/middle/bottom position
    final double remainingBelow = math.max(0.0, maxIdx - clampedPos);
    final double aboveLimit = math.max(1.0, 2.0 - remainingBelow.clamp(0.0, 2.0));
    final double topSlots = math.min(clampedPos, aboveLimit);
    final double bottomSlots = remainingBelow.clamp(0.0, 2.0);
    final double topSpace = topSlots * widget.stackSpacing;
    final double bottomSpace = bottomSlots * widget.stackSpacing;
    final double totalContainerHeight = topSpace + widget.cardHeight + bottomSpace;

    final states = List.generate(count, (index) {
      return _computeCardState(
        index: index,
        totalCards: count,
        clampedPos: clampedPos,
        overscroll: overscroll,
        topSpace: topSpace,
        aboveLimit: aboveLimit,
      );
    });

    final sortedStates = List<CardTransformState>.from(states)
      ..sort((a, b) => a.zPriority.compareTo(b.zPriority));

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = widget.cardWidth ?? constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: _onVerticalDragStart,
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: _onVerticalDragEnd,
          onVerticalDragCancel: _onVerticalDragCancel,
          child: SizedBox(
            width: width,
            height: totalContainerHeight,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: sortedStates.map((state) {
                final item = widget.items[state.index];
                final isVisible = state.opacity > 0.02;

                Widget cardWidget = SizedBox(
                  width: width,
                  height: widget.cardHeight,
                  child: widget.itemBuilder(
                    context,
                    item,
                    state.index,
                    state.isActive,
                    state.diff,
                  ),
                );

                if (widget.enableHover && state.isActive) {
                  cardWidget = MouseRegion(
                    onEnter: (_) => setState(() => _isHovered = true),
                    onExit: (_) => setState(() => _isHovered = false),
                    child: cardWidget,
                  );
                }

                if (!state.isActive && isVisible) {
                  cardWidget = GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _animateToIndex(state.index),
                    child: cardWidget,
                  );
                }

                return Positioned(
                  key: ValueKey('wavy_card_${state.index}'),
                  left: 0,
                  right: 0,
                  top: state.translateY,
                  height: widget.cardHeight,
                  child: IgnorePointer(
                    ignoring: !isVisible,
                    child: Transform.scale(
                      scale: state.scale,
                      alignment: Alignment.center,
                      child: Transform.rotate(
                        angle: state.rotation,
                        alignment: Alignment.center,
                        child: Opacity(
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
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}
