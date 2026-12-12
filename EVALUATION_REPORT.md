# ONE MORE DAY — Evaluation & Suggested Changes Report

**Date:** 2026-12-12 · **Evaluator:** ZCode (automated code + runtime audit) · **Build evaluated:** `1b4c922` (+ APK)
**Scores are out of 10. Every finding cites evidence from the repo/tests.**

---

## 1. Executive Summary

| Area | Score | One-line verdict |
|---|---|---|
| Game design & story | **8.0** | Complete 2-level arc with visible progression; endgame can feel abrupt |
| Code quality | **6.5** | Works and is tested, but `hud.gd` (1,776 lines) and `main.gd` are becoming god-objects |
| Performance (PC) | **8.5** | Agentic tester: avg frame 16.2 ms, max ~119 ms — healthy |
| Performance / size (mobile) | **5.0** | 427 MB APK is the single biggest problem in the project |
| Testing | **9.0** | 13 test harnesses, ~400 assertions, autonomous playtester — exemplary for a jam-scale game |
| UX / polish | **7.5** | Strong branding + juice; a few rough edges (title clutter fixed, save opacity remains) |
| Hygiene / ship-readiness | **6.0** | No save versioning, no CI, gitignored-but-huge voice payload complicates clones |

**Overall: 7.3 / 10 — a genuinely complete, shippable jam game.** The remaining work is mostly
*hardening and presentation*, not new features.

---

## 2. What's Strong (keep doing this)

1. **Test discipline.** 13 harnesses (`test_systems` 82, `test_e2e` 61, `test_expansion` 61,
   `test_trek` 21, `test_customize` 10, `test_pixel`, `test_rune`, `room_audit`, `agentic_tester` 77/77)
   caught real bugs repeatedly (invisible 0×0 trek canvas, buried side-table, clipped logo Y).
2. **Skill-driven workflow.** `.agents/skills/` (game-tester, mobile-game-dev, 2d-pixel-gamedev,
   3d-world-dev) made quality systematic rather than vibes-based.
3. **Deterministic economy.** E2E invariants (`money=$541`, `rep=14`) held across every refactor.
4. **Mobile-first thinking early.** Touch controls, ETC2/ASTC, Compatibility renderer, landscape lock.
5. **Reactive storytelling.** Whiteboard/certificate/summit photo + outfits make progress *visible*.
6. **Zero TODO/FIXME debt** in `scripts/` — clean conscience.

---

## 3. Findings & Suggested Changes (prioritized)

### P0 — Do before calling it "done" for real players

| # | Finding | Evidence | Suggestion |
|---|---|---|---|
| P0-1 | **APK is 427 MB** | `build/ONE_MORE_DAY.apk`; voice models 355 MB + piper tools 59 MB in `assets/voice/` | Ship **one** voice (e.g. lessac-high, ~110 MB) instead of three; drop `espeak-ng-data` locales you don't use (keep `en` only); consider **medium-quality** voice models (~30 MB each). Target APK ≤ 180 MB. Also: split arm64-only build (halve native libs) if armv7 isn't needed. |
| P0-2 | **No save versioning** | No `SAVE_VERSION` in `game_state.gd` | Add `save_version` key; migrate-on-load with defaults. Without it, any future flag rename/corruption silently breaks player saves. Cheap insurance, do it now. |
| P0-3 | **Clone-to-play friction** | Voice models gitignored; fresh clone = silent game (no voices, no warning) | `download_voices.ps1` exists — add a first-run check: if models missing, show a one-line toast "Voice pack not installed — run download_voices.ps1" (or auto-download prompt on desktop). Document in README. |

### P1 — High value, low risk

| # | Finding | Evidence | Suggestion |
|---|---|---|---|
| P1-1 | **`hud.gd` is a 1,776-line god file** | `wc -l`: hud 1776, main 859, minigame_hub 719 | Extract: `hud/start_screen.gd`, `hud/pause.gd`, `hud/bug_report.gd`, `hud/level_card.gd`. Each overlay already follows the same builder pattern — mechanical split, tests guard regressions. Do this *before* adding any more UI. |
| P1-2 | **No CI** | 13 test scripts, all manual runs | Add a GitHub Action: Godot headless `--check-only` + run `test_systems`/`test_e2e`/`room_audit` on every push. You already have the binary path; port it to the CI image. Catches regressions in minutes. |
| P1-3 | **Mobile perf unmeasured** | PC avg 16.2 ms; no device profile | Capmobile render: `rendering/limits` + internal resolution scale 0.8 on mobile; disable SSAO/glow intensity on Compatibility path (already off — verify visually). Profile on a mid-range phone (Pixel 6a class) before sharing widely. |
| P1-4 | **README missing** | Repo root has no README (only in-game credits) | Add root README: screenshots, controls (PC + mobile), build/export steps, voice download, credits. First thing players/devs see. |

