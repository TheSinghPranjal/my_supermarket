import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/art/deco_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';
import '../../progression/data/progression_data.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../domain/flower_stall.dart';

/// Shared shape of every mini-game: how many to do, which ids are done,
/// and a callback when one more is done.
typedef ProgressCallback = void Function(String id);

// =================================================================== SORT
/// Drag unsorted products into the right department basket.
class SortGame extends ConsumerStatefulWidget {
  const SortGame({super.key, required this.products, required this.done, required this.onSort});
  final List<String> products;
  final Set<String> done;

  /// Returns true when the product belongs in that department.
  final bool Function(String productId, String departmentId) onSort;

  @override
  ConsumerState<SortGame> createState() => _SortGameState();
}

class _SortGameState extends ConsumerState<SortGame> {
  final _wiggle = <String, int>{};

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final open = ref.watch(gameControllerProvider.select((g) => g.progress.unlockedDepartments));
    final depts = <Department>{
      for (final id in widget.products) s.departments.forProduct(s.catalog[id]),
      ...s.departments.departments.where((d) => open.contains(d.departmentId)).take(4),
    }.toList();
    final left = widget.products.where((p) => !widget.done.contains(p)).toList();
    return Column(children: [
      SizedBox(height: 10 * u),
      SketchPanel(
        color: Palette.white,
        padding: EdgeInsets.symmetric(horizontal: 22 * u, vertical: 4 * u),
        child: Text(left.isEmpty ? 'All sorted! Great job!' : 'Drag each item to its department', style: context.ts(38)),
      ),
      Expanded(
        child: Center(
          child: Wrap(spacing: 18 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
            for (final id in left)
              Draggable<String>(
                data: id,
                feedback: ProductArt(s.catalog[id], size: 190 * u),
                childWhenDragging: SizedBox.square(dimension: 170 * u),
                onDragStarted: () => ref.read(audioProvider).play(Sfx.pickup),
                child: ProductArt(s.catalog[id], size: 170 * u),
              ),
          ]),
        ),
      ),
      Wrap(spacing: 16 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
        for (final d in depts)
          DragTarget<String>(
            onAcceptWithDetails: (det) {
              final audio = ref.read(audioProvider);
              if (widget.onSort(det.data, d.departmentId)) {
                audio.play(Sfx.sparkle);
                audio.bump();
              } else {
                audio.play(Sfx.oops);
                setState(() => _wiggle[d.departmentId] = (_wiggle[d.departmentId] ?? 0) + 1);
                final right = s.departments.forProduct(s.catalog[det.data]);
                GentleHint.show(context, '${s.catalog[det.data].name} lives in ${right.name}.', ref: ref);
              }
            },
            builder: (_, cand, _) => Wiggle(
              trigger: _wiggle[d.departmentId] ?? 0,
              child: AnimatedScale(
                scale: cand.isNotEmpty ? 1.1 : 1,
                duration: const Duration(milliseconds: 150),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ProductBadge(product: s.catalog[d.iconProductId], size: 150 * u, color: d.tint),
                  SketchPanel(
                    color: Palette.white,
                    padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 2 * u),
                    child: Text(d.name, style: context.ts(28)),
                  ),
                ]),
              ),
            ),
          ),
      ]),
      SizedBox(height: 16 * u),
    ]);
  }
}

// ================================================================== CLEAN
/// Rub the spills away with the mop. Each spill fades as you scrub it.
class CleanGame extends ConsumerStatefulWidget {
  const CleanGame({super.key, required this.count, required this.done, required this.onClean});
  final int count;
  final Set<String> done;
  final ProgressCallback onClean;
  @override
  ConsumerState<CleanGame> createState() => _CleanGameState();
}

class _CleanGameState extends ConsumerState<CleanGame> {
  final _scrub = <String, double>{};
  Offset? _mop;
  static const _colors = [Palette.orange, Palette.sky, Palette.berry, Palette.green, Palette.cheese, Palette.chocolate];

