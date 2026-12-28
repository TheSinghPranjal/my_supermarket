import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/audio/audio_manager.dart';
import '../features/game/application/game_controller.dart';
import 'router.dart';
import 'theme.dart';

class MySupermarketApp extends ConsumerStatefulWidget {
  const MySupermarketApp({super.key, this.router});
  final GoRouter? router;

  @override
  ConsumerState<MySupermarketApp> createState() => _MySupermarketAppState();
}

class _MySupermarketAppState extends ConsumerState<MySupermarketApp> {
  late final GoRouter _router = widget.router ?? buildRouter();
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    final audio = ref.read(audioProvider);
    audio.apply(ref.read(gameControllerProvider).progress.settings);
    _life = AppLifecycleListener(
      onPause: () {
        ref.read(gameControllerProvider.notifier).flushSave();
        audio.pauseAll();
      },
      onDetach: () => ref.read(gameControllerProvider.notifier).flushSave(),
      onResume: audio.resume,
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider.select((s) => s.progress.settings),
        (_, next) => ref.read(audioProvider).apply(next));
    return MaterialApp.router(
      title: 'My Supermarket',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: _router,
    );
  }
}
