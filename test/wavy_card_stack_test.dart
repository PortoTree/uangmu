import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/core/widgets/wavy_card_stack.dart';

void main() {
  final sampleItems = ['Card 1', 'Card 2', 'Card 3', 'Card 4'];

  testWidgets('WavyCardStack renders active card and stack layers', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive, diff) {
              return Container(
                alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                padding: const EdgeInsets.all(16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify all items are rendered
    expect(find.text('Card 1 - ACTIVE'), findsOneWidget);
    expect(find.text('Card 2 - INACTIVE'), findsOneWidget);
    expect(find.text('Card 3 - INACTIVE'), findsOneWidget);
    expect(find.text('Card 4 - INACTIVE'), findsOneWidget);
  });

  testWidgets('Tapping peeking card activates it and reorganizes stack centered', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive, diff) {
              return Container(
                alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                padding: const EdgeInsets.all(16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap on Card 2
    await tester.tap(find.text('Card 2 - INACTIVE'));
    await tester.pumpAndSettle();

    // Card 2 should now be active
    expect(activeIndex, 1);
    expect(find.text('Card 2 - ACTIVE'), findsOneWidget);
    expect(find.text('Card 1 - INACTIVE'), findsOneWidget); // Now peeking above
  });

  testWidgets('Dragging active card UP (scrolling down) advances to next card', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            swipeThreshold: 60.0,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive, diff) {
              return Container(
                alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                padding: const EdgeInsets.all(16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Drag Card 1 UP past threshold (-100px)
    await tester.drag(find.text('Card 1 - ACTIVE'), const Offset(0.0, -100.0));
    await tester.pumpAndSettle();

    // Card 2 should now be active
    expect(activeIndex, 1);
    expect(find.text('Card 2 - ACTIVE'), findsOneWidget);

    // Now drag Card 2 DOWN (+100px) to return to Card 1
    await tester.drag(find.text('Card 2 - ACTIVE'), const Offset(0.0, 100.0));
    await tester.pumpAndSettle();

    expect(activeIndex, 0);
    expect(find.text('Card 1 - ACTIVE'), findsOneWidget);
  });

  testWidgets('Dragging active card below threshold snaps back without changing index', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            swipeThreshold: 100.0,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive, diff) {
              return Container(
                alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                padding: const EdgeInsets.all(16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Drag slightly (15px vertically) and release
    await tester.drag(find.text('Card 1 - ACTIVE'), const Offset(0.0, -15.0));
    await tester.pumpAndSettle();

    // Card 1 remains active
    expect(activeIndex, 0);
    expect(find.text('Card 1 - ACTIVE'), findsOneWidget);
  });

  testWidgets('WavyCardStack handles boundary drag with resistance and snapback', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive, diff) {
              return Container(
                alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                padding: const EdgeInsets.all(16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // At index 0, drag DOWN (no card above)
    await tester.drag(find.text('Card 1 - ACTIVE'), const Offset(0.0, 120.0));
    await tester.pumpAndSettle();

    // Still index 0 (snapped back cleanly)
    expect(activeIndex, 0);
    expect(find.text('Card 1 - ACTIVE'), findsOneWidget);
  });

  testWidgets('WavyCardStack handles empty item list gracefully', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: const [],
            itemBuilder: (context, item, index, isActive, diff) => const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WavyCardStack<String>), findsOneWidget);
    expect(find.byKey(const ValueKey('wavy_card_0')), findsNothing);
  });

  testWidgets('WavyCardStack smoothly interpolates diff mid-drag inside SingleChildScrollView', (WidgetTester tester) async {
    int activeIndex = 0;
    final List<double> card0Diffs = [];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 100),
                WavyCardStack<String>(
                  items: sampleItems,
                  activeIndex: activeIndex,
                  onIndexChanged: (idx) => activeIndex = idx,
                  itemBuilder: (context, item, index, isActive, diff) {
                    if (index == 0) card0Diffs.add(diff);
                    return Container(
                      alignment: diff > 0 ? Alignment.bottomLeft : Alignment.topLeft,
                      padding: const EdgeInsets.all(16),
                      child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
                    );
                  },
                ),
                const SizedBox(height: 600),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Start dragging vertically in increments
    final gesture = await tester.startGesture(tester.getCenter(find.text('Card 1 - ACTIVE')));
    await gesture.moveBy(const Offset(0.0, -30.0));
    await tester.pump();
    await gesture.moveBy(const Offset(0.0, -30.0));
    await tester.pump();
    await gesture.moveBy(const Offset(0.0, -30.0));
    await tester.pump();

    // Verify Card 0 diff interpolated continuously through negative fractional values
    expect(card0Diffs.any((d) => d < -0.1 && d > -0.9), isTrue);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(activeIndex, 1);
  });
}