  void _rub(String id, double amount) {
    if (widget.done.contains(id)) return;
    final v = (_scrub[id] ?? 0) + amount;
    setState(() => _scrub[id] = v);
    if (v >= 1) {
      ref.read(audioProvider).play(Sfx.sparkle);
      widget.onClean(id);
    } else if ((v * 6).floor() != ((v - amount) * 6).floor()) {
      ref.read(audioProvider).play(Sfx.mop);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final r = math.Random(7);
      final spots = [
        for (var i = 0; i < widget.count; i++)
          (id: 'spill_$i', pos: Offset(w * (.12 + .76 * r.nextDouble()), h * (.2 + .6 * r.nextDouble())), color: _colors[i % _colors.length]),
      ];
      final size = h * .22;
      return GestureDetector(
        onPanUpdate: (d) {
          setState(() => _mop = d.localPosition);
          for (final sp in spots) {
            if ((sp.pos - d.localPosition).distance < size * .55) _rub(sp.id, d.delta.distance / 900);
          }
        },
        onPanEnd: (_) => setState(() => _mop = null),
        onTapUp: (d) {
          for (final sp in spots) {
            if ((sp.pos - d.localPosition).distance < size * .55) _rub(sp.id, .34);
          }
        },
        child: Stack(children: [
          Positioned.fill(child: Container(color: Colors.transparent)),
          for (final sp in spots)
            Positioned(
              left: sp.pos.dx - size / 2,
              top: sp.pos.dy - size / 2,
              width: size,
              height: size,
              child: widget.done.contains(sp.id)
                  ? const SparkleBurst()
                  : Opacity(
                      opacity: (1 - (_scrub[sp.id] ?? 0)).clamp(.1, 1).toDouble(),
                      child: CustomPaint(painter: SpillPainter(sp.color)),
                    ),
            ),
          if (_mop != null)
            Positioned(
              left: _mop!.dx - 60 * u,
              top: _mop!.dy - 200 * u,
              width: 120 * u,
              height: 240 * u,
              child: const IgnorePointer(child: CustomPaint(painter: MopPainter())),
            )
          else
            Positioned(
              right: 30 * u,
              bottom: 20 * u,
              width: 100 * u,
              height: 200 * u,
              child: const CustomPaint(painter: MopPainter()),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: 8 * u,
            child: Center(
              child: SketchPanel(
                color: Palette.white,
                padding: EdgeInsets.symmetric(horizontal: 20 * u, vertical: 4 * u),
                child: Text('Rub the spills with your finger to mop them up!', style: context.ts(34)),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

// =================================================================== CLAW
/// Move the claw over a toy and press Grab. Missing is fine, just try again.
class ClawGame extends ConsumerStatefulWidget {
  const ClawGame({super.key, required this.count, required this.done, required this.onWin});
  final int count;
  final Set<String> done;
  final ProgressCallback onWin;
  @override
  ConsumerState<ClawGame> createState() => _ClawGameState();
}

class _ClawGameState extends ConsumerState<ClawGame> with SingleTickerProviderStateMixin {
  double _x = .38;
  late final AnimationController _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  String? _holding;
  int _round = 0;

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  List<({String id, double x})> _toys(List<ProductDefinition> pool) {
    final r = math.Random(_round + 3);
    // x = fraction of the machine width; the prize chute sits at the right.
    return [for (var i = 0; i < 5; i++) (id: pool[r.nextInt(pool.length)].productId, x: .14 + i * .12)];
  }

  Future<void> _grab(List<({String id, double x})> toys) async {
    if (_drop.isAnimating) return;
    final audio = ref.read(audioProvider);
    audio.play(Sfx.pop);
    final hit = toys.where((t) => (t.x - _x).abs() < .05).firstOrNull;
    await _drop.animateTo(.5);
    setState(() => _holding = hit?.id);
    await _drop.animateTo(1);
    if (!mounted) return;
    if (hit != null) {
      audio.play(Sfx.success);
      widget.onWin('claw_${_round}_${hit.id}');
      setState(() {
        _round++;
        _holding = null;
      });
    } else {
      GentleHint.show(context, 'So close! Line the claw up over a toy and try again.', ref: ref);
    }
    _drop.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final pool = s.catalog.products.where((p) => p.category == ProductCategory.toy).toList();
    final toys = _toys(pool.isEmpty ? s.catalog.products : pool);
    return LayoutBuilder(builder: (context, box) {
      final mh = box.maxHeight * .92;
      final mw = mh * .8;
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(
          width: mw,
          height: mh,
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: ClawMachinePainter())),
            for (final t in toys)
              if (t.id != _holding || _drop.value == 0)
                Positioned(
                  left: mw * t.x - mw * .06,
                  top: mh * .54,
                  child: ProductArt(s.catalog[t.id], size: mw * .12),
                ),
            AnimatedBuilder(
              animation: _drop,
              builder: (_, _) {
                final down = _drop.value < .5 ? _drop.value * 2 : 2 - _drop.value * 2;
                final cx = mw * _x;
                final y = mh * (.1 + .36 * down);
                return Stack(children: [
                  Positioned(left: cx - 2, top: mh * .08, width: 4, height: y - mh * .08, child: Container(color: Palette.graphite)),
                  Positioned(
                    left: cx - mw * .07,
                    top: y,
                    width: mw * .14,
                    child: Column(children: [
                      SizedBox(
                        width: mw * .14,
                        height: mw * .11,
                        child: CustomPaint(painter: _ClawPainter(open: _drop.value < .45 || _drop.value > .95)),
                      ),
                      if (_holding != null && _drop.value > .5) ProductArt(s.catalog[_holding!], size: mw * .12),
                    ]),
                  ),
                ]);
              },
            ),
          ]),
        ),
        SizedBox(width: 30 * u),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Won ${widget.done.length} of ${widget.count}', style: context.ts(40, color: Palette.white)),
          SizedBox(height: 20 * u),
          Row(children: [
            RoundSketchButton(SketchIconType.back, semantic: 'Move left', onTap: () => setState(() => _x = (_x - .06).clamp(.14, .62))),
            SizedBox(width: 16 * u),
            RoundSketchButton(SketchIconType.arrowRight, semantic: 'Move right', onTap: () => setState(() => _x = (_x + .06).clamp(.14, .62))),
          ]),
          SizedBox(height: 20 * u),
          SketchButton(label: 'Grab!', icon: SketchIconType.hand, color: Palette.tomato, onTap: () => _grab(toys)),
        ]),
      ]);
    });
  }
}

class _ClawPainter extends CustomPainter {
  _ClawPainter({required this.open});
  final bool open;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 80);
    final spread = open ? 1.0 : .45;
    for (final side in [-1.0, 1.0]) {
      final prong = Path()
        ..moveTo(50 + side * 8, 26)
        ..quadraticBezierTo(50 + side * 44 * spread, 40, 50 + side * 24 * spread, 76);
      Sketch.stroke(c, prong, seed: side > 0 ? 3 : 4, width: 7, color: Palette.grey);
      Sketch.stroke(c, prong, seed: side > 0 ? 5 : 6, width: 2, color: Palette.graphite);
    }
    Sketch.shape(c, Sketch.rrect(30, 6, 70, 32, 8), Palette.tomato, seed: 7);
    c.restore();
  }

  @override
  bool shouldRepaint(_ClawPainter old) => old.open != open;
}

