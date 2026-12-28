import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../game/application/game_controller.dart';
import '../../products/presentation/product_art.dart';
import '../domain/mission.dart';
import '../domain/mission_manager.dart';

class MissionSelectScreen extends ConsumerStatefulWidget {
  const MissionSelectScreen({super.key});
  @override
  ConsumerState<MissionSelectScreen> createState() => _MissionSelectScreenState();
}

/// Picture area of assets/source/game_map.png (see tools/build_map_art.py).
const _frame = Rect.fromLTWH(15, 15, 1778, 838);
const _dir = 'assets/images/map';
const _perRow = 5;

/// Tab pictures and widths. The first four fill the row; the rest scroll in.
const _tabs = <int, (String, double)>{
  1: ('tab_cart', 390),
  2: ('tab_apple', 334),
  3: ('tab_milk', 346),
  4: ('tab_shelf', 328),
  5: ('register', 390),
  6: ('list', 420),
  7: ('trophy', 420),
};

class _MissionSelectScreenState extends ConsumerState<MissionSelectScreen> {
  int? _chapter;
  final _scroll = ScrollController();
  final _tabKeys = {for (final c in MissionManager.chapterTitles.keys) c: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _showTab(jump: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int get _current {
    final s = ref.read(gameServicesProvider);
    return _chapter ?? s.missions.nextMission(ref.read(gameControllerProvider).progress.completedNumbers).chapter;
  }

  void _select(int chapter) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _chapter = chapter);
    _showTab();
  }

  void _showTab({bool jump = false}) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final tab = mounted ? _tabKeys[_current]?.currentContext : null;
        if (tab == null) return;
        Scrollable.ensureVisible(tab,
            alignment: .5, duration: jump ? Duration.zero : const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  /// Scrolls the board; past either end it turns to the next set of levels.
  void _step(int dir) {
    if (_scroll.hasClients) {
      final p = _scroll.position;
      final room = dir > 0 ? p.maxScrollExtent - p.pixels : p.pixels - p.minScrollExtent;
      if (room > 1) {
        _scroll.animateTo((p.pixels + dir * p.viewportDimension * .8).clamp(p.minScrollExtent, p.maxScrollExtent),
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        return;
      }
    }
    final to = _current + dir;
    if (MissionManager.chapterTitles.containsKey(to)) _select(to);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameServicesProvider);
    final (coins, stars) = ref.watch(gameControllerProvider.select((g) => (g.progress.coins, g.progress.stars)));
    final completed = ref.watch(gameControllerProvider.select((g) => g.progress.completedNumbers));
    final next = s.missions.nextMission(completed);
    final chapter = _chapter ?? next.chapter;
    final missions = s.missions.missions.where((m) => m.chapter == chapter).toList();
    // Ten levels fill the board in two big rows; more levels make smaller
    // rows, up to four, and after that the board scrolls.
    final rows = (missions.length / _perRow).ceil().clamp(2, 4);

    return Scaffold(
      backgroundColor: const Color(0xFF60A8F5),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest, frame: _frame, above: 255, below: 120, belowShare: .32);
        Widget at(double l, double t, double r, double b, Widget child) =>
            Positioned.fromRect(rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget count(int v, String what, double l, double r) => at(
            l, 32, r, 80,
            Semantics(
              label: '$v $what',
              excludeSemantics: true,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('$v', style: pictureType(34 * f.sy))),
            ));
        final gap = 11 * f.sx;
        final grid = f.rect(const Rect.fromLTRB(243, 221, 1531, 779));

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(
            rect: f.scene,
            child: Image.asset('$_dir/scene.webp',
                fit: BoxFit.fill, filterQuality: FilterQuality.medium, semanticLabel: 'Little Shop Manager. Game Map'),
          ),
          at(176, 16, 266, 106,
              PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: () => context.go('/'))),
          count(coins, 'coins', 1343, 1398),
          count(stars, 'stars', 1477, 1530),
          at(1557, 16, 1647, 106,
              PictureButton(asset: '$_dir/gear.webp', label: 'Settings for grown-ups', onTap: () async {
                if (await showParentGate(context) && context.mounted) context.push('/settings');
              })),
          at(
            190, 108, 1628, 214,
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 4 * f.sx),
                for (final c in MissionManager.chapterTitles.entries)
                  Padding(
                    padding: EdgeInsets.only(right: 10 * f.sx),
                    child: _ChapterTab(
                      key: _tabKeys[c.key],
                      label: '${c.key}. ${c.value}',
                      asset: '$_dir/${_tabs[c.key]!.$1}.webp',
                      width: _tabs[c.key]!.$2 * f.sx,
                      scale: f.sy,
                      selected: c.key == chapter,
                      onTap: () => _select(c.key),
                    ),
                  ),
              ]),
            ),
          ),
          Positioned.fromRect(
            rect: grid.inflate(gap / 2),
            child: GridView.builder(
              controller: _scroll,
              padding: EdgeInsets.all(gap / 2),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _perRow,
                mainAxisExtent: (grid.height - gap * (rows - 1)) / rows,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
              ),
              itemCount: missions.length,
              itemBuilder: (_, i) {
                final m = missions[i];
                final unlocked = s.missions.isUnlocked(m, completed);
                return _MissionCard(
                  mission: m,
                  unlocked: unlocked,
                  done: completed.contains(m.number),
                  isNext: m.number == next.number && !completed.contains(m.number),
                  onTap: unlocked
                      ? () => showDialog(context: context, builder: (_) => MissionBriefing(mission: m))
                      : () => GentleHint.show(context, 'Finish level ${m.number - 1} first!', ref: ref),
                );
              },
            ),
          ),
          at(1538, 220, 1590, 272,
              PictureButton(asset: '$_dir/up.webp', label: 'Scroll up', onTap: () => _step(-1))),
          at(1552, 280, 1578, 720, IgnorePointer(child: CustomPaint(painter: _ScrollBarPainter(_scroll)))),
          at(1541, 727, 1593, 779,
              PictureButton(asset: '$_dir/down.webp', label: 'Scroll down', onTap: () => _step(1))),
        ]);
      }),
    );
  }
}

