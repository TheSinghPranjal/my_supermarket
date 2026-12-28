import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/sketch/palette.dart';
import '../../core/sketch/sketch.dart';
import '../../features/game/application/game_controller.dart';
import '../../features/products/domain/entities/product_definition.dart';
import '../../features/products/presentation/product_art.dart';
import 'sketch_icons.dart';
import 'sketch_ui.dart';

/// Full-screen illustrated scene with a top bar.
class SceneScaffold extends ConsumerWidget {
  const SceneScaffold({
    super.key,
    required this.background,
    required this.child,
    this.title,
    this.onBack,
    this.onHome,
    this.showWallet = true,
    this.actions = const [],
  });

  final CustomPainter background;
  final Widget child;
  final String? title;
  final VoidCallback? onBack;
  final VoidCallback? onHome;
  final bool showWallet;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final coins = ref.watch(gameControllerProvider.select((s) => s.progress.coins));
    final stars = ref.watch(gameControllerProvider.select((s) => s.progress.stars));
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: background))),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20 * u, 12 * u, 20 * u, 0),
              child: Row(children: [
                if (onHome != null) RoundSketchButton(SketchIconType.home, onTap: onHome, size: .8, semantic: 'Home'),
                if (onBack != null) ...[
                  SizedBox(width: 12 * u),
                  RoundSketchButton(SketchIconType.back, onTap: onBack, size: .8, semantic: 'Back'),
                ],
                SizedBox(width: 20 * u),
                if (title != null)
                  Flexible(
                    child: SketchPanel(
                      padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 8 * u),
                      child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.ts(48)),
                    ),
                  ),
                const Spacer(),
                ...actions,
                if (showWallet) ...[SizedBox(width: 12 * u), WalletChips(coins: coins, stars: stars)],
              ]),
            ),
            Expanded(child: child),
          ]),
        ),
      ]),
    );
  }
}

/// Animates a product flying along an arc between two global points
/// (shelf → trolley, belt → bag…).
class FlyingProduct {
  static void fly(BuildContext context, ProductDefinition product, Offset from, Offset to,
      {double size = 90, VoidCallback? onLand, Widget? picture}) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) {
      onLand?.call();
      return;
    }
    late OverlayEntry e;
    e = OverlayEntry(
      builder: (_) => _Flight(
        product: product,
        from: from,
        to: to,
        size: size,
        picture: picture,
        onDone: () {
          if (e.mounted) e.remove();
          onLand?.call();
        },
      ),
    );
    overlay.insert(e);
  }

  static Offset centerOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return Offset.zero;
    return box.localToGlobal(box.size.center(Offset.zero));
  }
}

class _Flight extends StatefulWidget {
  const _Flight({required this.product, required this.from, required this.to, required this.size, required this.onDone, this.picture});
  final ProductDefinition product;
  final Widget? picture;
  final Offset from, to;
  final double size;
  final VoidCallback onDone;
  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 560))..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
          animation: _c,
          builder: (_, child) {
            final t = Curves.easeInOut.transform(_c.value);
            final lift = math.sin(t * math.pi) * 140;
            final p = Offset.lerp(widget.from, widget.to, t)! - Offset(0, lift);
            final scale = 1.15 - .45 * t;
            return Positioned(
              left: p.dx - widget.size / 2,
              top: p.dy - widget.size / 2,
              child: IgnorePointer(
                child: Transform.scale(scale: scale, child: Transform.rotate(angle: t * .5, child: child)),
              ),
            );
          },
          child: widget.picture ?? ProductArt(widget.product, size: widget.size),
        );
}

/// Parent gate: an adult reads a number written in words and taps it.
Future<bool> showParentGate(BuildContext context) async {
  final r = math.Random();
  const words = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine'];
  final digits = List.generate(3, (_) => r.nextInt(9) + 1);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _ParentGate(words: [for (final d in digits) words[d]], digits: digits),
  );
  return ok ?? false;
}

class _ParentGate extends StatefulWidget {
  const _ParentGate({required this.words, required this.digits});
  final List<String> words;
  final List<int> digits;
  @override
  State<_ParentGate> createState() => _ParentGateState();
}

class _ParentGateState extends State<_ParentGate> {
  final _entered = <int>[];

  void _tap(int d) {
    setState(() => _entered.add(d));
    if (_entered.length == widget.digits.length) {
      final ok = List.generate(widget.digits.length, (i) => _entered[i] == widget.digits[i]).every((e) => e);
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        setState(_entered.clear);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: SketchPanel(
        padding: EdgeInsets.all(30 * u),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Grown-ups only', style: context.ts(56)),
          SizedBox(height: 8 * u),
          Text('Tap the numbers: ${widget.words.join(' · ')}', style: context.ts(40)),
          SizedBox(height: 10 * u),
          Text(List.generate(widget.digits.length, (i) => i < _entered.length ? '●' : '○').join(' '),
              style: context.ts(40, color: Palette.darkGreen)),
          SizedBox(height: 16 * u),
          Wrap(spacing: 12 * u, runSpacing: 12 * u, children: [
            for (var d = 1; d <= 9; d++)
              SketchButton(label: '$d', onTap: () => _tap(d), size: .8, color: Palette.sky, semantic: 'digit $d'),
          ]),
          SizedBox(height: 16 * u),
          SketchButton(icon: SketchIconType.close, label: 'Cancel', onTap: () => Navigator.of(context).pop(false), size: .7),
        ]),
      ),
    );
  }
}

/// Simple sketchy circle badge holding product art (department icons).
class ProductBadge extends StatelessWidget {
  const ProductBadge({super.key, required this.product, this.size = 120, this.color = Palette.cream, this.locked = false});
  final ProductDefinition product;
  final double size;
  final Color color;
  final bool locked;
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size.square(size), painter: _CirclePainter(locked ? Palette.beige : color)),
          Opacity(opacity: locked ? .35 : 1, child: ProductArt(product, size: size * .72)),
          if (locked) SketchIcon(SketchIconType.lock, size: size * .45),
        ]),
      );
}

class _CirclePainter extends CustomPainter {
  _CirclePainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Sketch.circle(s.width / 2, s.height / 2, s.width / 2 - 3);
    Sketch.watercolor(c, p, color, seed: color.toARGB32(), highlight: false);
    Sketch.outline(c, p, seed: 2, width: 2.2);
  }

  @override
  bool shouldRepaint(_CirclePainter old) => old.color != color;
}
