import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/scene.dart';
import '../../game/application/game_controller.dart';

/// Crayon artwork cut by tools/build_home_art.py. Rects are in pixels of the
/// original picture (assets/source/home_screen.png).
enum _HomeArt {
  play(Rect.fromLTRB(270, 556, 567, 709)),
  free(Rect.fromLTRB(568, 556, 893, 709)),
  map(Rect.fromLTRB(894, 556, 1218, 709)),
  store(Rect.fromLTRB(1219, 556, 1523, 709)),
  progress(Rect.fromLTRB(666, 709, 1121, 851)),
  gear(Rect.fromLTRB(1641, 25, 1765, 145)),
  // Not in the picture: sits on the empty pavement left of Progress.
  resume(Rect.fromLTRB(318, 715, 577, 848), 'continue');

  const _HomeArt(this.rect, [this._file]);
  final Rect rect;
  final String? _file;
  String get asset => 'assets/images/home/${_file ?? name}.webp';
}

const _sceneAsset = 'assets/images/home/scene.webp';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  /// Decodes all home art up front so it appears in one go.
  static Future<void> precache(BuildContext context) => Future.wait([
        precacheImage(const AssetImage(_sceneAsset), context),
        for (final a in _HomeArt.values) precacheImage(AssetImage(a.asset), context),
      ]);

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(audioProvider).play(Sfx.bell);
      ref.read(audioProvider).say('Welcome to My Supermarket!');
    });
  }

  @override
  Widget build(BuildContext context) {
    final (coins, stars) = ref.watch(gameControllerProvider.select((s) => (s.progress.coins, s.progress.stars)));
    final hasRun = ref.watch(gameControllerProvider.select((s) => s.run != null));

    return Scaffold(
      backgroundColor: const Color(0xFF4DC3FA),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(13, 16, 1782, 839), above: 420, below: 77);

        Widget button(_HomeArt art, String label, VoidCallback onTap, {Sfx sound = Sfx.pop, String? text}) =>
            Positioned.fromRect(
              rect: f.rect(art.rect),
              child: PictureButton(asset: art.asset, label: label, onTap: onTap, sound: sound, text: text),
            );

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(
            rect: f.scene,
            child: Semantics(
              image: true,
              label: 'My Supermarket, Little Shop Manager. Hi, I\'m Pip! Run the shop with me!',
              child: Image.asset(_sceneAsset,
                  fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
            ),
          ),
          _count(f, coins, 'coins', const Rect.fromLTRB(1383, 47, 1451, 103)),
          _count(f, stars, 'stars', const Rect.fromLTRB(1556, 47, 1621, 103)),
          button(_HomeArt.gear, 'Settings for grown-ups', () async {
            if (await showParentGate(context) && context.mounted) context.push('/settings');
          }),
          button(_HomeArt.play, 'Play', () => context.push('/missions'), sound: Sfx.bell),
          button(_HomeArt.free, 'Free Shopping', () => context.push('/free')),
          button(_HomeArt.map, 'Store Map', () => context.push('/map')),
          button(_HomeArt.store, 'My Store', () => context.push('/store')),
          button(_HomeArt.progress, 'Progress', () => context.push('/album')),
          if (hasRun) button(_HomeArt.resume, 'Continue', () => context.push('/play'), text: 'Continue'),
        ]);
      }),
    );
  }

  Widget _count(PictureFit f, int value, String what, Rect rect) => Positioned.fromRect(
        rect: f.rect(rect),
        child: Semantics(
          label: '$value $what',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText('$value', size: 50 * f.sy, fill: pictureInk, outline: pictureInk, stroke: 2.5 * f.sy),
          ),
        ),
      );
}