const _outline = Color(0xFF8A4A1C);

class _ChapterTab extends ConsumerWidget {
  const _ChapterTab({
    super.key,
    required this.label,
    required this.asset,
    required this.width,
    required this.scale,
    required this.selected,
    required this.onTap,
  });
  final String label, asset;
  final double width, scale;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void tap() {
      ref.read(audioProvider)
        ..play(Sfx.pop)
        ..tap();
      onTap();
    }

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: CustomPaint(
          painter: _TabPainter(selected, scale),
          child: SizedBox(
            width: width,
            height: 102 * scale,
            child: Padding(
              padding: EdgeInsets.fromLTRB(width * .075, 12 * scale, width * .075, 32 * scale),
              child: Row(children: [
                Image.asset(asset, height: 50 * scale, width: 52 * scale, filterQuality: FilterQuality.medium),
                SizedBox(width: 10 * scale),
                Expanded(
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: pictureType(33 * scale))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabPainter extends CustomPainter {
  const _TabPainter(this.selected, this.k);
  final bool selected;
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final body = Rect.fromLTRB(1.5 * k, (selected ? 6 : 8) * k, s.width - 1.5 * k, (selected ? 78 : 71) * k);
    var shape = Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(body.height / 2)));
    if (selected) {
      final x = s.width * .51;
      shape = Path.combine(
          PathOperation.union,
          shape,
          Path()
            ..moveTo(x - 22 * k, body.bottom - 3 * k)
            ..lineTo(x, 100 * k)
            ..lineTo(x + 22 * k, body.bottom - 3 * k)
            ..close());
    }
    c.drawPath(shape.shift(Offset(0, 3 * k)), Paint()..color = const Color(0x55402010));
    c.drawPath(
        shape,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: selected
                ? const [Color(0xFFFFEE58), Color(0xFFFFD91F), Color(0xFFFFB917)]
                : const [Color(0xFFFFFFFF), Color(0xFFFFF8EE), Color(0xFFF3E2D3)],
          ).createShader(body));
    c.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.5 * k
          ..color = selected ? const Color(0xFFB5690F) : const Color(0xFFA98A86));
  }

  @override
  bool shouldRepaint(_TabPainter o) => o.selected != selected || o.k != k;
}

/// Shows how much of the board is visible; full when every level fits.
class _ScrollBarPainter extends CustomPainter {
  _ScrollBarPainter(this.controller) : super(repaint: controller);
  final ScrollController controller;

  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(s.width / 2);
    final track = Rect.fromLTRB(s.width * .15, 0, s.width * .85, s.height);
    c.drawRRect(RRect.fromRectAndRadius(track, r), Paint()..color = const Color(0xFF6E2D18));
    var top = 0.0, size = 1.0;
    if (controller.hasClients && controller.position.hasContentDimensions) {
      final p = controller.position;
      final all = p.maxScrollExtent + p.viewportDimension;
      size = p.viewportDimension / all;
      top = (p.pixels / all).clamp(0.0, 1 - size);
    }
    final thumb = RRect.fromRectAndRadius(Rect.fromLTWH(0, s.height * top, s.width, s.height * size), r);
    c.drawRRect(
        thumb,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFFFFE94A), Color(0xFFFFD21A), Color(0xFFF7A90F)])
              .createShader(Offset.zero & s));
    c.drawRRect(
        thumb,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * .1
          ..color = _outline);
  }

  @override
  bool shouldRepaint(_ScrollBarPainter o) => true;
}

