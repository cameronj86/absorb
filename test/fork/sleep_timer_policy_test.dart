// Fork addition: pure-logic tests for the sleep timer fixes. See
// fork-notes.md, "Sleep timer". Lives under test/fork/ so it can't collide
// with upstream's own test/ files on a rebase.
import 'package:absorb/services/sleep_timer_tick_policy.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime at(int h, int m) => DateTime(2026, 12, 7, h, m);

void main() {
  group('isInSleepWindow, overnight 22:00-08:00', () {
    bool inWin(int h, int m) => isInSleepWindow(
        startMinutes: 22 * 60, endMinutes: 8 * 60, now: at(h, m));

    test('inside late evening and early morning', () {
      expect(inWin(22, 0), isTrue);
      expect(inWin(23, 59), isTrue);
      expect(inWin(0, 0), isTrue);
      expect(inWin(7, 59), isTrue);
    });

    test('closed at the end minute and through the day', () {
      expect(inWin(8, 0), isFalse);
      expect(inWin(12, 0), isFalse);
      expect(inWin(21, 59), isFalse);
    });
  });

  test('same-day window', () {
    bool inWin(int h, int m) => isInSleepWindow(
        startMinutes: 14 * 60, endMinutes: 18 * 60, now: at(h, m));
    expect(inWin(13, 59), isFalse);
    expect(inWin(14, 0), isTrue);
    expect(inWin(17, 59), isTrue);
    expect(inWin(18, 0), isFalse);
  });

  test('start equal to end is never in the window', () {
    for (final h in [0, 8, 22]) {
      expect(
          isInSleepWindow(startMinutes: 480, endMinutes: 480, now: at(h, 0)),
          isFalse);
    }
  });

  group('sleepTimerTickStep', () {
    const nominal = Duration(seconds: 5);

    test('an on-time or early tick takes off the nominal interval', () {
      expect(sleepTimerTickStep(const Duration(seconds: 5), nominal), nominal);
      expect(sleepTimerTickStep(const Duration(milliseconds: 4900), nominal),
          nominal);
      expect(sleepTimerTickStep(const Duration(seconds: -3), nominal), nominal);
    });

    test('a late tick takes off the real time it took', () {
      // A 5s background tick that the OS held for 40s takes off 40s, not 5s.
      expect(sleepTimerTickStep(const Duration(seconds: 40), nominal),
          const Duration(seconds: 40));
    });

    test('a huge gap is capped', () {
      expect(sleepTimerTickStep(const Duration(hours: 3), nominal),
          sleepTimerMaxTickStep);
    });

    test('a 30 minute timer with throttled ticks still reaches zero on time',
        () {
      var remaining = const Duration(minutes: 30);
      var listened = Duration.zero;
      // Ticks meant for every 5s arrive every 37s.
      while (sleepTimerTickAction(
            timeRemaining: remaining,
            isPlaybackActive: true,
            isPauseRequested: false,
          ) ==
          SleepTimerTickAction.countDown) {
        const gap = Duration(seconds: 37);
        listened += gap;
        remaining -= sleepTimerTickStep(gap, nominal);
      }
      expect(listened, lessThan(const Duration(minutes: 31)));
    });
  });

  test('tick waits while paused and triggers at zero', () {
    expect(
        sleepTimerTickAction(
            timeRemaining: Duration.zero,
            isPlaybackActive: false,
            isPauseRequested: false),
        SleepTimerTickAction.wait);
    expect(
        sleepTimerTickAction(
            timeRemaining: Duration.zero,
            isPlaybackActive: true,
            isPauseRequested: false),
        SleepTimerTickAction.trigger);
  });
}
