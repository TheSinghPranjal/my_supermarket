import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import 'minigames.dart';

/// A mini-game played outside missions, just for fun (no rewards, no limits).
class FreeMiniGameScreen extends ConsumerStatefulWidget {
  const FreeMiniGameScreen({super.key, required this.kind});
  final String kind;
  @override
  ConsumerState<FreeMiniGameScreen> createState() => _FreeMiniGameScreenState();
}

class _FreeMiniGameScreenState extends ConsumerState<FreeMiniGameScreen> {
  final _done = <String>{};
  int _round = 0;
  late List<String> _sortProducts = _pickSort();

  int get _target => switch (widget.kind) {
        'sort' => _sortProducts.length,
        'clean' || 'samples' => 4,
        _ => 3,
      };

  List<String> _pickSort() {
    final s = ref.read(gameServicesProvider);
    final open = ref.read(gameControllerProvider).progress.unlockedDepartments;
    final pool = s.catalog.products.where((p) => open.contains(s.departments.forProduct(p).departmentId)).toList()
      ..shuffle(math.Random(_round + 11));
    return pool.take(6).map((p) => p.productId).toList();
  }

  void _progress(String id) {
    setState(() => _done.add(id));
    if (_done.length >= _target) {
      ref.read(audioProvider).play(Sfx.success);
      GentleHint.show(context, 'Brilliant! All done!', color: Palette.mint, ref: ref);
    }
  }

  void _again() => setState(() {
        _round++;
        _done.clear();
        _sortProducts = _pickSort();
      });

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final (title, tint) = switch (widget.kind) {
      'sort' => ('Sorting Station', Palette.sky),
      'clean' => ('Clean-up Time', Palette.mint),
      'claw' => ('Toy Claw', Palette.purple),
      'popcorn' => ('Popcorn Stand', Palette.tomato),
      'samples' => ('Bakery Samples', Palette.cheese),
      'flowers' => ('Flower Stall', Palette.mint),
      _ => ('Gift Wrapping', Palette.pink),
    };
    final Widget game = switch (widget.kind) {
      'sort' => SortGame(
          products: _sortProducts,
          done: _done,
          onSort: (p, d) {
            final ok = s.departments.forProduct(s.catalog[p]).departmentId == d;
            if (ok) _progress(p);
            return ok;
          },
        ),
      'clean' => CleanGame(key: ValueKey(_round), count: _target, done: _done, onClean: _progress),
      'claw' => ClawGame(key: ValueKey(_round), count: _target, done: _done, onWin: _progress),
      'popcorn' => PopcornGame(key: ValueKey(_round), count: _target, done: _done, onFill: _progress),
      'samples' => SamplesGame(
          key: ValueKey(_round),
          products: [for (final p in s.catalog.byCategory(ProductCategory.bakery)) p.productId],
          count: _target,
          done: _done,
          onServe: _progress,
        ),
      'flowers' => FlowerStallGame(key: ValueKey(_round), count: _target, done: _done, onSell: _progress),
      _ => GiftWrapGame(key: ValueKey(_round), count: _target, done: _done, onWrap: _progress),
    };
    return SceneScaffold(
      background: AisleBackgroundPainter(tint, s.progression.lookFor(progress)),
      title: title,
      onHome: () => context.go('/'),
      onBack: () => context.canPop() ? context.pop() : context.go('/free'),
      child: Stack(children: [
        Positioned.fill(child: game),
        if (_done.length >= _target)
          Positioned(
            right: 24 * u,
            bottom: 20 * u,
            child: SketchButton(label: 'Play again', icon: SketchIconType.refresh, color: Palette.green, onTap: _again),
          ),
      ]),
    );
  }
}