/// Pictures cut from the map art, by level.
const _levelArt = {
  1: 'apple', 2: 'banana', 3: 'bread', 4: 'milk', 5: 'two',
  6: 'basket', 7: 'cheese', 8: 'register', 9: 'scanner', 10: 'list',
  11: 'basket', 35: 'trophy', 50: 'trophy', 65: 'trophy', 80: 'trophy', 105: 'trophy',
};

/// Pictures for later levels, by the first matching thing on the list.
const _productArt = {
  'apple': 'apple', 'banana': 'banana', 'bread': 'bread', 'milk': 'milk', 'cheese': 'cheese',
  'grapes': 'grapes', 'donut': 'donut', 'cereal': 'cereal', 'orange_juice': 'juice', 'mango_juice': 'juice',
  'chips': 'chips', 'carrot': 'carrot', 'ice_cream': 'frozen',
};

class _MissionCard extends ConsumerStatefulWidget {
  const _MissionCard({required this.mission, required this.unlocked, required this.done, required this.isNext, required this.onTap});
  final SupermarketMission mission;
  final bool unlocked, done, isNext;
  final VoidCallback onTap;

  @override
  ConsumerState<_MissionCard> createState() => _MissionCardState();
}

class _MissionCardState extends ConsumerState<_MissionCard> {
  bool _down = false;