// ================================================================ POPCORN
/// Add kernels, press Pop, then fill the tubs.
class PopcornGame extends ConsumerStatefulWidget {
  const PopcornGame({super.key, required this.count, required this.done, required this.onFill});
  final int count;
  final Set<String> done;
  final ProgressCallback onFill;
  @override
  ConsumerState<PopcornGame> createState() => _PopcornGameState();
}

class _PopcornGameState extends ConsumerState<PopcornGame> with SingleTickerProviderStateMixin {
  int _kernels = 0;
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  double _tub = 0;

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  bool get _popped => _pop.value >= 1;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final audio = ref.read(audioProvider);
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight;
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(
          width: h * .62,
          height: h * .8,
          child: AnimatedBuilder(
            animation: _pop,
            builder: (_, _) => CustomPaint(painter: PopcornMachinePainter(kernels: _kernels * 5, popped: (_pop.value * 40).round())),
          ),
        ),
        SizedBox(width: 30 * u),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Tubs filled: ${widget.done.length} of ${widget.count}', style: context.ts(40, color: Palette.white)),
          SizedBox(height: 16 * u),
          if (!_popped && !_pop.isAnimating) ...[
            SketchButton(
              label: 'Add kernels ($_kernels/3)',
              color: Palette.cheese,
              enabled: _kernels < 3,
              onTap: () {
                audio.play(Sfx.pickup);
                setState(() => _kernels++);
              },
            ),
            SizedBox(height: 12 * u),
            SketchButton(
              label: 'Pop!',
              icon: SketchIconType.sparkle,
              color: Palette.tomato,
              enabled: _kernels >= 3,
              onTap: () async {
                for (var i = 0; i < 4; i++) {
                  Future.delayed(Duration(milliseconds: 300 * i), () => audio.play(Sfx.pop));
                }
                await _pop.forward(from: 0);
                setState(() {});
              },
            ),
          ] else if (_popped)
            GestureDetector(
              onTap: () {
                audio.play(Sfx.pop);
                setState(() => _tub = (_tub + .25).clamp(0, 1));
                if (_tub >= 1) {
                  audio.play(Sfx.success);
                  widget.onFill('tub_${widget.done.length}');
                  setState(() {
                    _tub = 0;
                    _kernels = 0;
                    _pop.value = 0;
                  });
                }
              },
              child: Column(children: [
                SizedBox(width: 200 * u, height: 240 * u, child: CustomPaint(painter: PopcornTubPainter(_tub))),
                Text('Tap the tub to scoop!', style: context.ts(32, color: Palette.white)),
              ]),
            ),
        ]),
      ]);
    });
  }
}

