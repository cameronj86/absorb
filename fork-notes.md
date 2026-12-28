# Absorb (queue fork) — notes for the next session

Fork of absorb `main`, rebased onto v1.15.1+313 (upstream `650756f6`, 2026-12-07; previously 1.12.1+303). Adds an AntennaPod-style queue, an Inbox, and a list-based Now Playing tab with its own player. Built by GitHub Actions (`.github/workflows/personal-apk.yml`, push to `queue`); nothing here is ever compiled in a cloud session, so every patch needs a real CI run before anything is claimed to work.

## Carrying the source between sessions
The cloud workspace does not persist. Source of truth is the fork's `queue` branch; failing that, upstream zip plus the patches applied in order (`absorb-queue.patch`, `-v2`, `-v3`). Do not reconstruct from memory.

## Rebasing onto upstream
Rebase the fork commits onto the new upstream, don't merge. Last done at 1.12.1+303; what that rebase had to reconcile:
- Upstream added `playNextInAbsorbing(key, {item})` and a next/last picker (`absorb_placement.dart`). Upstream's version is kept, with a strict-queue branch; the fork's own "Play next" pill in the episode sheet was dropped as redundant.
- Upstream added `rememberStartedInAbsorbing`, which enqueues a book started from its sheet. Under strict queue it now only warms the cache and leaves enqueueing to adoption.
- Upstream took the pref key `nowPlayingLayout` (notification text layout). The fork's player layout is `forkPlayerLayout`.
- Check `_updateAbsorbingCache` for any new raw `_absorbingIdsAdd` call after each rebase: everything that auto-includes must go through its local `queueAdd`.

What the 1.15.1+313 rebase had to reconcile:
- Upstream moved the Absorbing list builder out of `absorbing_screen.dart` into `lib/utils/absorbing_list.dart` (`buildAbsorbingList`, also used by the TV home and the card preview). The strict-queue guards on the view-layer reorders now live there.
- Upstream's carousel now holds the order while the playing card animates to the front (`_suppressReorder = _pageController.hasClients`); strict queue still skips that and `moveAbsorbingToFront`.
- Settings became one page per section (`_sectionPage` + `SettingsGroup`/`SettingsSwitchTile`). "Queue & Inbox" is now its own section page (`_queueInboxGroups`) instead of a `CollapsibleSection`; it is not in the desktop sidebar or the settings search index.
- `app_shell.dart` was rewritten (desktop workspace, floating pill nav for Material 3 Expressive, glass nav on iOS). `MiniPlayerBar` sits in the phone Scaffold's `bottomNavigationBar` Column above `_buildBottomNav`; not yet checked with the floating pill, which uses `extendBody`.
- Feed swipe "download" returns no action on platforms without phone plugins, matching upstream's desktop guard.
- Strict-queue adoption in `library_provider.dart` runs before upstream's new `lacksPhonePlugins` early return.

## Where things live
New logic is in new files wherever possible; upstream files only get small hooks, each commented "fork addition" or "Fork addition".

- `lib/widgets/ap_episode_tile.dart` — the one episode row shape (feed, Inbox, queue), cover fallback, time formatters.
- `lib/widgets/queue_list_view.dart` — Now Playing tab as a drag-to-reorder list.
- `lib/widgets/now_playing_sheet.dart` — full player (layouts: dial, tape, cover) and `MiniPlayerBar`.
  Opens edge to edge as a modal sheet, and Flutter strips the status bar inset from those, so `build` puts it back for the layouts' `SafeArea`s (test: `test/fork/now_playing_insets_test.dart`).