  Widget _picture() {
    final m = widget.mission;
    Widget art(String name) => Image.asset('$_dir/$name.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (_levelArt[m.number] case final a?) return art(a);
    if (m.requiredActivities.contains(MissionActivity.delivery)) return art('box');
    if (m.requiredActivities.contains(MissionActivity.restock)) return art('shelf');
    if (m.requiredActivities.contains(MissionActivity.claw)) {
      return FittedBox(child: ProductArt(ref.watch(gameServicesProvider).catalog['teddy'], size: 100));
    }
    if (m.orders.isEmpty) {
      return FittedBox(child: SketchIcon(_iconFor(m.requiredActivities.first), size: 100));
    }
    final items = m.orders.first.items.keys;
    for (final id in items) {
      if (_productArt[id] case final a?) return art(a);
    }
    return FittedBox(child: ProductArt(ref.watch(gameServicesProvider).catalog[items.first], size: 100));
  }

  void _tap() {
    ref.read(audioProvider)
      ..play(Sfx.pop)
      ..tap();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mission;
    final state = !widget.unlocked ? 'locked' : (widget.done ? 'finished, 3 stars' : 'ready to play');
    return Semantics(
      button: true,
      label: 'Level ${m.number}: ${m.title}, $state',
      excludeSemantics: true,
      onTap: _tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          _tap();
        },
        child: AnimatedScale(
          scale: _down ? .95 : 1,
          duration: const Duration(milliseconds: 90),
          child: LayoutBuilder(builder: (context, b) {
            final w = b.maxWidth, h = b.maxHeight;
            // One picture pixel, and how much bigger things get on tall cards.
            final p = w / 249;
            final big = (h / (134 * p)).clamp(1.0, 1.3);
            final head = 34 * p * big;
            final star = 26 * p * big;
            Widget art(String n, double size) =>
                Image.asset('$_dir/$n.webp', width: size, height: size, filterQuality: FilterQuality.medium);
            return CustomPaint(
              painter: _CardPainter(p, widget.isNext),
              child: Stack(children: [
                Positioned(
                  left: 15 * p,
                  top: 9 * p,
                  width: 42 * p * big,
                  height: head,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFF7A33), Color(0xFFF24A14)]),
                      borderRadius: BorderRadius.circular(head * .4),
                      border: Border.all(color: const Color(0xFFB93A12), width: 1.5 * p),
                    ),
                    child: Center(
                      child: FittedBox(
                        child: Text('${m.number}', style: pictureType(head * .8, color: Colors.white, weight: 700, width: 110)),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20 * p + 42 * p * big,
                  right: 12 * p,
                  top: 6 * p,
                  height: head + 8 * p,
                  child: LayoutBuilder(
                    // Wraps to two lines, then shrinks to fit the header.
                    builder: (context, t) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: t.maxWidth),
                        child: Text(m.title,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: pictureType((m.title.length > 17 ? 20 : 23) * p * (1 + (big - 1) * .5), width: 76)),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 22 * p,
                  right: (widget.unlocked ? 22 : 74) * p,
                  top: head + 18 * p,
                  bottom: widget.isNext || big > 1.1 ? star + 16 * p : 12 * p,
                  child: _picture(),
                ),
                if (!widget.unlocked)
                  Positioned(
                      right: 18 * p,
                      top: head + 12 * p + (h - head - star - 30 * p - 48 * p * big).clamp(0, double.infinity) / 2,
                      child: art('lock', 48 * p * big)),
                Positioned(
                  left: 0,
                  right: big > 1.1 || widget.isNext ? 0 : 18 * p,
                  bottom: 12 * p,
                  child: Row(
                    mainAxisAlignment: big > 1.1 || widget.isNext ? MainAxisAlignment.center : MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 3; i++) art(widget.done ? 'star' : 'star_empty', star),
                    ],
                  ),
                ),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

/// Cream card with a stitched edge; the level to play next is sunny yellow.
class _CardPainter extends CustomPainter {
  const _CardPainter(this.p, this.sunny);
  final double p;
  final bool sunny;

  @override
  void paint(Canvas c, Size s) {
    RRect card(double inset) =>
        RRect.fromRectAndRadius((Offset.zero & s).deflate(inset * p), Radius.circular((24 - inset) * p));
    final all = Offset.zero & s;
    c.drawRRect(card(0).shift(Offset(0, 4 * p)), Paint()..color = const Color(0x66471F08));
    c.drawRRect(card(0), Paint()..color = sunny ? const Color(0xFFFFF3A0) : const Color(0xFFFFFBEF));
    c.drawRRect(
        card(3),
        Paint()
          ..shader = RadialGradient(
            radius: .9,
            colors: sunny
                ? const [Color(0xFFFFF27A), Color(0xFFFFE14A), Color(0xFFFFCF24)]
                : const [Color(0xFFFFF6E8), Color(0xFFFDEFDC), Color(0xFFF7E3CB)],
          ).createShader(all));
    if (sunny) {
      c.save();
      c.clipRRect(card(8));
      final o = Offset(s.width / 2, s.height * .52), len = s.width * .42;
      final rays = Path();
      for (var i = 0; i < 14; i++) {
        final a = i * math.pi / 7;
        rays
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + len * math.cos(a - .09), o.dy + len * math.sin(a - .09))
          ..lineTo(o.dx + len * math.cos(a + .09), o.dy + len * math.sin(a + .09))
          ..close();
      }
      c.drawPath(
          rays,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0xEEFFFFFF), Color(0x00FFFFFF)])
                .createShader(Rect.fromCircle(center: o, radius: len)));
      c.restore();
    }
    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6 * p
      ..color = sunny ? const Color(0xFFFFFDF0) : const Color(0xFFDDBB98);
    for (final m in (Path()..addRRect(card(7))).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 13 * p) {
        c.drawPath(m.extractPath(d, d + 8 * p), stitch);
      }
    }
    c.drawRRect(
        card(0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * p
          ..color = _outline);
  }

  @override
  bool shouldRepaint(_CardPainter o) => o.p != p || o.sunny != sunny;
}

SketchIconType _iconFor(MissionActivity a) => switch (a) {
      MissionActivity.shop => SketchIconType.trolley,
      MissionActivity.weigh => SketchIconType.scale,
      MissionActivity.scan => SketchIconType.scan,
      MissionActivity.pay => SketchIconType.coin,
      MissionActivity.bag => SketchIconType.bag,
      MissionActivity.giftWrap => SketchIconType.gift,
      MissionActivity.delivery => SketchIconType.truck,
      MissionActivity.restock => SketchIconType.store,
      MissionActivity.sort => SketchIconType.check,
      MissionActivity.clean => SketchIconType.broom,
      MissionActivity.claw => SketchIconType.hand,
      MissionActivity.popcorn => SketchIconType.sparkle,
      MissionActivity.decorate => SketchIconType.star,
      MissionActivity.samples => SketchIconType.slice,
      MissionActivity.flowers => SketchIconType.flower,
    };

/// Customer presents the mission and the picture shopping list.
class MissionBriefing extends ConsumerWidget {
  const MissionBriefing({super.key, required this.mission});
  final SupermarketMission mission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final junior = ref.watch(gameControllerProvider.select((g) => g.progress.isJunior));
    final order = mission.orders.isEmpty ? null : mission.orders.first;
    final items = order == null ? <String, int>{} : (junior ? s.lists.trimForJunior(order.items) : order.items);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(audioProvider).say(mission.story));
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(40 * u),
      child: SketchPanel(
        padding: EdgeInsets.all(28 * u),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1300 * u),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CustomerAvatar(characterId: mission.customerId, pose: CustomerPose.shopping, height: 380 * u),
            SizedBox(width: 24 * u),
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Level ${mission.number}: ${mission.title}', style: context.ts(54)),
                SizedBox(height: 6 * u),
                SpeechBubble(child: Text(mission.story, style: context.ts(36))),
                if (items.isNotEmpty) ...[
                  SizedBox(height: 10 * u),
                  Wrap(spacing: 14 * u, runSpacing: 10 * u, children: [
                    for (final e in items.entries)
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        ProductArt(s.catalog[e.key], size: 96 * u),
                        Text(junior ? '' : '× ${e.value}', style: context.ts(32)),
                      ]),
                  ]),
                ],
                if (mission.orders.length > 1)
                  Padding(
                    padding: EdgeInsets.only(top: 8 * u),
                    child: Row(children: [
                      Text('Also in the queue: ', style: context.ts(32)),
                      for (final o in mission.orders.skip(1)) CustomerAvatar(characterId: o.customerId, height: 90 * u, animate: false),
                    ]),
                  ),
                SizedBox(height: 10 * u),
                Wrap(spacing: 8 * u, children: [
                  for (final a in mission.requiredActivities)
                    SketchPanel(
                      color: Palette.white,
                      padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 4 * u),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        SketchIcon(_iconFor(a), size: 32 * u),
                        SizedBox(width: 6 * u),
                        Text(a.label, style: context.ts(28)),
                      ]),
                    ),
                ]),
                SizedBox(height: 20 * u),
                Row(children: [
                  SketchButton(label: 'Not now', icon: SketchIconType.back, size: .8, onTap: () => Navigator.of(context).pop()),
                  SizedBox(width: 16 * u),
                  SketchButton(
                    label: "Let's go!",
                    icon: SketchIconType.play,
                    color: Palette.green,
                    sound: Sfx.greet,
                    onTap: () {
                      final c = ref.read(gameControllerProvider.notifier);
                      if (c.run != null) c.abandonRun();
                      if (c.startMission(mission.missionId)) {
                        Navigator.of(context).pop();
                        context.push('/play');
                      }
                    },
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
