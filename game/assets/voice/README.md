# Neural Voices (Piper TTS)

ONE MORE DAY's narrator and NPC dialogue are spoken by **Piper** — an offline neural
text-to-speech engine (VITS models) that produces natural, human-like voices.
Synthesis runs on a worker thread at runtime; every spoken line is cached in
`user://voice_cache/` so repeated lines play instantly.

## What's here

| Path | Contents |
|---|---|
| `tools/piper/` | Piper engine binary (`piper.exe` + DLLs) |
| `tools/say.bat` | Tiny launcher: Piper reads text from stdin, so the bat redirects a text file in |
| `models/` | Voice models (`.onnx` + `.onnx.json` config pairs) |

## The cast

| Character | Voice model | Notes |
|---|---|---|
| Narrator | `en_US-lessac-high` | Deep documentary male |
| Sam | `en_US-ryan-high` | Warm, friendly male |
| Maya, Cafe Owner, Barista, Alex, Leo, Priya, Elena, Marcus, Clara, Devon, Victor, Nadia, Arthur, Laptop, Bed | `en_US-libritts-high` | 904-speaker pool — each character is a distinct reader ID, tuned with its own speed (`length_scale`) |

The medium-quality voices (joe/amy/alba/alan) are intentionally **not** used: the
stock Piper build's phonemizer rejects their diphthong phonemes ("aɪ" is not a single
codepoint). The three high voices above synthesize cleanly.

## Re-downloading

The binaries/models are git-ignored (~400 MB). Restore them any time with:

```powershell
powershell -ExecutionPolicy Bypass -File .\assets\voice\download_voices.ps1
```

Sources (all open licenses — Piper is MIT, voices are from the rhasspy/piper-voices
collection trained on public-domain LibriTTS/LJSpeech-style corpora):
- Engine: https://github.com/rhasspy/piper/releases (2023.11.14-2, piper_windows_amd64.zip)
- Voices: https://huggingface.co/rhasspy/piper-voices

## Exported builds

`OS.execute` cannot run binaries packed inside the Godot PCK. For exported builds,
copy this whole `assets/voice/` folder **next to the game executable**
(`<exe_dir>/assets/voice/...`) — `audio_manager.gd` probes that location automatically
and falls back to the OS text-to-speech engine if Piper is absent.

## Validation

`tests/test_voice.gd` (windowed run) speaks Narrator/Sam/Maya lines through the real
pipeline and asserts cache WAVs are produced.
