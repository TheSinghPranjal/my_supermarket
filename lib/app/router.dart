import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/decoration/presentation/store_manager_screen.dart';
import '../features/delivery/presentation/warehouse_screen.dart';
import '../features/game/presentation/run_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/minigames/presentation/free_minigame_screen.dart';
import '../features/missions/presentation/mission_select_screen.dart';
import '../features/progression/presentation/album_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/shopping/presentation/free_play_screen.dart';
import '../features/supermarket_map/presentation/store_map_screen.dart';

CustomTransitionPage<void> _fade(Widget child, GoRouterState s) => CustomTransitionPage(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 380),
      transitionsBuilder: (_, a, _, c) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(scale: Tween(begin: .98, end: 1.0).animate(a), child: c),
      ),
    );

GoRouter buildRouter({String initialLocation = '/'}) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(path: '/', pageBuilder: (_, s) => _fade(const HomeScreen(), s)),
        GoRoute(path: '/map', pageBuilder: (_, s) => _fade(const StoreMapScreen(), s)),
        GoRoute(path: '/missions', pageBuilder: (_, s) => _fade(const MissionSelectScreen(), s)),
        GoRoute(path: '/play', pageBuilder: (_, s) => _fade(const RunScreen(), s)),
        GoRoute(path: '/store', pageBuilder: (_, s) => _fade(const StoreManagerScreen(), s)),
        GoRoute(path: '/album', pageBuilder: (_, s) => _fade(const AlbumScreen(), s)),
        GoRoute(path: '/settings', pageBuilder: (_, s) => _fade(const SettingsScreen(), s)),
        GoRoute(path: '/free', pageBuilder: (_, s) => _fade(const FreePlayScreen(), s)),
        GoRoute(path: '/warehouse', pageBuilder: (_, s) => _fade(const WarehouseScreen(), s)),
        GoRoute(
            path: '/minigame/:kind',
            pageBuilder: (_, s) => _fade(FreeMiniGameScreen(kind: s.pathParameters['kind']!), s)),
      ],
    );
