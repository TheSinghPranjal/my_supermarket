// Renders the real game screens to PNG for visual review.
// Run: flutter test tool/screen_preview_test.dart   Output: build/screens/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/app/app.dart';
import 'package:my_supermarket/app/router.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/home/presentation/home_screen.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
import 'package:my_supermarket/features/missions/presentation/mission_briefing.dart';
import 'package:my_supermarket/features/missions/presentation/mission_select_screen.dart';
import 'package:my_supermarket/features/payment/domain/payment.dart';
import 'package:my_supermarket/features/progression/domain/store_progress.dart';
import 'package:my_supermarket/features/weighing/domain/weighing.dart';

import '../test/helpers.dart';

Future<void> _font() async {
  final data = File('assets/fonts/PatrickHand-Regular.ttf').readAsBytesSync();
  final loader = FontLoader('PatrickHand')..addFont(Future.value(ByteData.view(data.buffer)));
  await loader.load();
  final fredoka = File('assets/fonts/Fredoka.ttf').readAsBytesSync();
  await (FontLoader('Fredoka')..addFont(Future.value(ByteData.view(fredoka.buffer)))).load();
}

Future<void> _save(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final img = await b.toImage(pixelRatio: .5);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screens').createSync(recursive: true);
    File('build/screens/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<ProviderContainer> _app(WidgetTester t, String at, {void Function(SupermarketGameController)? setup, Size size = const Size(1920, 1080)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  final c = makeContainer();
  setup?.call(c.read(gameControllerProvider.notifier));
  await t.pumpWidget(RepaintBoundary(
    key: const ValueKey('shot'),
    child: UncontrolledProviderScope(container: c, child: MySupermarketApp(router: buildRouter(initialLocation: at))),
  ));
  if (at == '/') {
    await t.runAsync(() => HomeScreen.precache(t.element(find.byType(HomeScreen))));
  }
  await t.pump();
  if (at == '/missions' || at == '/play') {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
  }
  await t.pump(const Duration(milliseconds: 900));
  return c;
}

void _playUntil(SupermarketGameController c, MissionActivity a) {
  while (c.run!.step?.activity != a) {
    playOneStep(c, freeMethod: PaymentMethod.coins);
  }
}

void _unlockTo(SupermarketGameController c, int n) {
  for (final m in services.missions.missions.where((m) => m.number < n)) {
    c.startMission(m.missionId);
    playActiveRun(c);
    c.clearFinishedRun();
  }
}

void _startWith(SupermarketGameController c, MissionActivity a, {bool Function(SupermarketMission)? where}) {
  final m = services.missions.missions
      .firstWhere((m) => m.requiredActivities.contains(a) && (where == null || where(m)));
  _unlockTo(c, m.number);
  c.startMission(m.missionId);
  _playUntil(c, a);
}

void main() {
  setUpAll(_font);
  final shots = <String, (String, void Function(SupermarketGameController)?)>{
    'home': ('/', null),
    'missions': ('/missions', null),
    'aisle': ('/play', (c) => c.startMission('m001')),
    'aisle_fridge': ('/play', (c) {
      c.startMission('m001');
      c.selectDepartment('dairy');
    }),
    'weigh': ('/play', (c) {
      final m = services.missions.missions.firstWhere((m) => m.requiredActivities.contains(MissionActivity.weigh));
      _unlockTo(c, m.number);
      c.startMission(m.missionId);
      _playUntil(c, MissionActivity.weigh);
      final id = services.scale.itemsToWeigh(c.run!.session!.trolley).first;
      c.placeOnScale(id);
    }),
    'checkout': ('/play', (c) {
      _startWith(c, MissionActivity.scan);
      c.scanUnit(c.nextUnscanned()!);
    }),
    'payment': ('/play', (c) {
      _startWith(c, MissionActivity.pay, where: (m) => m.paymentMethod == PaymentMethod.coins);
      c.insertMoney(2);
    }),
    'bagging': ('/play', (c) {
      _startWith(c, MissionActivity.bag);
    }),
    'delivery': ('/play', (c) {
      final m = services.missions.missions.firstWhere((m) => m.requiredActivities.contains(MissionActivity.delivery));
      _unlockTo(c, m.number);
      c.startMission(m.missionId);
      _playUntil(c, MissionActivity.delivery);
      c.openTruckDoor();
    }),
    'restock': ('/play', (c) {
      final m = services.missions.missions.firstWhere((m) => m.requiredActivities.contains(MissionActivity.restock));
      _unlockTo(c, m.number);
      c.startMission(m.missionId);
      _playUntil(c, MissionActivity.restock);
    }),
    'reward': ('/play', (c) {
      c.startMission('m001');
      playActiveRun(c);
    }),
    'map': ('/map', null),
    'store': ('/store', (c) => _unlockTo(c, 30)),
    'album': ('/album', (c) => _unlockTo(c, 20)),
    'settings': ('/settings', null),
    'free': ('/free', null),
    'sort': ('/minigame/sort', null),
    'claw': ('/minigame/claw', null),
    'popcorn': ('/minigame/popcorn', null),
    'gift': ('/minigame/giftwrap', null),
    'clean': ('/minigame/clean', null),
    'samples': ('/minigame/samples', null),
    'flowers': ('/minigame/flowers', null),
    'samples_mission': ('/play', (c) => _startWith(c, MissionActivity.samples)),
    'flowers_mission': ('/play', (c) => _startWith(c, MissionActivity.flowers)),
  };
  for (final e in shots.entries) {
    testWidgets('shot ${e.key}', (t) async {
      await _app(t, e.value.$1, setup: e.value.$2);
      await _save(t, e.key);
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final e in {'phone': const Size(2340, 1080), 'mockup': const Size(1782, 839), 'tablet': const Size(2048, 1536)}.entries) {
    testWidgets('shot home_${e.key}', (t) async {
      await _app(t, '/', size: e.value, setup: (c) {
        if (e.key == 'mockup') return;
        _unlockTo(c, 12);
        c.startMission('m001');
      });
      await _save(t, 'home_${e.key}');
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final e in {
    'new': (const Size(1778, 838), 1),
    'phone': (const Size(2340, 1080), 4),
    'tablet': (const Size(2048, 1536), 6),
    'fifteen': (const Size(2340, 1080), 40),
    'last': (const Size(2340, 1080), 83),
  }.entries) {
    testWidgets('shot missions_${e.key}', (t) async {
      await _app(t, '/missions', size: e.value.$1, setup: (c) => _unlockTo(c, e.value.$2));
      await _save(t, 'missions_${e.key}');
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final e in {
    'picture': (const Size(1780, 837), 5, null),
    'phone': (const Size(2340, 1080), 10, 'bakery'),
    'tablet': (const Size(2048, 1536), 5, null),
    'pantry': (const Size(1920, 1080), 60, 'pantry'),
    'free': (const Size(2340, 1080), 30, 'drinks'),
    'dairy': (const Size(2340, 1080), 8, 'dairy'),
    'bakery': (const Size(2340, 1080), 8, 'bakery'),
    'dairy_tablet': (const Size(2048, 1536), 8, 'dairy'),
    'long': (const Size(2340, 1080), 105, 'snacks'),
  }.entries) {
    testWidgets('shot aisle_${e.key}', (t) async {
      final (size, level, dept) = e.value;
      final c = await _app(t, '/play', size: size, setup: (c) {
        _unlockTo(c, level);
        if (e.key == 'free') {
          c.startFreePlay('bella');
        } else {
          c.startMission(services.missions.byNumber(level).missionId);
        }
        if (dept != null) c.selectDepartment(dept);
      });
      if (e.key == 'picture') {
        for (final name in ['Apple', 'Banana']) {
          await t.tap(find.bySemanticsLabel(RegExp('^$name, [0-9]+ left')).first);
          await t.pump(const Duration(milliseconds: 900));
        }
        await t.runAsync(() async {
          for (final i in find.byType(Image).evaluate()) {
            await precacheImage((i.widget as Image).image, i);
          }
        });
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 500));
        }
        expect(c.read(gameControllerProvider).run!.session!.canCheckout, isTrue);
      }
      await _save(t, 'aisle_${e.key}');
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final (n, size) in const [
    (1, Size(1778, 838)), (2, Size(2340, 1080)), (12, Size(1920, 1080)), (24, Size(2048, 1536)),
    (37, Size(1920, 1080)), (81, Size(2340, 1080)), (105, Size(2340, 1080)),
  ]) {
    testWidgets('shot briefing_$n', (t) async {
      await _app(t, '/missions', size: size);
      MissionBriefing.show(t.element(find.byType(MissionSelectScreen)), services.missions.byNumber(n));
      await t.pump();
      await t.runAsync(() async {
        for (final i in find.byType(Image).evaluate()) {
          await precacheImage((i.widget as Image).image, i);
        }
      });
      await t.pump(const Duration(milliseconds: 600));
      await _save(t, 'briefing_$n');
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final (name, size, level) in const [
    ('1', Size(1791, 813), 1), ('2', Size(2340, 1080), 2), ('16x9', Size(1920, 1080), 20),
    ('tablet', Size(2048, 1536), 60), ('last', Size(2340, 1080), 105), ('free', Size(1920, 1080), 0),
  ]) {
    testWidgets('shot reward_$name', (t) async {
      await _app(t, '/play', size: size, setup: (c) {
        _unlockTo(c, level);
        level == 0 ? c.startFreePlay('bella') : c.startMission(services.missions.byNumber(level).missionId);
        playActiveRun(c);
      });
      await t.pump(const Duration(seconds: 2));
      await _save(t, 'reward_$name');
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  testWidgets('shot samples_cut', (t) async {
    await _app(t, '/minigame/samples');
    for (var i = 0; i < 3; i++) {
      await t.tap(find.bySemanticsLabel(RegExp('^Cut the')));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.tap(find.bySemanticsLabel('Sample piece').first);
    await t.pump(const Duration(milliseconds: 300));
    await _save(t, 'samples_cut');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  });

  testWidgets('shot flowers_building', (t) async {
    await _app(t, '/minigame/flowers');
    await t.tap(find.bySemanticsLabel('pink flowers'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.bySemanticsLabel('yellow flowers'));
    await t.pump(const Duration(milliseconds: 300));
    await _save(t, 'flowers_building');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  });

  // Every way to pay, on the picture's counter.
  for (final (name, size, method) in [
    ('auto', const Size(2340, 1080), PaymentMethod.auto),
    ('tablet', const Size(2048, 1536), PaymentMethod.auto),
    ('coins', const Size(2340, 1080), PaymentMethod.coins),
    ('notes', const Size(1920, 1080), PaymentMethod.notes),
    ('card', const Size(2340, 1080), PaymentMethod.card),
    ('change', const Size(2340, 1080), PaymentMethod.change),
    ('choose', const Size(2340, 1080), null),
    ('milo', const Size(2340, 1080), null),
  ]) {
    testWidgets('shot pay_$name', (t) async {
      final c = await _app(t, '/play', size: size, setup: (c) {
        if (method == null) {
          _unlockTo(c, 12);
          c.startFreePlay(name == 'milo' ? 'milo' : 'bella');
          _playUntil(c, MissionActivity.pay);
        } else {
          final m = services.missions.missions.firstWhere(
              (m) => m.requiredActivities.contains(MissionActivity.pay) && m.paymentMethod == method);
          _unlockTo(c, m.number);
          c.startMission(m.missionId);
          _playUntil(c, MissionActivity.pay);
          if (method == PaymentMethod.coins || method == PaymentMethod.notes) c.insertMoney(1);
        }
      });
      expect(c.read(gameControllerProvider).run!.step!.activity, MissionActivity.pay);
      await _save(t, 'pay_$name');
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  // The scanning counter: a start, half way, finished, and long lists.
  for (final (name, size, level, scans) in [
    ('start', const Size(2340, 1080), 8, 0),
    ('half', const Size(2340, 1080), 10, 1),
    ('done', const Size(1920, 1080), 8, 99),
    ('tablet', const Size(2048, 1536), 8, 1),
    ('long', const Size(2340, 1080), 105, 9),
  ]) {
    testWidgets('shot scan_$name', (t) async {
      final c = await _app(t, '/play', size: size, setup: (c) {
        _unlockTo(c, level);
        c.startMission(services.missions.byNumber(level).missionId);
        _playUntil(c, MissionActivity.scan);
        for (var i = 0; i < scans && c.nextUnscanned() != null; i++) {
          c.scanUnit(c.nextUnscanned()!);
        }
      });
      expect(c.read(gameControllerProvider).run!.step!.activity, MissionActivity.scan);
      await _save(t, 'scan_$name');
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    });
  }

  // The packing counter: a start, half way, all packed, four bags, a full tray.
  for (final (name, size, level, packed) in [
    ('start', const Size(2340, 1080), 10, 0),
    ('half', const Size(1920, 1080), 73, 9),
    ('done', const Size(2340, 1080), 10, 99),
    ('four', const Size(2340, 1080), 73, 0),
    ('two', const Size(2340, 1080), 94, 3),
    ('tablet', const Size(2048, 1536), 10, 1),
  ]) {
    testWidgets('shot bag_$name', (t) async {
      final c = await _app(t, '/play', size: size, setup: (c) {
        _unlockTo(c, level);
        c.startMission(services.missions.byNumber(level).missionId);
        _playUntil(c, MissionActivity.bag);
        for (final u in c.run!.bagging!.units.take(packed)) {
          c.placeInBag(u.unitId, services.bagging.suggestBag(c.run!.bagging!, u.unitId)!);
        }
      });
      expect(c.read(gameControllerProvider).run!.step!.activity, MissionActivity.bag);
      await _save(t, 'bag_$name');
      await t.pump(const Duration(seconds: 1));
    });
  }

  // The scale: a start, all on it, weighed, several kinds, a tablet.
  for (final (name, size, level, actions, junior) in [
    ('start', const Size(2340, 1080), 16, 0, false),
    ('ready', const Size(2340, 1080), 16, 3, false),
    ('done', const Size(1920, 1080), 16, 4, false),
    ('kinds', const Size(2340, 1080), 73, 5, false),
    ('grapes', const Size(2340, 1080), 17, 3, true),
    ('tablet', const Size(2048, 1536), 16, 2, false),
  ]) {
    testWidgets('shot weigh_$name', (t) async {
      final c = await _app(t, '/play', size: size, setup: (c) {
        _unlockTo(c, level);
        if (junior) c.setAgeMode(AgeMode.junior);
        c.startMission(services.missions.byNumber(level).missionId);
        _playUntil(c, MissionActivity.weigh);
        for (var i = 0; i < actions; i++) {
          final r = c.run!, w = services.scale.itemsToWeigh(r.session!.trolley).where((id) => !r.weighing.weighed.containsKey(id));
          if (c.placeOnScale(w.first) != WeighOutcome.placed) c.pressWeigh();
        }
      });
      expect(c.read(gameControllerProvider).run!.step!.activity, MissionActivity.weigh);
      await _save(t, 'weigh_$name');
      await t.pump(const Duration(seconds: 1));
    });
  }

  // The celebration in motion, and Kiki at every counter.
  testWidgets('shot party', (t) async {
    await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
      c.startMission('m001');
      playActiveRun(c);
    });
    for (var i = 0; i < 4; i++) {
      await _save(t, 'party_$i');
      await t.pump(const Duration(milliseconds: 600));
    }
    await t.pump(const Duration(seconds: 5));
  });
  for (final a in [MissionActivity.weigh, MissionActivity.scan, MissionActivity.pay, MissionActivity.bag]) {
    testWidgets('shot kiki_${a.name}', (t) async {
      await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
        final m = services.missions.missions.firstWhere(
            (m) => m.requiredActivities.contains(a) && m.requiredActivities.contains(MissionActivity.scan) && m.customerId == 'kiki');
        _unlockTo(c, m.number);
        c.startMission(m.missionId);
        while (c.run!.step!.activity != a) {
          playOneStep(c);
        }
      });
      await _save(t, 'kiki_${a.name}');
      await t.pump(const Duration(seconds: 1));
    });
  }

  // Ollie: the level popup, then every step of level 18.
  for (final (who, level) in [('ollie', 18), ('poppy', 19), ('coco', 20)]) {
  testWidgets('shot ${who}_popup', (t) async {
    await _app(t, '/missions', size: const Size(2340, 1080), setup: (c) => _unlockTo(c, level));
    MissionBriefing.show(t.element(find.byType(MissionSelectScreen)), services.missions.byNumber(level));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump(const Duration(milliseconds: 600));
    await _save(t, '${who}_popup');
  });
  }
  for (final a in [MissionActivity.scan, MissionActivity.pay, MissionActivity.bag, null]) {
    testWidgets('shot ollie_${a?.name ?? 'reward'}', (t) async {
      await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
        _unlockTo(c, 18);
        c.startMission(services.missions.byNumber(18).missionId);
        while (c.run!.step?.activity != a) {
          playOneStep(c);
        }
        while (a == MissionActivity.scan && c.nextUnscanned() != null) {
          c.scanUnit(c.nextUnscanned()!);
        }
      });
      await _save(t, 'ollie_${a?.name ?? 'reward'}');
      await t.pump(const Duration(seconds: 7));
    });
  }

  // Poppy: level 19 as in the picture, and the other steps of the level.
  for (final a in [MissionActivity.weigh, MissionActivity.scan, MissionActivity.pay, null]) {
    testWidgets('shot poppy_${a?.name ?? 'reward'}', (t) async {
      await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
        _unlockTo(c, 19);
        c.startMission(services.missions.byNumber(19).missionId);
        while (c.run!.step?.activity != a) {
          playOneStep(c);
        }
      });
      await _save(t, 'poppy_${a?.name ?? 'reward'}');
      await t.pump(const Duration(seconds: 7));
    });
  }

  // Coco: every step of level 20.
  for (final a in [MissionActivity.weigh, MissionActivity.scan, MissionActivity.pay, MissionActivity.bag, null]) {
    testWidgets('shot coco_${a?.name ?? 'reward'}', (t) async {
      await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
        _unlockTo(c, 20);
        c.startMission(services.missions.byNumber(20).missionId);
        while (c.run!.step?.activity != a) {
          playOneStep(c);
        }
      });
      await _save(t, 'coco_${a?.name ?? 'reward'}');
      await t.pump(const Duration(seconds: 7));
    });
  }

  // The belt while it rolls, a picture every 300 ms.
  testWidgets('shot belt', (t) async {
    await _app(t, '/play', size: const Size(2340, 1080), setup: (c) {
      _unlockTo(c, 20);
      c.startMission(services.missions.byNumber(20).missionId);
      while (c.run!.step?.activity != MissionActivity.scan) {
        playOneStep(c);
      }
    });
    await _save(t, 'belt_0');
    await t.tap(find.bySemanticsLabel('Auto-scan'));
    for (var i = 1; i <= 9; i++) {
      for (var j = 0; j < 19; j++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await _save(t, 'belt_$i');
    }
    await t.pump(const Duration(seconds: 7));
  });
}
