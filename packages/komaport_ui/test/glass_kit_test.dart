// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komaport_ui/komaport_ui.dart';

Widget _wrap(
  Widget child, {
  Brightness brightness = Brightness.light,
  GlassThemeData? glassTheme,
}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: GlassTheme(
      data: glassTheme ?? GlassThemeData.ios27(brightness: brightness),
      child: BackdropGroup(
        child: Scaffold(
          body: Center(child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('GlassTheme & GlassThemeData.ios27', () {
    test('resolves settings, appearance, lens config, and equality across profiles and brightness', () {
      for (final GlassOpticalProfile profile in GlassOpticalProfile.values) {
        for (final Brightness brightness in Brightness.values) {
          final theme = GlassThemeData.ios27(
            brightness: brightness,
            profile: profile,
            tintAmount: 0.25,
          );
          final LiquidGlassSettings settings = theme.settingsFor(brightness);
          final LiquidGlassAppearance appearance = theme.appearanceFor(brightness);

          if (profile == GlassOpticalProfile.clear) {
            expect(settings.frost, 4.5);
            expect(settings.dispersion, brightness == Brightness.dark ? -0.05 : -0.04);
          } else {
            expect(settings, LiquidGlassSettings.ios27Regular(brightness: brightness, tintAmount: 0.25));
          }

          expect(appearance, isNotNull);
          expect(theme.lensSettings, LiquidGlassSettings.ios27Clear());
          expect(theme.lensAppearance, const LiquidGlassAppearance.ios27Clear());
          expect(theme.shadowsFor(brightness), isNotEmpty);

          final same = GlassThemeData.ios27(
            brightness: brightness,
            profile: profile,
            tintAmount: 0.25,
          );
          expect(theme, same);
          expect(theme.hashCode, same.hashCode);
        }
      }

      final regularLight = GlassThemeData.ios27(brightness: Brightness.light);
      final regularDark = GlassThemeData.ios27(brightness: Brightness.dark);
      final clearLight = GlassThemeData.ios27(
        brightness: Brightness.light,
        profile: GlassOpticalProfile.clear,
      );
      final tinted = GlassThemeData.ios27(brightness: Brightness.light, tintAmount: 0.5);
      final fake = GlassThemeData.ios27(brightness: Brightness.light, fake: true);

      expect(regularLight, isNot(regularDark));
      expect(regularLight, isNot(clearLight));
      expect(regularLight, isNot(tinted));
      expect(regularLight, isNot(fake));
    });

    testWidgets('GlassTheme.maybeOf / of exposes inherited data and updates dependents', (WidgetTester tester) async {
      GlassThemeData? captured;
      GlassThemeData? maybeOutside;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              maybeOutside = GlassTheme.maybeOf(context);
              return GlassTheme.of(context).fake ? const Text('fake') : const Text('real');
            },
          ),
        ),
      );
      expect(maybeOutside, isNull);
      expect(find.text('real'), findsOneWidget);

      final custom = GlassThemeData.ios27(
        brightness: Brightness.dark,
        profile: GlassOpticalProfile.clear,
        fake: true,
      );
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (BuildContext context) {
              captured = GlassTheme.of(context);
              return const SizedBox.square(dimension: 20);
            },
          ),
          brightness: Brightness.dark,
          glassTheme: custom,
        ),
      );
      expect(captured, custom);
    });
  });

  group('GlassMaterialize', () {
    testWidgets('toggles visible true -> false -> true cleanly without errors', (WidgetTester tester) async {
      var visible = true;
      late StateSetter setHostState;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setHostState = setState;
              return GlassMaterialize(
                visible: visible,
                duration: const Duration(milliseconds: 120),
                child: const GlassContainer(
                  useOwnLayer: true,
                  child: Text('Materialized'),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<LiquidGlassVisibility>(find.byType(LiquidGlassVisibility)).visibility, 1.0);

      setHostState(() => visible = false);
      await tester.pumpAndSettle();
      expect(tester.widget<LiquidGlassVisibility>(find.byType(LiquidGlassVisibility)).visibility, 0.0);

      setHostState(() => visible = true);
      await tester.pumpAndSettle();
      expect(tester.widget<LiquidGlassVisibility>(find.byType(LiquidGlassVisibility)).visibility, 1.0);
      expect(tester.takeException(), isNull);
    });
  });

  group('GlassContainer', () {
    testWidgets('renders glass (useOwnLayer true & false) and solid styles', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassContainer(
                useOwnLayer: true,
                padding: EdgeInsetsDirectional.all(8),
                child: Text('OwnLayer'),
              ),
              GlassContainer(
                padding: EdgeInsetsDirectional.all(8),
                child: Text('AutoLayer'),
              ),
              GlassContainer(
                surfaceStyle: GlassSurfaceStyle.solid,
                padding: EdgeInsetsDirectional.all(8),
                color: Color(0xFF223344),
                child: Text('SolidSurface'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OwnLayer'), findsOneWidget);
      expect(find.text('AutoLayer'), findsOneWidget);
      expect(find.text('SolidSurface'), findsOneWidget);
      expect(find.byType(LiquidGlass), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('Glass buttons', () {
    testWidgets('GlassButton.custom regular & prominent respect enabled flag', (WidgetTester tester) async {
      var regularTaps = 0;
      var prominentTaps = 0;
      var disabledTaps = 0;

      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassButton.custom(
                onTap: () => regularTaps++,
                label: 'Regular',
                child: const Padding(
                  padding: EdgeInsetsDirectional.all(8),
                  child: Text('Regular'),
                ),
              ),
              GlassButton.custom(
                onTap: () => prominentTaps++,
                style: GlassButtonStyle.prominent,
                tintColor: const Color(0xFF007AFF),
                label: 'Prominent',
                child: const Padding(
                  padding: EdgeInsetsDirectional.all(8),
                  child: Text('Prominent'),
                ),
              ),
              GlassButton.custom(
                onTap: () => disabledTaps++,
                enabled: false,
                label: 'Disabled',
                child: const Padding(
                  padding: EdgeInsetsDirectional.all(8),
                  child: Text('Disabled'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Regular'));
      await tester.tap(find.text('Prominent'));
      await tester.tap(find.text('Disabled'));
      await tester.pumpAndSettle();

      expect(regularTaps, 1);
      expect(prominentTaps, 1);
      expect(disabledTaps, 0);
    });

    testWidgets('GlassIconButton supports glass and solid styles', (WidgetTester tester) async {
      var glassTaps = 0;
      var solidTaps = 0;

      await tester.pumpWidget(
        _wrap(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassIconButton(
                icon: const Icon(Icons.add),
                semanticLabel: 'Glass Add',
                onPressed: () => glassTaps++,
              ),
              GlassIconButton(
                icon: const Icon(Icons.settings),
                semanticLabel: 'Solid Settings',
                surfaceStyle: GlassSurfaceStyle.solid,
                onPressed: () => solidTaps++,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Glass Add'));
      await tester.tap(find.byTooltip('Solid Settings'));
      await tester.pumpAndSettle();

      expect(glassTaps, 1);
      expect(solidTaps, 1);
    });

    testWidgets('GlassButtonGroup.icons invokes each item callback', (WidgetTester tester) async {
      final tapped = <String>[];

      await tester.pumpWidget(
        _wrap(
          GlassButtonGroup.icons(
            items: <GlassButtonGroupItem>[
              GlassButtonGroupItem(
                icon: const Icon(Icons.edit),
                label: 'Edit Item',
                onTap: () => tapped.add('edit'),
              ),
              GlassButtonGroupItem(
                icon: const Icon(Icons.share),
                label: 'Share Item',
                onTap: () => tapped.add('share'),
              ),
              GlassButtonGroupItem(
                icon: const Icon(Icons.delete),
                label: 'Delete Item',
                onTap: () => tapped.add('delete'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit Item'));
      await tester.tap(find.byTooltip('Share Item'));
      await tester.tap(find.byTooltip('Delete Item'));
      await tester.pumpAndSettle();

      expect(tapped, <String>['edit', 'share', 'delete']);
    });
  });

  group('GlassTabBar.bottom', () {
    testWidgets('tapping switches index and horizontal drag updates selection', (WidgetTester tester) async {
      var selected = 0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                setHostState = setState;
                return GlassTabBar.bottom(
                  selectedIndex: selected,
                  onTabSelected: (int index) => setHostState(() => selected = index),
                  tabs: const <GlassTab>[
                    GlassTab(label: 'Home', icon: Icon(Icons.home)),
                    GlassTab(label: 'Library', icon: Icon(Icons.book)),
                    GlassTab(label: 'Settings', icon: Icon(Icons.settings)),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(selected, 1);

      final Rect barRect = tester.getRect(find.byType(GlassTabBar));
      final TestGesture gesture = await tester.startGesture(
        Offset(barRect.left + (barRect.width * 0.5), barRect.center.dy),
      );
      await gesture.moveTo(Offset(barRect.right - 24, barRect.center.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, 2);
    });
  });

  group('GlassSegmentedControl', () {
    testWidgets('tapping and horizontal drag scrubbing select segments', (WidgetTester tester) async {
      var selected = 0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                setHostState = setState;
                return GlassSegmentedControl(
                  selectedIndex: selected,
                  onSegmentSelected: (int index) => setHostState(() => selected = index),
                  segments: const <GlassSegment>[
                    GlassSegment(label: 'One'),
                    GlassSegment(label: 'Two'),
                    GlassSegment(label: 'Three'),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(selected, 1);

      final Rect rect = tester.getRect(find.byType(GlassSegmentedControl));
      final TestGesture gesture = await tester.startGesture(
        Offset(rect.left + (rect.width * 0.5), rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.right - 16, rect.center.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, 2);
    });
  });

  group('GlassSwitch', () {
    testWidgets('tapping and horizontal drag toggle value; disabled switch ignores taps', (WidgetTester tester) async {
      var value = false;
      late StateSetter setHostState;

      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  setHostState = setState;
                  return GlassSwitch(
                    key: const Key('active-switch'),
                    value: value,
                    onChanged: (bool next) => setHostState(() => value = next),
                  );
                },
              ),
              const GlassSwitch(
                key: Key('disabled-switch'),
                value: false,
                onChanged: null,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder activeFinder = find.byKey(const Key('active-switch'));
      await tester.tap(activeFinder);
      await tester.pumpAndSettle();
      expect(value, isTrue);

      final Rect rect = tester.getRect(activeFinder);
      final TestGesture gesture = await tester.startGesture(Offset(rect.right - 8, rect.center.dy));
      await gesture.moveTo(Offset(rect.left + 6, rect.center.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(value, isFalse);

      await tester.tap(find.byKey(const Key('disabled-switch')));
      await tester.pumpAndSettle();
      expect(tester.widget<GlassSwitch>(find.byKey(const Key('disabled-switch'))).value, isFalse);
      final GestureDetector disabledDetector = tester.widget<GestureDetector>(
        find.descendant(
          of: find.byKey(const Key('disabled-switch')),
          matching: find.byType(GestureDetector),
        ),
      );
      expect(disabledDetector.onTap, isNull);
    });
  });

  group('Glass inputs', () {
    testWidgets('GlassSearchBar triggers onChanged and clear button clears text', (WidgetTester tester) async {
      final changes = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 300,
            child: GlassSearchBar(
              controller: controller,
              placeholder: 'Search titles',
              onChanged: changes.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(GlassSearchBar), 'Yotsuba');
      await tester.pumpAndSettle();
      expect(changes, <String>['Yotsuba']);
      expect(controller.text, 'Yotsuba');

      await tester.tap(find.bySemanticsLabel('Clear'));
      await tester.pumpAndSettle();
      expect(controller.text, isEmpty);
      expect(changes.last, '');
    });

    testWidgets('GlassTextField supports typing and submit', (WidgetTester tester) async {
      String? changed;
      String? submitted;

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 300,
            child: GlassTextField(
              placeholder: 'Enter URL',
              onChanged: (String value) => changed = value,
              onSubmitted: (String value) => submitted = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(GlassTextField), 'https://example.com');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(changed, 'https://example.com');
      expect(submitted, 'https://example.com');
    });
  });

  group('GlassEditScope, GlassEditButton, GlassGroupedSection & GlassListTile', () {
    testWidgets('toggles Edit/Done, reveals delete badge and confirm pill, invokes onDelete, resets on exit', (
      WidgetTester tester,
    ) async {
      final controller = GlassEditController();
      addTearDown(controller.dispose);
      var deleteCount = 0;

      await tester.pumpWidget(
        _wrap(
          GlassEditScope(
            controller: controller,
            child: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const GlassEditButton(),
                  const SizedBox(height: 12),
                  GlassGroupedSection(
                    children: <Widget>[
                      GlassListTile(
                        title: const Text('First Item'),
                        canDelete: true,
                        onDelete: () => deleteCount++,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.bySemanticsLabel('Delete'), findsNothing);

      // Enter edit mode -> badge appears -> tap badge -> confirm pill appears.
      await tester.tap(find.byType(GlassEditButton));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsOneWidget);
      expect(find.bySemanticsLabel('Delete'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);

      // Leaving edit mode resets confirmation pill.
      await tester.tap(find.byType(GlassEditButton));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);

      // Re-enter edit mode -> confirmation must still be reset -> confirm deletion.
      await tester.tap(find.byType(GlassEditButton));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(deleteCount, 1);
    });
  });

  group('Glass overlays', () {
    testWidgets('GlassModalSheet.show presents sheet and dismisses cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () {
                GlassModalSheet.show<void>(
                  context: context,
                  builder: (BuildContext sheetContext) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Text('Sheet Content'),
                      TextButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: const Text('Close Sheet'),
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Open Sheet'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.byType(GlassModalSheet), findsOneWidget);
      expect(find.text('Sheet Content'), findsOneWidget);

      await tester.tap(find.text('Close Sheet'));
      await tester.pumpAndSettle();
      expect(find.byType(GlassModalSheet), findsNothing);
    });

    testWidgets('GlassToast.show renders message and auto-dismisses with zero pending timers', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => GlassToast.show(
                context,
                message: 'Saved backup',
                duration: const Duration(milliseconds: 500),
              ),
              child: const Text('Show Toast'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Show Toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Saved backup'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Saved backup'), findsNothing);
    });
  });

  group('GlassProgressIndicator.circular', () {
    testWidgets('renders determinate 0.5 and indeterminate null cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassProgressIndicator.circular(value: 0.5),
              SizedBox(width: 16),
              GlassProgressIndicator.circular(),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(GlassProgressIndicator), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
