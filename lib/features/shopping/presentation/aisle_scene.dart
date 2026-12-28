import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../customers/domain/entities/customer.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../game/application/game_services.dart';
import '../../shelves/presentation/department_view.dart' show SlotRef;
import '../../trolley/domain/trolley.dart';
import '../domain/services/shopping_services.dart';
import 'aisle_art.dart';
import 'picture_shelf.dart';
import 'shopping_list_panel.dart';

/// The supermarket aisle: helper bear + list (left), shelves (centre),
/// trolley (right), departments (bottom). Live widgets on top of the picture.
class AisleScene extends ConsumerStatefulWidget {
  const AisleScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  ConsumerState<AisleScene> createState() => _AisleSceneState();
}

class _AisleSceneState extends ConsumerState<AisleScene> {
  final _trolleyKey = GlobalKey();
  PageController? _pages;
  final _wiggles = <String, int>{};
  CustomerPose _pose = CustomerPose.shopping;
  String? _bubble;
  String? _helpProduct;
  Timer? _poseTimer;
  double _scale = 1;

  GameServices get s => ref.read(gameServicesProvider);
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final session = c.run?.session;
      if (session == null) return;
      final name = s.customers[session.customerId].name.split(' ').first;
      ref.read(audioProvider).play(Sfx.greet);
      if (session.shoppingList != null) {
        ref.read(audioProvider).say('Hello! Can you find everything on $name\'s list?');
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in [...aisleCommonArt, for (final id in producePictures.keys) ...{'p_$id', goodsFile(id)}]) {
      precacheImage(AssetImage('$aisleDir/$n.webp'), context);
    }
  }

  @override
  void dispose() {
    _poseTimer?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  List<Department> _openDepartments() {
    final open = ref.read(gameControllerProvider).progress.unlockedDepartments;
    return s.departments.departments.where((d) => open.contains(d.departmentId)).toList();
  }

  void _react(CustomerPose pose, [String? bubble]) {
    _poseTimer?.cancel();
    setState(() {
      _pose = pose;
      if (bubble != null) _bubble = bubble;
    });
    _poseTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _pose = CustomerPose.shopping);
    });
  }

  void _pick(String shelfId, int slotIndex, Offset? from) {
    final audio = ref.read(audioProvider);
    final shelf = ref.read(gameControllerProvider).shelves[shelfId]!;
    final product = s.catalog[shelf.shelfSlots[slotIndex].productId];
    final outcome = c.pickFromShelf(shelfId, slotIndex);
    final customer = s.customers[c.run?.session?.customerId ?? 'milo'].name.split(' ').first;
    switch (outcome) {
      case PickOutcome.added:
      case PickOutcome.lineComplete:
      case PickOutcome.listComplete:
        audio.play(Sfx.pickup);
        audio.bump();
        if (from != null) {
          final size = 100 * _scale;
          FlyingProduct.fly(context, product, from, FlyingProduct.centerOf(_trolleyKey),
              size: size, picture: AisleProduct(product, size: size), onLand: () => audio.play(Sfx.place));
        } else {
          audio.play(Sfx.place);
        }
        if (_helpProduct == product.productId) _helpProduct = null;
        if (outcome == PickOutcome.listComplete) {
          audio.play(Sfx.success);
          _react(CustomerPose.happy, 'That\'s everything!\nOff to the checkout!');
          GentleHint.show(context, 'Everything is in the trolley! Tap the checkout button.', color: Palette.mint, ref: ref);
        } else if (outcome == PickOutcome.lineComplete) {
          audio.play(Sfx.sparkle);
          _react(CustomerPose.happy, 'Yay, ${product.nameFor(2).toLowerCase()} done!');
        } else {
          _react(CustomerPose.happy, 'Great! Tap the trolley to\nput something back.');
        }
      case PickOutcome.notOnList:
        audio.play(Sfx.oops);
        setState(() => _wiggles[shelf.shelfSlots[slotIndex].slotId] = (_wiggles[shelf.shelfSlots[slotIndex].slotId] ?? 0) + 1);
        _react(CustomerPose.surprised, 'Oh! $customer doesn\'t need ${product.name.toLowerCase()} today.');
        GentleHint.show(context, 'Look at the list: ${product.name} isn\'t on it.', ref: ref);
      case PickOutcome.alreadyEnough:
        audio.play(Sfx.oops);
        _react(CustomerPose.surprised, 'We already have enough ${product.nameFor(2).toLowerCase()}!');
      case PickOutcome.emptySlot:
        final r = c.quickRestockSlot(shelfId, slotIndex);
        audio.play(r == QuickRestockOutcome.fromTruck ? Sfx.truck : Sfx.place);
        GentleHint.show(
            context,
            r == QuickRestockOutcome.fromTruck
                ? 'The truck brought more ${product.nameFor(2).toLowerCase()}!'
                : 'Pip brought more ${product.nameFor(2).toLowerCase()} from the store room!',
            color: Palette.sky,
            ref: ref);
      case PickOutcome.trolleyFull:
        GentleHint.show(context, 'The trolley is full! Take something out first.', ref: ref);
      case PickOutcome.invalid:
        break;
    }
  }

  void _goTo(int page) {
    _pages?.animateToPage(page, duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
  }

  void _help() {
    final list = c.run?.session?.shoppingList;
    if (list == null) {
      GentleHint.show(context, 'Pick anything you like, then go to the checkout!', ref: ref);
      return;
    }
    final next = list.requestedItems.where((i) => !i.completed).firstOrNull;
    if (next == null) {
      GentleHint.show(context, 'All done! Tap the checkout button.', ref: ref);
      return;
    }
    final p = s.catalog[next.productId];
    final dept = s.departments.forProduct(p);
    final idx = _openDepartments().indexWhere((d) => d.departmentId == dept.departmentId);
    setState(() => _helpProduct = p.productId);
    if (idx >= 0) _goTo(idx);
    GentleHint.show(context, 'Find the ${p.name.toLowerCase()} in ${dept.name}!', ref: ref);
  }

  void _checkout() {
    if (c.finishShopping()) return;
    final free = c.run?.session?.shoppingList == null;
    GentleHint.show(context, free ? 'Put something in the trolley first!' : 'Find everything on the list first!', ref: ref);
  }

  void _putBack(String productId) {
    if (!c.returnFromTrolley(productId)) return;
    ref.read(audioProvider).play(Sfx.place);
    GentleHint.show(context, '${s.catalog[productId].name} went back on the shelf.', ref: ref);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameControllerProvider.select((g) => g.run?.session));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final missionId = ref.watch(gameControllerProvider.select((g) => g.run?.missionId));
    if (session == null) return const SizedBox.shrink();
    final depts = _openDepartments();
    var pageIdx = depts.indexWhere((d) => d.departmentId == session.currentDepartment);
    if (pageIdx < 0) pageIdx = 0;
    _pages ??= PageController(initialPage: pageIdx);
    final dept = depts[pageIdx];
    final look = s.progression.lookFor(progress);
    final list = session.shoppingList;
    final junior = progress.isJunior;
    final mission = missionId == null ? null : s.missions.byId(missionId);

    final needed = <String>{
      if (list != null)
        for (final i in list.requestedItems)
          if (!i.completed) i.productId,
    };
    final neededDepts = {for (final id in needed) s.departments.forProduct(s.catalog[id]).departmentId};
    final showTutorial = list != null && list.totalCollected == 0 && (junior || (mission?.number ?? 99) <= 3);
    final handOn = _helpProduct ?? (showTutorial ? needed.firstOrNull : null);
    final name = s.customers[session.customerId].name.split(' ').first;
    final inTrolley = session.trolley.itemCount;

    return Scaffold(
      backgroundColor: const Color(0xFF58ABFB),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest, frame: aisleFrame, above: 255, below: 120, belowShare: .32);
        final k = _scale = f.sx < f.sy ? f.sx : f.sy;
        Widget at(double l, double t, double r, double b, Widget child) =>
            Positioned.fromRect(rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget words(double l, double t, double r, double b, String text, double size, {TextStyle? style}) => at(
            l, t, r, b,
            Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, textAlign: TextAlign.center, style: style ?? pictureType(size * k)))));
        Widget image(String file) => Image.asset('$aisleDir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        TextStyle white(double size, Color rim) => pictureType(size * k, color: Colors.white, shadows: [
              for (final o in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1), Offset(0, 2)])
                Shadow(color: rim, offset: o * 1.6 * k, blurRadius: 1.5 * k),
            ]);

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),
          Positioned.fromRect(
              rect: f.rect(aisleFrame), child: IgnorePointer(child: CustomPaint(painter: AisleDecoPainter(look)))),

          // ---------------- TOP BAR
          at(66, 35, 154, 123, PictureButton(asset: '$aisleDir/home.webp', label: 'Home', onTap: widget.onHome)),
          if (widget.title case final title?) words(254, 54, 466, 104, title.replaceFirst('  (', '\n('), 33),
          at(1343, 36, 1429, 122, PictureButton(asset: '$aisleDir/help.webp', label: 'Help me', onTap: _help)),
          for (final (v, what, l, r) in [(progress.coins, 'coins', 1508.0, 1566.0), (progress.stars, 'stars', 1656.0, 1712.0)])
            at(l, 55, r, 101,
                Semantics(
                  label: '$v $what',
                  excludeSemantics: true,
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text('$v', style: pictureType(33 * k))),
                )),

          // ---------------- LEFT: helper bear + list
          at(
            148, 146, 448, 214,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 300 * f.sx),
                child: Text(
                  _bubble ??
                      (list == null ? 'Pick anything you like!' : 'Hello! Can you help me\nfind these items?'),
                  textAlign: TextAlign.center,
                  style: pictureType(30 * k).copyWith(height: 1.15),
                ),
              ),
            ),
          ),
          at(118, 216, 448, 466, IgnorePointer(child: _Bear(happy: _pose == CustomerPose.happy, wobble: _pose == CustomerPose.surprised, child: image('bear')))),
          words(186, 464, 392, 506, list == null ? 'Free Shopping' : '$name’s List', 34, style: white(34, const Color(0xFF9E0F18))),
          if (list != null) ...[
            at(98, 526, 430, 660, ShoppingListRows(list: list, catalog: s.catalog, junior: junior, scale: k)),
          ] else
            at(
              98, 526, 426, 658,
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Fill the trolley with\nanything you like,\nthen tap Checkout!',
                      textAlign: TextAlign.center, style: pictureType(29 * k).copyWith(height: 1.3)),
                ),
              ),
            ),

          // ---------------- CENTRE: the shelves
          Positioned.fromRect(
            rect: f.rect(shelfInside),
            child: ClipPath(
              clipper: const ShelfClipper(),
              child: PageView.builder(
              controller: _pages,
              itemCount: depts.length,
              onPageChanged: (i) {
                ref.read(audioProvider).play(Sfx.trolley);
                c.selectDepartment(depts[i].departmentId);
              },
              itemBuilder: (_, i) => PictureShelf(
                department: depts[i],
                highlight: junior ? needed : const {},
                handOn: handOn,
                wiggles: _wiggles,
                onPick: _pick,
              ),
            )),
          ),
          at(692, 180, 1124, 262, IgnorePointer(child: image('sign'))),
          at(
            778, 192, 1038, 248,
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (dept.departmentId != 'produce') ...[
                    Image.asset('$aisleDir/tab_${dept.departmentId}.webp',
                        height: 50 * k, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
                    SizedBox(width: 8 * k),
                  ],
                  Text(dept.name, style: white(44, const Color(0xFF07470F))),
                ]),
              ),
            ),
          ),
          at(698, 186, 774, 256, _Arrow('Previous department', () => _goTo((pageIdx - 1) % depts.length))),
          at(1042, 186, 1118, 256, _Arrow('Next department', () => _goTo((pageIdx + 1) % depts.length))),

          // ---------------- RIGHT: trolley
          at(
            1335, 200, 1740, 490,
            DragTarget<SlotRef>(
              onAcceptWithDetails: (d) => _pick(d.data.shelfId, d.data.slotIndex, null),
              builder: (_, cand, _) => AnimatedOpacity(
                opacity: cand.isEmpty ? 0 : 1,
                duration: const Duration(milliseconds: 150),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(radius: .6, colors: [Color(0xCCFFF27A), Color(0x00FFE24A)]),
                  ),
                ),
              ),
            ),
          ),
          at(1425, 158, 1712, 424, _TrolleyLoad(key: _trolleyKey, trolley: session.trolley, services: s, onTap: _putBack)),
          at(1425, 258, 1712, 424, IgnorePointer(child: image('trolley_front'))),
          words(1478, 496, 1704, 540, '$inTrolley in the trolley', 35),
          at(1351, 562, 1756, 681, PictureButton(asset: '$aisleDir/checkout.webp', label: 'Checkout', sound: Sfx.trolley, onTap: _checkout)),
          if (list != null && session.canCheckout)
            at(1640, 610, 1750, 720, IgnorePointer(child: FittedBox(child: TutorialHand(size: 110 * k)))),

          // ---------------- BOTTOM: departments
          at(81, 728, 167, 814,
              PictureButton(asset: '$aisleDir/prev.webp', label: 'Previous', onTap: () => _goTo((pageIdx - 1) % depts.length))),
          at(1649, 728, 1735, 814,
              PictureButton(asset: '$aisleDir/next.webp', label: 'Next', onTap: () => _goTo((pageIdx + 1) % depts.length))),
          for (final (i, d) in s.departments.departments.indexed)
            if (i < _tabs.length)
              at(
                _tabs[i].$1, 703, _tabs[i].$2, 824,
                _DepartmentTab(
                  department: d,
                  scale: k,
                  selected: d == dept,
                  open: depts.contains(d),
                  needed: neededDepts.contains(d.departmentId),
                  onTap: () => depts.contains(d)
                      ? _goTo(depts.indexOf(d))
                      : GentleHint.show(context, '${d.name} opens after level ${d.unlockAfterMission}!', ref: ref),
                ),
              ),
        ]);
      }),
    );
  }
}

