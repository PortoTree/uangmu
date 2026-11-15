import 'package:flutter/material.dart';

class SmoothModal {
  /// Shows a modal bottom sheet with a smooth, visible slide-up animation
  /// optimized for high clarity and buttery 60fps performance on all devices (including budget phones).
  static Future<T?> showSmoothBottomSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    Color backgroundColor = Colors.transparent,
    ShapeBorder? shape,
    bool isDismissible = true,
    bool enableDrag = true,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 520),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Stack(
          children: [
            if (isDismissible)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(dialogCtx).pop(),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Material(
                color: Colors.transparent,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: AnimatedPadding(
                      padding: MediaQuery.of(dialogCtx).viewInsets,
                      duration: const Duration(milliseconds: 120),
                      child: enableDrag
                          ? _DraggableDismissibleSheet(
                              onDismissed: () => Navigator.of(dialogCtx).pop(),
                              child: builder(dialogCtx),
                            )
                          : builder(dialogCtx),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (dialogCtx, anim1, anim2, child) {
        final curvedAnimation = CurvedAnimation(
          parent: anim1,
          curve: const Cubic(0.2, 0.9, 0.3, 1.0), // Smooth, natural fluid deceleration
          reverseCurve: Curves.easeInCubic,
        );

        return RepaintBoundary(
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ).animate(curvedAnimation),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: anim1,
                curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Shows a popup modal dialog that smoothly and distinctly slides up from beneath the screen into the center.
  static Future<T?> showSmoothDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 520),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Stack(
          children: [
            if (barrierDismissible)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(dialogCtx).pop(),
                ),
              ),
            Center(
              child: Material(
                color: Colors.transparent,
                child: SafeArea(
                  child: AnimatedPadding(
                    padding: MediaQuery.of(dialogCtx).viewInsets,
                    duration: const Duration(milliseconds: 120),
                    child: builder(dialogCtx),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (dialogCtx, anim1, anim2, child) {
        final curvedAnimation = CurvedAnimation(
          parent: anim1,
          curve: const Cubic(0.2, 0.9, 0.3, 1.0),
          reverseCurve: Curves.easeInCubic,
        );

        return RepaintBoundary(
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ).animate(curvedAnimation),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: anim1,
                curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _DraggableDismissibleSheet extends StatefulWidget {
  final Widget child;
  final VoidCallback onDismissed;

  const _DraggableDismissibleSheet({
    required this.child,
    required this.onDismissed,
  });

  @override
  State<_DraggableDismissibleSheet> createState() => _DraggableDismissibleSheetState();
}

class _DraggableDismissibleSheetState extends State<_DraggableDismissibleSheet> {
  double _dragOffset = 0.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onVerticalDragUpdate: (details) {
        if (details.primaryDelta != null && details.primaryDelta! > 0) {
          setState(() {
            _dragOffset += details.primaryDelta!;
          });
        } else if (details.primaryDelta != null && details.primaryDelta! < 0 && _dragOffset > 0) {
          setState(() {
            _dragOffset = (_dragOffset + details.primaryDelta!).clamp(0.0, double.infinity);
          });
        }
      },
      onVerticalDragEnd: (details) {
        if (_dragOffset > 80 || (details.primaryVelocity != null && details.primaryVelocity! > 250)) {
          widget.onDismissed();
        } else {
          setState(() {
            _dragOffset = 0.0;
          });
        }
      },
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: widget.child,
      ),
    );
  }
}
