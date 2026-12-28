import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../progression/domain/store_progress.dart';

/// Grown-ups' settings. Reached only through the parent gate.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final p = ref.watch(gameControllerProvider.select((g) => g.progress));
    final c = ref.read(gameControllerProvider.notifier);
    final st = p.settings;
    void set(GameSettings n) => c.updateSettings(n);

    Widget toggle(String label, SketchIconType icon, bool value, ValueChanged<bool> on) => Padding(
          padding: EdgeInsets.symmetric(vertical: 4 * u),
          child: Row(children: [
            SketchIcon(icon, size: 48 * u),
            SizedBox(width: 12 * u),
            Expanded(child: Text(label, style: context.ts(34))),
            Transform.scale(
              scale: 1.4 * u.clamp(.7, 1.2),
              child: Switch(value: value, onChanged: on, activeTrackColor: Palette.green),
            ),
          ]),
        );

    return SceneScaffold(
      background: const PaperPainter(tint: Palette.beige, key: 'settings'),
      title: 'Grown-ups',
      showWallet: false,
      onHome: () => context.go('/'),
      child: ListView(padding: EdgeInsets.symmetric(horizontal: 80 * u, vertical: 20 * u), children: [
        SketchPanel(
          color: Palette.white,
          child: Column(children: [
            Text('Sound', style: context.ts(42)),
            toggle('Music', SketchIconType.music, st.music, (v) => set(st.copyWith(music: v))),
            toggle('Sound effects', SketchIconType.speaker, st.sfx, (v) => set(st.copyWith(sfx: v))),
            toggle('Read-aloud voice', SketchIconType.voice, st.voice, (v) => set(st.copyWith(voice: v))),
            toggle('Mute everything', SketchIconType.mute, st.masterMute, (v) => set(st.copyWith(masterMute: v))),
            toggle('Vibration', SketchIconType.vibrate, st.haptics, (v) => set(st.copyWith(haptics: v))),
          ]),
        ),
        SizedBox(height: 16 * u),
        SketchPanel(
          color: Palette.white,
          child: Column(children: [
            Text('Play style', style: context.ts(42)),
            SizedBox(height: 6 * u),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SketchButton(
                label: 'Junior (3-5)',
                size: .8,
                color: p.ageMode == AgeMode.junior ? Palette.cheese : Palette.beige,
                onTap: () => c.setAgeMode(AgeMode.junior),
              ),
              SizedBox(width: 16 * u),
              SketchButton(
                label: 'Explorer (6-8)',
                size: .8,
                color: p.ageMode == AgeMode.explorer ? Palette.cheese : Palette.beige,
                onTap: () => c.setAgeMode(AgeMode.explorer),
              ),
            ]),
            SizedBox(height: 6 * u),
            Text(
              p.ageMode == AgeMode.junior
                  ? 'Short picture lists, glowing hints, no numbers needed.'
                  : 'Longer lists, prices, weights, change and careful packing.',
              style: context.ts(28, color: Palette.wood),
            ),
            toggle('Helper buttons (auto-scan, pay for me)', SketchIconType.help, st.autoCheckoutHelper,
                (v) => set(st.copyWith(autoCheckoutHelper: v))),
          ]),
        ),
        SizedBox(height: 16 * u),
        SketchPanel(
          color: Palette.white,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('About & privacy', style: context.ts(42)),
            Text(
              '• Happy Coins are pretend money. There are no real payments, purchases, cards or bank details.\n'
              '• No ads, no chat, no accounts, no location, no internet needed.\n'
              '• Progress is saved only on this device.\n'
              '• Font: Patrick Hand (SIL Open Font License). All artwork and sounds are original.',
              style: context.ts(28),
            ),
          ]),
        ),
        SizedBox(height: 16 * u),
        Center(
          child: SketchButton(
            label: 'Start over',
            icon: SketchIconType.refresh,
            color: Palette.tomato,
            size: .8,
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: Palette.cream,
                  title: Text('Start over?', style: ctx.ts(44)),
                  content: Text('This wipes all coins, stars, stickers and levels on this device.', style: ctx.ts(30)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Keep playing', style: ctx.ts(30))),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Start over', style: ctx.ts(30, color: Palette.tomato))),
                  ],
                ),
              );
              if (ok == true) {
                await c.resetGame();
                if (context.mounted) context.go('/');
              }
            },
          ),
        ),
      ]),
    );
  }
}