/// Left and right edges of the department buttons in the picture.
const _tabs = <(double, double)>[
  (185, 346), (351, 518), (524, 675), (682, 833), (839, 990), (997, 1152), (1158, 1311), (1318, 1470), (1476, 1631),
];

class _Arrow extends StatelessWidget {
  const _Arrow(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap),
      );
}

class _DepartmentTab extends StatelessWidget {
  const _DepartmentTab({
    required this.department,
    required this.scale,
    required this.selected,
    required this.open,
    required this.needed,
    required this.onTap,
  });
  final Department department;
  final double scale;
  final bool selected, open, needed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = scale;
    final id = department.departmentId;
    final icon = id == 'produce' ? 'one_apple' : 'tab_$id';
    return Semantics(
      button: true,
      selected: selected,
      label: open ? department.name : '${department.name}, locked',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
          if (selected)
            // Its glow reaches past the button.
            LayoutBuilder(
              builder: (_, b) => OverflowBox(
                maxWidth: b.maxWidth * 1.13,
                maxHeight: b.maxHeight * 1.29,
                child: Image.asset('$aisleDir/tab_on.webp',
                    width: b.maxWidth * 1.13, height: b.maxHeight * 1.29, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              ),
            ),
          LayoutBuilder(builder: (context, b) {
            final h = b.maxHeight, w = b.maxWidth;
            final words = department.name.split(' & ');
            // Short names fit on one line, like the picture.
            final label = department.name.length > 11 ? '${words.first} &\n${words.last}' : department.name;
            return Stack(children: [
                Positioned(
                  left: 0, right: 0, top: h * .1, height: h * .47,
                  child: Image.asset(open ? '$aisleDir/$icon.webp' : 'assets/images/map/lock.webp', filterQuality: FilterQuality.medium),
                ),
                Positioned(
                  left: w * .07, right: w * .07, top: h * .56, height: h * .3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: pictureType((label.contains('\n') ? 24 : 30) * k, color: open ? pictureInk : const Color(0xFF9A6A52))
                            .copyWith(height: .95)),
                  ),
                ),
              ]);
          }),
          if (needed)
            Positioned(right: 4 * k, top: 0, child: Image.asset('assets/images/map/star.webp', height: 36 * k)),
        ]),
      ),
    );
  }
}

