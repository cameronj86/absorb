enum SleepTimerTickAction { wait, countDown, trigger }

SleepTimerTickAction sleepTimerTickAction({
  required Duration timeRemaining,
  required bool isPlaybackActive,
  required bool isPauseRequested,
}) {
  if (!isPlaybackActive || isPauseRequested) {
    return SleepTimerTickAction.wait;
  }
  if (timeRemaining <= Duration.zero) {
    return SleepTimerTickAction.trigger;
  }
  return SleepTimerTickAction.countDown;
}

// ── Fork additions (sleep timer reliability, see fork-notes.md) ──

/// Whether [now] falls inside a daily window that opens at [startMinutes] and
/// closes at [endMinutes] (minutes after midnight). A window whose end is at
/// or before its start runs overnight. Start and end equal means never.
bool isInSleepWindow({
  required int startMinutes,
  required int endMinutes,
  required DateTime now,
}) {
  final nowMinutes = now.hour * 60 + now.minute;
  if (startMinutes == endMinutes) return false;
  if (startMinutes < endMinutes) {
    return nowMinutes >= startMinutes && nowMinutes < endMinutes;
  }
  return nowMinutes >= startMinutes || nowMinutes < endMinutes;
}

/// Longest stretch one countdown tick may take off the timer. A late tick
/// still counts the real time that passed (a throttled timer must not stretch
/// a 30 minute timer into hours), but a huge gap means something other than
/// listening happened, so it's capped.
const sleepTimerMaxTickStep = Duration(minutes: 5);

/// How much to take off the countdown for one tick: the nominal tick
/// interval, or the time that actually passed since the last counted tick
/// when that was longer (a tick the OS delayed).
Duration sleepTimerTickStep(Duration measured, Duration nominal) {
  final step = measured > nominal ? measured : nominal;
  return step > sleepTimerMaxTickStep ? sleepTimerMaxTickStep : step;
}
