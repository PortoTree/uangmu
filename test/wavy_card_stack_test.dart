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
            itemBuilder: (context, item, index, isActive) {
              return Container(
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.only(top: 14, left: 16),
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

  testWidgets('Tapping background card activates it and reorganizes stack', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive) {
              return Container(
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.only(top: 14, left: 16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap on Card 3
    await tester.tap(find.text('Card 3 - INACTIVE'));
    await tester.pumpAndSettle();

    // Card 3 should now be active
    expect(activeIndex, 2);
    expect(find.text('Card 3 - ACTIVE'), findsOneWidget);
  });

  testWidgets('Swiping active card past threshold advances to next card', (WidgetTester tester) async {
    int activeIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: sampleItems,
            activeIndex: activeIndex,
            swipeThreshold: 60.0,
            onIndexChanged: (idx) => activeIndex = idx,
            itemBuilder: (context, item, index, isActive) {
              return Container(
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.only(top: 14, left: 16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Drag Card 1 past threshold (drag vertically by 120px)
    await tester.drag(find.text('Card 1 - ACTIVE'), const Offset(0.0, 120.0));
    await tester.pumpAndSettle();

    // Card 2 should now be active
    expect(activeIndex, 1);
    expect(find.text('Card 2 - ACTIVE'), findsOneWidget);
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
            itemBuilder: (context, item, index, isActive) {
              return Container(
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.only(top: 14, left: 16),
                child: Text('$item - ${isActive ? "ACTIVE" : "INACTIVE"}'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Drag slightly (15px vertically) and release
    await tester.drag(find.text('Card 1 - ACTIVE'), const Offset(0.0, 15.0));
    await tester.pumpAndSettle();

    // Card 1 remains active
    expect(activeIndex, 0);
    expect(find.text('Card 1 - ACTIVE'), findsOneWidget);
  });

  testWidgets('WavyCardStack handles empty item list gracefully', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyCardStack<String>(
            items: const [],
            itemBuilder: (context, item, index, isActive) => const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WavyCardStack<String>), findsOneWidget);
    expect(find.byKey(const ValueKey('wavy_card_0')), findsNothing);
  });
}
