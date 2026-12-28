import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera/components/components.dart';
import 'package:venera/foundation/appdata.dart';
import 'package:venera/pages/main_page.dart';
import 'package:venera/utils/translations.dart';

final _bar = find.byType(BackdropFilter);

Finder _tab(String name) =>
    find.descendant(of: _bar, matching: find.text(name));

Future<NaviPaneState> _pumpPane(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  int initialPage = 0,
  double textScale = 1,
  ValueChanged<int>? onChanged,
  bool highContrast = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  const insets = EdgeInsets.only(top: 24, bottom: 34);
  final observer = NaviObserver();
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: insets,
            viewPadding: insets,
            textScaler: TextScaler.linear(textScale),
            highContrast: highContrast,
          ),
          child: Material(
            child: NaviPane(
              initialPage: initialPage,
              observer: observer,
              navigatorKey: navigatorKey,
              paneActions: const [],
              onPageChanged: onChanged,
              paneItems: [
                PaneItemEntry(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                ),
                PaneItemEntry(
                  label: 'Favorites',
                  icon: Icons.local_activity_outlined,
                  activeIcon: Icons.local_activity,
                ),
                PaneItemEntry(
                  label: 'Explore',
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore,
                ),
                PaneItemEntry(
                  label: 'Categories',
                  icon: Icons.category_outlined,
                  activeIcon: Icons.category,
                ),
              ],
              pageBuilder: (page) {
                return SmoothCustomScrollView(
                  key: PageStorageKey(page),
                  slivers: [
                    SliverList.builder(
                      itemCount: 18,
                      itemBuilder: (_, row) => SizedBox(
                        height: 60,
                        child: Text('Page $page row $row'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<NaviPaneState>(find.byType(NaviPane));
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Small screen, large labels and safe insets in $brightness', (
      tester,
    ) async {
      await _pumpPane(tester, brightness: brightness, textScale: 2);
      final bounds = tester.getRect(_bar);
      expect(bounds.bottom, lessThanOrEqualTo(568 - 34));
      expect(bounds.left, greaterThan(0));
      expect(bounds.right, lessThan(320));
      for (final label in ['Home', 'Favorites', 'Explore', 'Categories']) {
        final node = tester.getSemantics(_tab(label));
        expect(
          node,
          isSemantics(
            label: label,
            isButton: true,
            isSelected: label == 'Home',
            hasTapAction: true,
          ),
        );
        expect(node.rect.shortestSide, greaterThanOrEqualTo(48));
      }
      final scroll = find.byType(CustomScrollView);
      expect(tester.getBottomLeft(scroll).dy, greaterThan(bounds.bottom));
      final position = tester
          .widget<CustomScrollView>(scroll)
          .controller!
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Page 0 row 17')).dy,
        lessThanOrEqualTo(bounds.top),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Initial selection, reselect, tap, drag and cancel', (
    tester,
  ) async {
    final changes = <int>[];
    final taps = <int>[];
    final pane = await _pumpPane(
      tester,
      initialPage: 1,
      onChanged: changes.add,
    );
    pane.addNaviItemTapListener(taps.add);
    expect(
      tester.getSemantics(_tab('Favorites')),
      isSemantics(isSelected: true),
    );
    await tester.tap(_tab('Favorites'));
    await tester.tap(_tab('Home'));
    await tester.pumpAndSettle();
    expect(taps, [1, 0]);
    expect(changes, [0]);
    final start = tester.getCenter(_tab('Home'));
    final end = tester.getCenter(_tab('Categories'));
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end);
    await tester.pump();
    expect(pane.currentPage, 0);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(changes, [0]);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    expect(changes, [0, 3]);
    expect(taps, [1, 0, 3]);
    expect(find.text('Page 3 row 0'), findsOneWidget);
    expect(
      tester.getSemantics(_tab('Categories')),
      isSemantics(isSelected: true),
    );
  });

  testWidgets(
    'Empty destinations keep actions above the bar on short screens',
    (tester) async {
      await AppTranslation.init();
      final initialPage = appdata.settings['initialPage'];
      addTearDown(() => appdata.settings['initialPage'] = initialPage);
      appdata.settings['initialPage'] = '2';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 400);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(
        const MaterialApp(home: Material(child: MainPage())),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_tab('Explore')),
        isSemantics(isSelected: true),
      );
      await tester.tap(_tab('Explore'));
      await tester.pumpAndSettle();
      final barTop = tester.getTopLeft(_bar).dy;
      expect(tester.getBottomLeft(find.text('Manage')).dy, lessThan(barTop));
      await tester.tap(_tab('Categories'));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Manage')).dy, lessThan(barTop));
      expect(
        tester.getSemantics(_tab('Categories')),
        isSemantics(isSelected: true),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'High contrast disables blur and keeps scroll position across tabs',
    (tester) async {
      await _pumpPane(tester, highContrast: true);
      expect(tester.widget<BackdropFilter>(_bar).enabled, isFalse);
      ScrollController controller() => tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      controller().jumpTo(180);
      await tester.pumpAndSettle();
      await tester.tap(_tab('Explore'));
      await tester.pumpAndSettle();
      expect(controller().offset, 0);
      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      expect(controller().offset, 180);
    },
  );

  testWidgets('Pushed routes and wide windows have no bottom bar', (
    tester,
  ) async {
    final pane = await _pumpPane(tester);
    final navigator = pane.widget.navigatorKey.currentState!;
    navigator.push(
      MaterialPageRoute<void>(
        builder: (context) =>
            Text('Inset ${MediaQuery.paddingOf(context).bottom}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_bar, findsNothing);
    expect(find.text('Inset 34.0'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(_bar, findsOneWidget);
    tester.view.physicalSize = const Size(800, 568);
    await tester.pumpAndSettle();
    expect(_bar, findsNothing);
    expect(find.byIcon(Icons.home).hitTestable(), findsOneWidget);
    await tester.tap(find.byIcon(Icons.explore_outlined).hitTestable());
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_tab('Explore')), isSemantics(isSelected: true));
  });
}
