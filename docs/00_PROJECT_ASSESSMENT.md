# Stage 0 – Initial Project Assessment

| Item | Finding |
|---|---|
| Flutter | 3.41.6 (Dart 3.11.4) |
| Template | Stock `flutter create` counter app (`lib/main.dart`, `test/widget_test.dart`) |
| Dependencies | `cupertino_icons` only |
| Architecture / state / navigation | None (single StatefulWidget) |
| Assets | None |
| Persistence | None |
| Android | Kotlin template, `com.the_lazy_bear_club.my_supermarket`, minSdk = flutter default |
| iOS | Swift template with SceneDelegate, portrait + landscape enabled |

**Conclusion:** no working game code to keep. The template counter app is replaced.
Platform folders are kept and changed only for landscape lock, app label and audio.

## Decisions
* **State:** `flutter_riverpod` 2.6 (`Notifier` API), with fine-grained `select` providers.
* **Navigation:** `go_router`.
* **Persistence:** `hive_ce` (a maintained fork of Hive). It stores one versioned JSON save document, so no code generation is needed.
* **Audio:** `audioplayers`, using original WAV effects synthesised by `tools/generate_audio.py`.
* **Narration:** `flutter_tts` (offline system voices, optional, off by default for SFX-only).
* **Art:** procedural hand-drawn artwork via `CustomPainter` (see ASSET_BIBLE.md), so every
  product, character and prop shares one sketch + watercolour renderer.
* **Font:** Patrick Hand (SIL OFL 1.1, bundled in `assets/fonts`).