- `lib/utils/absorbing_list.dart` — upstream's list builder; strict-queue guards on its reorders.
- `lib/providers/_lp_absorbing.dart` — strict queue, adoption, dismissals, `reorderAbsorbingVisible`, `playNextInAbsorbing`.
- `lib/services/player_settings.dart` — all fork prefs: `strictQueue`, `strictQueueAdoptSeconds`, `inboxWindowDays`, `feedSwipeRight/Left`, `queueListLayout`, `forkPlayerLayout`. Also `startScreenShows` (5) and the `startScreen` default changed from 2 to it.
- `lib/widgets/episode_batch_queue.dart` — `enqueueEpisodes` (batch add to queue / play next, in selection order) and `EpisodeSelectionBar`, used by the Episodes feed and the show episode-list sheet.
- Hooks: `podcast_episode_feed.dart` also has the Select chip and selection mode; `episode_list_sheet.dart`'s existing select mode gained Add to queue / Play next (mark finished/unfinished became icon buttons to fit); `now_playing_sheet.dart` dial ring is a scrubber (`_dialScrubber`, `_RingPanRecognizer`); `app_shell.dart` `_startOnShows` / `_applyShowsStart`; `settings_screen.dart` "Shows" start-screen segment.
- Hooks (queue): `absorbing_screen.dart` (returns `QueueListView` early in `build`), `app_shell.dart` (mini bar above the nav bar), `podcast_episode_feed.dart` (Inbox filter, swipes, list row), `settings_screen.dart` ("Queue & Inbox" section page, `_queueInboxGroups`), `audio_player_service.dart` (chapterless skip), `login_screen.dart` + `backup_sync_screen.dart` (trust-all-certs applied on restore; Advanced opens on a TLS error).

## Sleep timer (fork fixes)
Upstream issues #220 and #330 describe the same failures; upstream had no fix as of 2026-12 (its later changes are Cast-only). All in `sleep_timer_service.dart` (hooks commented "Fork change"/"Fork addition"), pure logic in `sleep_timer_tick_policy.dart`, tests in `test/fork/` (the APK workflow runs `flutter test`).
- A fired timer disarms as soon as the audio has stopped, before the sleep rewind and its server sync. Upstream disarmed only after all of it, so a throw on the way left the timer armed at zero and it paused every resume until the app was killed. Pause and rewind are bounded by 20s timeouts so the trigger latch can't block later timers.
- The countdown takes off the real elapsed time when a tick arrives late (monotonic stopwatch, capped at 5 min per tick), not just the nominal 1s/5s, so a throttled background timer can't stretch it. On-time ticks count exactly as upstream, which upstream's fake-clock tests rely on.
- Cancelling an auto timer holds until the window closes. Upstream cleared the dismissal on every new item (`resetDismiss`, now a no-op), so with a queue each next episode brought it back.
- The window-start timer re-checks the wall clock before arming: Dart timers stop while the phone sleeps, so it could fire mid-day.
- Auto end-of-chapter with no chapters (most podcast episodes) falls back to end of episode, or to the timed duration for a book, instead of silently not arming. The sheet says so when manual chapter sleep can't arm.
- Chapter/episode timers notice the player moving to another item: near the stop point it sleeps right away (the end guard was missed); further away it was a manual switch and re-arms on the new item.

## Decisions worth not re-litigating
- The card carousel is kept, behind Settings → Queue & Inbox → List layout (off). Casting also falls back to it; the new player has no cast transport.
- Strict queue: nothing enters the queue uninvited; a finished item leaves it and the item that slid into its slot plays next.
- Skip-next on an item with no chapters finishes it and advances (AntennaPod's behaviour). Skip-previous restarts it.
- Inbox is a filter plus a timestamped dismissed map, not a screen. Dismissals older than the Inbox window are pruned.
- No colours of the fork's own: everything reads the app theme.
- New strings are hardcoded English (no ARB keys, no `gen-l10n`).

- Start screen "Shows" (value 5, the default) opens the Library page on the podcast library: the dedicated Podcasts tab's library if that tab is on, else the selected library if it's a podcast one, else the first podcast library. Applied once at launch; it suppresses the launch-time "Library page means the book library" restore until the user changes tab. An explicitly saved start screen still wins, so anyone who picked one keeps it.
- Shows multiselect is per episode, not per show (Cam's call, 2026-12-07). Selected episodes queue in the order they were tapped; Select all appends the visible rows in list order. Add to queue skips anything already queued; Play next moves already-queued ones up.
- The dial ring takes only touches on the ring band (not the centre readout or the bottom gap) and claims them immediately, so dragging round it doesn't trigger the sheet's swipe-to-close. A tap on the ring seeks, like a tap on the slider. Crossing the bottom gap or leaping across the dial holds at the nearer end instead of wrapping 100% to 0%.

## Still waiting on a real-world answer
- Whether ABS sends `size` on feed episodes (the row shows it when present, hides it otherwise).
- Whether a queued episode whose file the server deleted at 21 days fails cleanly or stalls the queue.
- Whether the dial scrub band (0.7r to r+28px) is comfortable on a real phone, and whether claiming ring touches eagerly ever blocks a swipe-to-close someone meant.
- Whether the player sheet closing two seconds after the player empties is the right debounce between queue items.