// ============================================================== GIFT WRAP
/// Pick a paper and a ribbon, then wrap the present.
class GiftWrapGame extends ConsumerStatefulWidget {
  const GiftWrapGame({super.key, required this.count, required this.done, required this.onWrap});
  final int count;
  final Set<String> done;
  final ProgressCallback onWrap;
  @override
  ConsumerState<GiftWrapGame> createState() => _GiftWrapGameState();
}

class _GiftWrapGameState extends ConsumerState<GiftWrapGame> {
  static const _papers = [Palette.tomato, Palette.sky, Palette.green, Palette.purple, Palette.pink, Palette.cheese];
  static const _ribbons = [Palette.sun, Palette.white, Palette.tomato, Palette.deepBlue];
  Color? _paper;
  Color? _ribbon;
  bool _wrapped = false;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final audio = ref.read(audioProvider);
    Widget swatch(Color c, bool selected, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Container(
            width: 80 * u,
            height: 80 * u,
            margin: EdgeInsets.all(6 * u),
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(color: Palette.graphite, width: selected ? 6 * u : 2 * u),
            ),
          ),
        );
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      TweenAnimationBuilder<double>(
        key: ValueKey('${widget.done.length}_$_wrapped'),
        tween: Tween(begin: .8, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.scale(scale: t, child: child),
        child: SizedBox(
          width: 420 * u,
          height: 420 * u,
          child: CustomPaint(painter: GiftBoxPainter(paper: _paper ?? Palette.beige, ribbon: _ribbon, wrapped: _wrapped || _paper != null)),
        ),
      ),
      SizedBox(width: 40 * u),
      SketchPanel(
        color: Palette.white,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Gifts wrapped: ${widget.done.length} of ${widget.count}', style: context.ts(36)),
          SizedBox(height: 8 * u),
          Text('1. Pick the paper', style: context.ts(30)),
          Row(children: [for (final c in _papers) swatch(c, c == _paper, () => setState(() => _paper = c))]),
          Text('2. Pick a ribbon', style: context.ts(30)),
          Row(children: [for (final c in _ribbons) swatch(c, c == _ribbon, () => setState(() => _ribbon = c))]),
          SizedBox(height: 10 * u),
          SketchButton(
            label: 'Wrap it!',
            icon: SketchIconType.gift,
            color: Palette.green,
            enabled: _paper != null && _ribbon != null,
            onTap: () async {
              audio.play(Sfx.sparkle);
              setState(() => _wrapped = true);
              await Future<void>.delayed(const Duration(milliseconds: 700));
              if (!mounted) return;
              widget.onWrap('gift_${widget.done.length}');
              setState(() {
                _wrapped = false;
                _paper = null;
                _ribbon = null;
              });
            },
          ),
        ]),
      ),
    ]);
  }
}

