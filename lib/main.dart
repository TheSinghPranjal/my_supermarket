import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'app/app.dart';
import 'core/audio/audio_manager.dart';
import 'core/storage/save_game_manager.dart';
import 'features/game/application/game_controller.dart';
import 'features/game/application/game_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final services = GameServices.standard();
  if (kDebugMode) {
    final issues = [
      ...services.catalog.validate(),
      ...services.missionValidator.validateAll(services.missions.missions),
    ];
    assert(issues.isEmpty, 'Content validation failed:\n${issues.join('\n')}');
  }

  await Hive.initFlutter();
  final store = await HiveSaveStore.open();
  final audio = AudioManager.real();
  await audio.init();

  runApp(ProviderScope(
    overrides: [
      gameServicesProvider.overrideWithValue(services),
      saveGameManagerProvider.overrideWithValue(SaveGameManager(store, services)),
      audioProvider.overrideWithValue(audio),
    ],
    child: const MySupermarketApp(),
  ));
}
