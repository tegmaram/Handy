# Handy Minimal (fork)

A small, opinionated fork of [Handy](https://github.com/cjpais/Handy) tuned for
fast, low-friction dictation (German/English mixed speech, coding agents like
OpenCode, always-ready tray app).

## What this fork changes

- **Minimal by default**
  - Default overlay is the compact one-row `minimal` pill (waveform while
    recording, status while transcribing) instead of the expanded Live panel.
  - Starts hidden in the tray and registers autostart on first run, so it is
    already listening when you are.
- **Better / stronger defaults**
  - Audio feedback (soft start/stop cue) is on by default.
  - History keeps 25 entries instead of 5.
  - Language defaults to `auto` (multilingual model picks the language per
    utterance, which is what mixed DE/EN dictation needs).
  - VAD stays on by default so silence is trimmed before transcription.
- **Build fix**
  - Adds a local `postcss.config.js` so Vite/Tailwind never picks up a stray
    `postcss.config.js` from a parent directory (this broke `bun run build`).

## Recommended setup (Windows, DE/EN)

The setup script applies the tuned profile to an existing Handy install,
downloads the recommended multilingual model into Handy's model folder and
verifies its SHA-256:

```powershell
pwsh -File scripts/setup-windows-de.ps1
```

Default model: **Cohere Transcribe 2 (`Q8_0`)**, the best-rated German/multi-
lingual pick in Handy's own catalog. Pass `-ModelId cohere-transcribe-2.0-nano`
for the fast/light variant or `-ModelId whisper-large-v3-turbo` for Whisper's
code-switching strength.

The script backs up `%APPDATA%\com.pais.handy\settings_store.json` (`.bak`)
before touching it. It sets:

| Setting | Value |
| --- | --- |
| `selected_model` | chosen catalog model (default `cohere-transcribe-2.0`) |
| `selected_language` | `auto` |
| `spoken_languages` | `de`, `en` (the languages you actually speak) |
| `vad_enabled` | `true` |
| `overlay_style` | `minimal` |
| `audio_feedback` | `true` |
| `start_hidden` | `true` |
| `autostart_enabled` | `true` |
| `history_limit` | `25` |
| `log_level` | `info` |

## Build from source

See [BUILD.md](BUILD.md). On Windows with Rust, Visual Studio C++ tools, CMake,
Vulkan SDK and Bun installed:

```powershell
bun install
bun run tauri build --no-bundle
```