// ========================================================= BAKERY SAMPLES
/// Cut a bakery treat into tasting pieces and hand one to each customer.
class SamplesGame extends ConsumerStatefulWidget {
  const SamplesGame({super.key, required this.products, required this.count, required this.done, required this.onServe});

  /// Bakery products to slice, used in turn.
  final List<String> products;
  final int count;
  final Set<String> done;
  final ProgressCallback onServe;
  @override
  ConsumerState<SamplesGame> createState() => _SamplesGameState();
}

class _SamplesGameState extends ConsumerState<SamplesGame> {
  static const _cutsNeeded = 3;
  static const _corners = [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight];
  int _item = 0;
  int _cuts = 0;

  /// Corner indexes of the pieces still on the tray.
  List<int> _pieces = [];
  bool _yum = false;

  String get _productId => widget.products.isEmpty ? 'bread' : widget.products[_item % widget.products.length];
  bool get _allServed => widget.done.length >= widget.count;

  void _cut() {
    if (_pieces.isNotEmpty || _allServed) return;
    final audio = ref.read(audioProvider);
    audio.play(Sfx.pop);
    audio.bump();
    setState(() => _cuts++);
    if (_cuts >= _cutsNeeded) {
      audio.play(Sfx.sparkle);
      setState(() {
        _pieces = [0, 1, 2, 3];
        _cuts = 0;
      });
    }
  }

