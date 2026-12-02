import 'package:flutter/material.dart';

class SmoothModal {
  /// Unified enter duration for all bottom sheets and modal popups.
  /// 680ms provides a clear, luxurious, and unmistakably smooth slide-up
  /// that is easily visible on all devices, including low-spec / 60Hz phones.
  static const Duration _enterDuration = Duration(milliseconds: 680);

  /// Smooth fluid deceleration curve (Apple & Material 3 style)
  static const Curve _enterCurve = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Reverse curve when dismissed
  static const Curve _reverseCurve = Curves.easeInCubic;

  /// Shows a modal bottom sheet with a standardized, extended smooth slide-up animation
  /// that glides all the way up from beneath the screen into position.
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
      barrierColor: Colors.black.withValues(alpha: 0.54),
      transitionDuration: _enterDuration,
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
                color: backgroundColor,
                shape: shape,
                clipBehavior: shape != null ? Clip.antiAlias : Clip.none,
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
          curve: _enterCurve,
          reverseCurve: _reverseCurve,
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
                curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Shows a popup modal dialog with the exact same standardized smooth slide-up animation
  /// gliding from beneath the bottom of the screen into the center.
  static Future<T?> showSmoothDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.54),
      transitionDuration: _enterDuration,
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
            Positioned.fill(
              child: SafeArea(
                child: AnimatedPadding(
                  padding: MediaQuery.of(dialogCtx).viewInsets,
                  duration: const Duration(milliseconds: 120),
                  child: Center(
                    child: Material(
                      color: Colors.transparent,
                      child: MediaQuery.removeViewInsets(
                        context: dialogCtx,
                        removeBottom: true,
                        child: Builder(
                          builder: (innerCtx) => builder(innerCtx),
                        ),
                      ),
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
          curve: _enterCurve,
          reverseCurve: _reverseCurve,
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
                curve: const Interval(0.0, 0.40, curve: Curves.easeOut),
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