/// The bear stands behind the list card, so it stretches up from there. It
/// only ever grows, because the same bear is also part of the picture.
class _Bear extends StatefulWidget {
  const _Bear({required this.happy, required this.wobble, required this.child});
  final bool happy, wobble;
  final Widget child;
  @override
  State<_Bear> createState() => _BearState();
}

class _BearState extends State<_Bear> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = _c.value * 2 * math.pi;
          final up = widget.happy ? math.sin(t * 2).abs() * .035 : (1 + math.sin(t)) * .005;
          return Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(widget.wobble ? 1 + math.sin(t * 3).abs() * .025 : 1, 1 + up, 1),
            child: child,
          );
        },
      );
}

/// Products heaped in the basket, behind its wires but clear of its sign.
/// Tap one to put it back.
class _TrolleyLoad extends StatelessWidget {
  const _TrolleyLoad({super.key, required this.trolley, required this.services, required this.onTap});
  final ShoppingTrolley trolley;
  final GameServices services;
  final void Function(String productId) onTap;

  @override
  Widget build(BuildContext context) {
    final units = [
      for (final id in trolley.order)
        for (var i = 0; i < trolley.quantityOf(id); i++) id,
    ].take(24).toList();
    final perRow = units.length <= 8 ? 4 : (units.length <= 15 ? 5 : 8);
    return BounceOnChange(
      trigger: trolley.itemCount,
      child: LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth, h = b.maxHeight;
        final item = math.min(h * (units.length <= 4 ? .36 : .27), w * .74 / perRow * 1.2);
        final step = (w * .74 - item) / (perRow - 1);
        return Stack(clipBehavior: Clip.none, children: [
          for (final (i, id) in units.indexed)
            Positioned(
              left: w * .13 + (i % perRow) * step,
              top: h * .65 - item - (i ~/ perRow) * item * .82,
              child: Semantics(
                button: true,
                label: 'Put back ${services.catalog[id].name}',
                child: GestureDetector(
                  onTap: () => onTap(id),
                  child: AisleProduct(services.catalog[id], size: item),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}