  Future<void> _serve(int corner) async {
    if (_allServed || _yum || !_pieces.contains(corner)) return;
    final audio = ref.read(audioProvider);
    audio.play(Sfx.thanks);
    setState(() {
      _pieces = [..._pieces]..remove(corner);
      _yum = true;
      if (_pieces.isEmpty) _item++;
    });
    widget.onServe('sample_${widget.done.length}');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _yum = false);
  }

  Widget _piece(double size, int corner) => SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: ClipRect(
              child: Align(
                alignment: _corners[corner],
                widthFactor: .5,
                heightFactor: .5,
                child: ProductArt(ref.read(gameServicesProvider).catalog[_productId], size: size * 2),
              ),
            ),
          ),
          Positioned(
            left: size * .3,
            top: -size * .35,
            width: size * .5,
            height: size * .6,
            child: const CustomPaint(painter: ToothpickPainter()),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final product = s.catalog[_productId];
    final shoppers = s.customers.shoppers;
    final customer = shoppers[(widget.done.length * 3 + 2) % shoppers.length];
    final pieceSize = 120 * u;

    final String hint;
    if (_allServed) {
      hint = 'Everyone had a taste! Lovely work.';
    } else if (_pieces.isEmpty) {
      hint = 'Tap the ${product.name.toLowerCase()} to cut it (${_cutsNeeded - _cuts} more cuts)';
    } else {
      hint = 'Give a sample to ${customer.name.split(' ').first}!';
    }

    return Column(children: [
      SizedBox(height: 10 * u),
      SketchPanel(
        color: Palette.white,
        padding: EdgeInsets.symmetric(horizontal: 22 * u, vertical: 4 * u),
        child: Text(hint, style: context.ts(36)),
      ),
      Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          // Cutting board with the treat
          Expanded(
            flex: 5,
            child: Center(
              child: GestureDetector(
                onTap: _cut,
                child: SizedBox(
                  width: 560 * u,
                  height: 420 * u,
                  child: Stack(alignment: Alignment.center, children: [
                    const Positioned.fill(child: CustomPaint(painter: CuttingBoardPainter())),
                    if (_pieces.isEmpty && !_allServed)
                      Semantics(
                        button: true,
                        label: 'Cut the ${product.name}',
                        child: SizedBox.square(
                          dimension: 260 * u,
                          child: Stack(children: [
                            Positioned.fill(child: ProductArt(product, size: 260 * u)),
                            Positioned.fill(child: CustomPaint(painter: CutLinesPainter(_cuts))),
                          ]),
                        ),
                      ),
                    if (_cuts == 0 && _pieces.isEmpty && widget.done.isEmpty)
                      Positioned(right: 60 * u, bottom: 40 * u, child: TutorialHand(size: 110 * u)),
                  ]),
                ),
              ),
            ),
          ),
          // Tray of pieces
          Expanded(
            flex: 3,
            child: Center(
              child: SketchPanel(
                color: Palette.cream,
                padding: EdgeInsets.all(24 * u),
                child: SizedBox(
                  width: pieceSize * 2.4,
                  height: pieceSize * 2.6,
                  child: Wrap(spacing: pieceSize * .3, runSpacing: pieceSize * .5, children: [
                    for (final corner in _pieces)
                      Draggable<int>(
                        data: corner,
                        feedback: _piece(pieceSize * 1.1, corner),
                        childWhenDragging: SizedBox.square(dimension: pieceSize),
                        child: GestureDetector(
                          onTap: () => _serve(corner),
                          child: Semantics(button: true, label: 'Sample piece', child: _piece(pieceSize, corner)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
          // Customer waiting for a taste
          Expanded(
            flex: 3,
            child: DragTarget<int>(
              onAcceptWithDetails: (d) => _serve(d.data),
              builder: (_, cand, _) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                SpeechBubble(
                  child: Text(_yum ? 'Yum! Thank you!' : 'Ooh, can I try a little piece?', style: context.ts(30)),
                ),
                AnimatedScale(
                  scale: cand.isNotEmpty ? 1.06 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: CustomerAvatar(
                    key: ValueKey(customer.customerId),
                    characterId: customer.characterId,
                    variant: customer.variant,
                    pose: _yum ? CustomerPose.happy : CustomerPose.waiting,
                    height: 360 * u,
                  ),
                ),
                SketchPanel(
                  color: Palette.white,
                  padding: EdgeInsets.symmetric(horizontal: 16 * u, vertical: 2 * u),
                  child: Text('Tasted: ${widget.done.length} of ${widget.count}', style: context.ts(30)),
                ),
                SizedBox(height: 130 * u),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }
}

// =========================================================== FLOWER STALL
/// Build the bouquet each customer asks for, then wrap it.
class FlowerStallGame extends ConsumerStatefulWidget {
  const FlowerStallGame({super.key, required this.count, required this.done, required this.onSell});
  final int count;
  final Set<String> done;
  final ProgressCallback onSell;
  @override
  ConsumerState<FlowerStallGame> createState() => _FlowerStallGameState();
}

class _FlowerStallGameState extends ConsumerState<FlowerStallGame> {
  List<FlowerColor> _bouquet = [];
  bool _wrapped = false;
  final _wiggle = <FlowerColor, int>{};

  bool get _allSold => widget.done.length >= widget.count;

  void _pick(FlowerColor c, BouquetRequest req, String name) {
    if (_wrapped || _allSold) return;
    final audio = ref.read(audioProvider);
    final (next, outcome) = FlowerStallService.add(req, _bouquet, c);
    switch (outcome) {
      case FlowerOutcome.added:
        audio.play(Sfx.pickup);
        setState(() => _bouquet = next);
      case FlowerOutcome.complete:
        audio.play(Sfx.sparkle);
        setState(() => _bouquet = next);
      case FlowerOutcome.notWanted:
        audio.play(Sfx.oops);
        setState(() => _wiggle[c] = (_wiggle[c] ?? 0) + 1);
        GentleHint.show(context, '$name would like ${req.describe()} flowers.', ref: ref);
      case FlowerOutcome.enough:
        audio.play(Sfx.oops);
        setState(() => _wiggle[c] = (_wiggle[c] ?? 0) + 1);
        GentleHint.show(context, 'That\'s enough ${c.label} ones!', ref: ref);
    }
  }

  Future<void> _wrapAndGive() async {
    final audio = ref.read(audioProvider);
    audio.play(Sfx.bag);
    setState(() => _wrapped = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    audio.play(Sfx.thanks);
    widget.onSell('bouquet_${widget.done.length}');
    setState(() {
      _wrapped = false;
      _bouquet = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final junior = ref.watch(gameControllerProvider.select((g) => g.progress.isJunior));
    final req = FlowerStallService.requestFor(widget.done.length, junior: junior);
    final shoppers = s.customers.shoppers;
    final customer = shoppers[(widget.done.length * 3 + 1) % shoppers.length];
    final name = customer.name.split(' ').first;
    final ready = FlowerStallService.matches(req, _bouquet);

    return Column(children: [
      Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          // Customer and their picture request
          Expanded(
            flex: 4,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (!_allSold)
                SpeechBubble(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('A bouquet with these, please!', style: context.ts(30)),
                    SizedBox(height: 6 * u),
                    Wrap(spacing: 14 * u, children: [
                      for (final e in req.wanted.entries)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          for (var i = 0; i < e.value; i++)
                            Opacity(
                              opacity: i < FlowerStallService.countOf(_bouquet, e.key) ? .35 : 1,
                              child: SizedBox.square(
                                dimension: 56 * u,
                                child: CustomPaint(painter: FlowerHeadPainter(e.key.color)),
                              ),
                            ),
                        ]),
                    ]),
                  ]),
                )
              else
                SpeechBubble(child: Text('What beautiful flowers!', style: context.ts(30))),
              CustomerAvatar(
                key: ValueKey(customer.customerId),
                characterId: customer.characterId,
                variant: customer.variant,
                pose: _wrapped || _allSold ? CustomerPose.thankful : CustomerPose.waiting,
                height: 340 * u,
              ),
            ]),
          ),
          // The bouquet being built
          Expanded(
            flex: 3,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              TweenAnimationBuilder<double>(
                key: ValueKey('${widget.done.length}_$_wrapped'),
                tween: Tween(begin: .85, end: 1),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (_, t, child) => Transform.scale(scale: t, child: child),
                child: SizedBox(
                  width: 300 * u,
                  height: 400 * u,
                  child: CustomPaint(
                    painter: BouquetPainter([for (final c in _bouquet) c.color], wrapped: _wrapped),
                  ),
                ),
              ),
              SizedBox(height: 8 * u),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                RoundSketchButton(SketchIconType.minus, size: .7, semantic: 'Take a flower out', onTap: () {
                  if (_bouquet.isNotEmpty && !_wrapped) setState(() => _bouquet = [..._bouquet]..removeLast());
                }),
                SizedBox(width: 12 * u),
                SketchButton(
                  label: 'Wrap & give',
                  icon: SketchIconType.flower,
                  color: Palette.green,
                  size: .85,
                  enabled: ready && !_wrapped && !_allSold,
                  onTap: _wrapAndGive,
                ),
              ]),
            ]),
          ),
          Expanded(
            flex: 2,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SketchPanel(
                color: Palette.white,
                padding: EdgeInsets.symmetric(horizontal: 16 * u, vertical: 4 * u),
                child: Text('Bouquets: ${widget.done.length} of ${widget.count}', textAlign: TextAlign.center,
                    style: context.ts(32)),
              ),
            ]),
          ),
        ]),
      ),
      // Buckets of flowers
      Padding(
        padding: EdgeInsets.fromLTRB(20 * u, 10 * u, 20 * u, 14 * u),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final c in FlowerColor.values)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12 * u),
              child: Semantics(
                button: true,
                label: '${c.label} flowers',
                child: GestureDetector(
                  onTap: () => _pick(c, req, name),
                  child: Wiggle(
                    trigger: _wiggle[c] ?? 0,
                    child: SizedBox(
                      width: 150 * u,
                      height: 195 * u,
                      child: CustomPaint(painter: FlowerBucketPainter(c.color)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

// =============================================================== DECORATE
/// Pick a free decoration for the shop.
class DecorateGame extends ConsumerWidget {
  const DecorateGame({super.key, required this.onChoose, this.chosen});
  final ValueChanged<String> onChoose;
  final String? chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final owned = ref.watch(gameControllerProvider.select((g) => g.progress.decorationItems));
    final choices = storeDecorations.where((d) => !owned.contains(d.id) || d.id == chosen).toList();
    final list = choices.isEmpty ? storeDecorations : choices;
    return Column(children: [
      SizedBox(height: 10 * u),
      Text(chosen == null ? 'Choose a present for your shop!' : 'Lovely! Your shop looks so pretty.', style: context.ts(42, color: Palette.white)),
      Expanded(
        child: GridView.count(
          padding: EdgeInsets.all(24 * u),
          crossAxisCount: 5,
          mainAxisSpacing: 16 * u,
          crossAxisSpacing: 16 * u,
          children: [
            for (final d in list)
              GestureDetector(
                onTap: chosen == null ? () => onChoose(d.id) : null,
                child: SketchPanel(
                  color: d.id == chosen ? Palette.sun : Palette.white,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    DecorationIcon(id: d.id, color: d.color, size: 120 * u),
                    Text(d.name, textAlign: TextAlign.center, style: context.ts(26, height: 1)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

/// Small illustration for a decoration / upgrade item.
class DecorationIcon extends StatelessWidget {
  const DecorationIcon({super.key, required this.id, required this.color, this.size = 100});
  final String id;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _DecoIconPainter(id, color)));
}

class _DecoIconPainter extends CustomPainter {
  _DecoIconPainter(this.id, this.color);
  final String id;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 100, s.height / 100);
    switch (id) {
      case 'flowers':
        Deco.flowerPot(c, const Offset(50, 92), 80);
      case 'balloons':
        Deco.balloonBunch(c, const Offset(50, 95), 90);
      case 'bunting':
        Deco.bunting(c, const Offset(4, 30), const Offset(96, 30), 20);
      case 'window_stars':
        Deco.windowStar(c, const Offset(50, 50), 30);
      case 'seasonal':
        Deco.seasonal(c, const Offset(50, 92), 80);
      default:
        // Swatch tile for floors / paint / mats.
        final paint = Paint()..color = color;
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 24, 72, 56), const Radius.circular(10)), paint);
        final line = Paint()
          ..color = Palette.graphite
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 24, 72, 56), const Radius.circular(10)), line);
        if (id == 'floor_checker') {
          for (var i = 0; i < 4; i++) {
            for (var j = 0; j < 3; j++) {
              if ((i + j).isOdd) c.drawRect(Rect.fromLTWH(14 + i * 18, 24 + j * 18.6, 18, 18.6), Paint()..color = Palette.cream);
            }
          }
        }
        if (id == 'floor_wood') {
          for (var j = 1; j < 4; j++) {
            c.drawLine(Offset(14, 24 + j * 14), Offset(86, 24 + j * 14), line..strokeWidth = 1.5);
          }
        }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_DecoIconPainter old) => old.id != id || old.color != color;
}