### P2 — Polish & gameplay depth

| # | Finding | Suggestion |
|---|---|---|
| P2-1 | Endgame pacing: L2 objectives (`learned_specialty → helped_alex → mentored_leo → landed_retainer`) can feel like a checklist sprint | Insert a mid-L2 "breather" beat (rune-stone-style park moment / rooftop panorama already exists — surface it intentionally) and a **Level 2 intro sting** equivalent to L1's logo card (currently only L1 gets the full cinematic). |
| P2-2 | Coin trail is purely decorative | Optional: first coin of each route grants +$1 sparkle (economy tests would need updating — gate behind a flag). Or leave as-is; decoration is honest. |
| P2-3 | Report-a-Bug uses `mailto:` | Works, but on devices without a configured mail app it silently falls back to clipboard. Consider a tiny freeform endpoint later (Formspree/Getform — one POST, no server). Keep mailto as primary. |
| P2-4 | Trek difficulty curve is flat (gusts scale, holds don't vary) | Add 2–3 "weathered" hold types (crumbling = grip slips) in a post-launch patch; test with `test_trek` patterns already in place. |
| P2-5 | Audio: tick/error/ambience loops only | One hero music sting for summit + L2 transition already implied by `skill_up`; consider a 30 s looping café/dawn motif. Keep scope small. |

### P3 — Nice-to-have / later

- **Localization stub:** all strings are hardcoded English (dialogue dicts, `INTROS`). A `strings.csv` + `tr()` pass is a weekend job if you ever localize.
- **Steam-ready export:** the Windows preset exists; add icon/Steam capsule art (you already have `title_art.png` 2720×1530 — perfect capsule source) when ready.
- **Analytics-free telemetry:** the bug-report log (`user://bug_reports.log`) could auto-attach last-50-errors; nice for support, zero privacy cost.
- **Split `main.gd` helpers** (`_apply_time_of_day`, coin trail, cinematic) into `day_cycle.gd` / `cinematics.gd` autoloads — same pattern as P1-1.

---

## 4. Risk Register

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Save corruption after future edits (no versioning) | Medium | High (player progress lost) | P0-2 |
| Giant APK blocks installs/updates on low-storage phones | High | High | P0-1 |
| Fresh clone runs silent (voice missing) → "broken game" impression | High | Medium | P0-3 |
| `hud.gd` edits break something subtle (1,776 lines, many builders) | Medium | Medium | P1-1 split + CI (P1-2) |
| Mobile thermals/fps on low-end GPUs | Unknown | Medium | P1-3 profiling |
| `mailto:` bug reports lost when no mail app configured | Medium | Low | Clipboard+log fallback already in place; P2-3 later |

---

## 5. Recommended Roadmap (2–3 sessions)

1. **Session A (hygiene):** P0-2 save versioning · P0-3 missing-voice toast · README (P1-4) · CI skeleton (P1-2)
2. **Session B (size/perf):** P0-1 voice diet + arm64-only option → APK ≤180 MB · P1-3 mobile profile pass
3. **Session C (structure):** P1-1 hud split behind tests · P2-1 L2 pacing beat + L2 intro sting

Each session ends with the full battery (`test_systems`/`test_e2e`/`test_expansion`/`test_trek`/`test_customize`/`test_rune`/`agentic_tester`) — the suite is fast enough (~4 min total) to be the gate.

---

## 6. Verdict

ONE MORE DAY is a **complete, tested, branded, cross-platform narrative game** — PC + Android,
two levels, voiced intro, customization, pixel trek, rune-stone ritual, bug mailbox.
The evaluation's headline isn't missing features; it's **shipping hygiene**: APK size,
save safety, clone experience, and splitting one big UI file before it fossilizes.
Fix the P0s and this is a clean 8.5/10 release candidate.
