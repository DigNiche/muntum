import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/retrying_network_image.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/models/program_model.dart';
import 'package:muntum/screens/home/components/guest_taste_teaser.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/guest_taste_service.dart';

List<GuestTasteRecommendation> _items(int count) => [
  for (var index = 0; index < count; index++)
    GuestTasteRecommendation(
      program: ProgramModel.fromJson({
        'id': 'program-$index',
        'thumbnailUrl': 'images.test/$index.jpg',
      }),
      keyword: '키워드 $index',
    ),
];

AnimationController _animation(WidgetTester tester) =>
    tester
            .widget<AnimatedBuilder>(
              find.byKey(const ValueKey('guest-taste-animation')),
            )
            .animation
        as AnimationController;

double _chipOpacity(WidgetTester tester, String key) =>
    tester.widget<Opacity>(find.byKey(ValueKey(key))).opacity;

Future<void> _show(
  WidgetTester tester, {
  Future<List<GuestTasteRecommendation>>? items,
  ScrollController? scroll,
  ValueNotifier<bool>? active,
  ValueNotifier<bool>? reduceMotion,
  NavigatorObserver? observer,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final future = items ?? Future.value(_items(6));
  final activeValue = active ?? ValueNotifier(true);
  final motionValue = reduceMotion ?? ValueNotifier(false);
  if (active == null) addTearDown(activeValue.dispose);
  if (reduceMotion == null) addTearDown(motionValue.dispose);
  await tester.pumpWidget(
    ScreenUtilPlusInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        navigatorObservers: [?observer],
        theme: ThemeData(scaffoldBackgroundColor: Colors.white),
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey('guest-preview'),
            child: ListenableBuilder(
              listenable: Listenable.merge([activeValue, motionValue]),
              builder: (context, _) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: motionValue.value,
                  textScaler: TextScaler.linear(textScale),
                ),
                child: ListView(
                  controller: scroll,
                  children: [
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: GuestTasteTeaser(
                            recommendations: future,
                            isActive: activeValue.value,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
}

class _Observer extends NavigatorObserver {
  Route<dynamic>? pushed;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) pushed = route;
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('SUIT');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/SUIT-$weight.ttf'));
    }
    await font.load();
  });

  testWidgets(
    'matches the 350 by 370 reference composition and keyword chip size',
    (tester) async {
      final samples = _items(4);
      await _show(
        tester,
        items: Future.value([
          for (final sample in samples)
            GuestTasteRecommendation(
              program: sample.program,
              keyword: '한 작가를 파고드는',
            ),
        ]),
      );
      final card = tester.getRect(find.byType(GuestTasteTeaser));
      final chip = find.descendant(
        of: find.byKey(const ValueKey('outgoing-keyword')),
        matching: find.byType(Container),
      );
      expect(tester.getSize(chip).width, closeTo(123, 1));
      expect(tester.getSize(chip).height, closeTo(29, 1));
      expect(card.size, const Size(350, 370));
      final poster = tester.getRect(find.byType(RetryingNetworkImage).at(1));
      expect(poster.top - card.top, closeTo(122, .01));
      expect(tester.getRect(chip).top - card.top, closeTo(241, .01));
      final button = tester.getRect(find.byType(TextButton));
      expect(button.top - card.top, closeTo(298, .01));
      expect(button.size, const Size(302, 48));
    },
  );

  testWidgets(
    'uses the reference neutral gradient, uniform gray chip and white login button',
    (tester) async {
      await _show(tester);
      final teaser = find.byType(GuestTasteTeaser);
      final card = tester
          .widgetList<Container>(
            find.descendant(of: teaser, matching: find.byType(Container)),
          )
          .firstWhere(
            (container) =>
                container.decoration is BoxDecoration &&
                (container.decoration! as BoxDecoration).gradient != null,
          );
      final gradient =
          (card.decoration! as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [AppColors.black, const Color(0xFF3B3B3B)]);
      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);

      final chip = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const ValueKey('outgoing-keyword')),
          matching: find.byType(Container),
        ),
      );
      expect(
        (chip.decoration! as BoxDecoration).color,
        const Color(0xFF535353),
      );
      final button = tester.widget<TextButton>(
        find.descendant(of: teaser, matching: find.byType(TextButton)),
      );
      expect(button.style!.backgroundColor!.resolve({}), AppColors.white);
      expect(button.style!.foregroundColor!.resolve({}), AppColors.gray900);
      expect(
        tester.widget<Text>(find.text('로그인하고 추천 받기')).style!.color,
        AppColors.gray900,
      );
    },
  );

  testWidgets(
    'poster dimensions, hold, chip overlap and next center match spec',
    (tester) async {
      await _show(tester);
      expect(
        tester.getSize(find.byType(RetryingNetworkImage).first),
        const Size(100, 133),
      );
      expect(tester.getSize(find.byType(GuestTasteTeaser)).height, 370);
      final animation = _animation(tester);
      expect(animation.isAnimating, true);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(_chipOpacity(tester, 'outgoing-keyword'), 1);
      expect(_chipOpacity(tester, 'incoming-keyword'), 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_chipOpacity(tester, 'outgoing-keyword'), closeTo(0, .001));
      expect(_chipOpacity(tester, 'incoming-keyword'), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 1));
      final outgoing = find.byKey(const ValueKey('outgoing-keyword'));
      expect(
        find.descendant(of: outgoing, matching: find.text('# 키워드 1')),
        findsOneWidget,
      );
      expect(_chipOpacity(tester, 'outgoing-keyword'), 1);
    },
  );

  testWidgets(
    'all four poster poses follow the circular path and reuse the incoming poster at center',
    (tester) async {
      await _show(tester);
      void expectPose(int program, double degrees, double opacity) {
        final root = find.byKey(ValueKey('program-$program'));
        final transforms = tester
            .widgetList<Transform>(
              find.descendant(of: root, matching: find.byType(Transform)),
            )
            .toList();
        final angle = degrees * math.pi / 180;
        expect(
          transforms.first.transform.storage[12],
          closeTo(489 * math.sin(angle), .001),
        );
        expect(
          transforms.first.transform.storage[13],
          closeTo(489 * (1 - math.cos(angle)), .001),
        );
        final rotation = transforms[1].transform;
        expect(
          math.atan2(rotation.storage[1], rotation.storage[0]),
          closeTo(angle, .001),
        );
        expect(
          tester
              .widget<Opacity>(
                find.descendant(of: root, matching: find.byType(Opacity)),
              )
              .opacity,
          closeTo(opacity, .001),
        );
      }

      expectPose(5, -15, .2);
      expectPose(0, 0, 1);
      expectPose(1, 15, .2);
      expectPose(2, 30, 0);
      final nextImage = find.descendant(
        of: find.byKey(const ValueKey('program-1')),
        matching: find.byType(RetryingNetworkImage),
      );
      final nextImageState = tester.state(nextImage);
      final animation = _animation(tester);
      animation.value = 2100 / 2400;
      await tester.pump();
      final progress = const Cubic(.6, 0, .2, 1).transform(.5);
      expectPose(0, -15 * progress, 1 - .8 * progress);
      expectPose(1, 15 * (1 - progress), .2 + .8 * progress);
      animation.value = 1;
      await tester.pump();
      expectPose(0, -15, .2);
      expectPose(1, 0, 1);
      expectPose(2, 15, .2);
      expectPose(3, 30, 0);
      expect(find.byKey(const ValueKey('program-5')), findsNothing);
      expect(tester.state(nextImage), same(nextImageState));
    },
  );

  testWidgets(
    'scrolling entirely offscreen pauses and resumes the same phase',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _show(tester, scroll: scroll);
      await tester.pump(const Duration(milliseconds: 2050));
      final animation = _animation(tester);
      scroll.jumpTo(900);
      await tester.pump();
      final phase = animation.value;
      expect(animation.isAnimating, false);
      await tester.pump(const Duration(seconds: 8));
      expect(animation.value, phase);
      scroll.jumpTo(0);
      await tester.pump();
      expect(_animation(tester), same(animation));
      expect(animation.value, phase);
      expect(animation.isAnimating, true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(animation.value, greaterThan(phase));
    },
  );

  testWidgets(
    'background, inactive tab and covered route pause without catching up',
    (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await _show(tester, active: active);
      await tester.pump(const Duration(milliseconds: 2000));
      final animation = _animation(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final phase = animation.value;
      await tester.pump(const Duration(seconds: 10));
      expect(animation.value, phase);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(animation.value, phase);
      active.value = false;
      await tester.pump();
      expect(animation.isAnimating, false);
      await tester.pump(const Duration(seconds: 10));
      expect(animation.value, phase);
      active.value = true;
      await tester.pump();
      expect(animation.value, phase);
      final context = tester.element(find.byType(GuestTasteTeaser));
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('다른 화면')),
        ),
      );
      await tester.pump();
      final coveredPhase = animation.value;
      expect(animation.isAnimating, false);
      await tester.pump(const Duration(seconds: 10));
      expect(animation.value, coveredPhase);
    },
  );

  testWidgets('reduced motion resets and fixes the initial position', (
    tester,
  ) async {
    final reduced = ValueNotifier(false);
    addTearDown(reduced.dispose);
    await _show(tester, reduceMotion: reduced);
    await tester.pump(const Duration(milliseconds: 2401));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('outgoing-keyword')),
        matching: find.text('# 키워드 1'),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 2100));
    expect(_animation(tester).value, greaterThan(.75));
    reduced.value = true;
    await tester.pump();
    expect(_animation(tester).isAnimating, false);
    expect(_animation(tester).value, 0);
    await tester.pump(const Duration(seconds: 10));
    expect(_animation(tester).value, 0);
    expect(_chipOpacity(tester, 'outgoing-keyword'), 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('outgoing-keyword')),
        matching: find.text('# 키워드 0'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'loading, failure and fewer than four items keep an honest static frame',
    (tester) async {
      final pending = Completer<List<GuestTasteRecommendation>>();
      await _show(tester, items: pending.future);
      expect(_animation(tester).isAnimating, false);
      expect(find.text('로그인하고 추천 받기'), findsOneWidget);
      expect(
        tester
            .widgetList<RetryingNetworkImage>(find.byType(RetryingNetworkImage))
            .every(
              (image) => image.placeholderColor == const Color(0xFFD9D9D9),
            ),
        true,
      );
      pending.complete(_items(3));
      await tester.pump();
      expect(_animation(tester).isAnimating, false);
      expect(find.textContaining('# 키워드'), findsNothing);
      final failed = Completer<List<GuestTasteRecommendation>>();
      await _show(tester, items: failed.future);
      failed.completeError(StateError('unavailable'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('로그인하고 추천 받기'), findsOneWidget);
    },
  );

  testWidgets(
    'posters and chips do nothing; login action opens the existing login screen',
    (tester) async {
      final observer = _Observer();
      await _show(tester, observer: observer);
      await tester.tap(
        find.byType(RetryingNetworkImage).at(1),
        warnIfMissed: false,
      );
      await tester.tap(find.text('# 키워드 0'), warnIfMissed: false);
      expect(observer.pushed, isNull);
      await tester.tap(find.text('로그인하고 추천 받기'));
      final route = observer.pushed! as MaterialPageRoute;
      expect(
        route.builder(tester.element(find.byType(GuestTasteTeaser))),
        isA<InitialScreen>(),
      );
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(1024, 768),
  ]) {
    testWidgets('teaser fits $size with enlarged text', (tester) async {
      await _show(tester, size: size, textScale: 1.6);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(GuestTasteTeaser)).width,
        lessThanOrEqualTo(560),
      );
    });
  }

  testWidgets('captures the designed initial and transitioning card', (
    tester,
  ) async {
    await _show(
      tester,
      items: Future.value([
        for (final sample in _items(6))
          GuestTasteRecommendation(
            program: sample.program,
            keyword: '한 작가를 파고드는',
          ),
      ]),
    );
    if (Platform.environment['MUNTUM_GUEST_CAPTURE'] != '1') return;
    for (final frame in ['initial', 'moving']) {
      if (frame == 'moving') {
        await tester.pump(const Duration(milliseconds: 2100));
      }
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('guest-preview')),
        );
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '/tmp/muntum-guest-$frame.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
