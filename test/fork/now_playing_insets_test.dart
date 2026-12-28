import 'package:absorb/providers/library_provider.dart';
import 'package:absorb/widgets/now_playing_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The player opens as a modal bottom sheet, which hides the status bar inset
/// from its content. Its buttons must stay below the status bar regardless.
void main() {
  const statusBar = 48.0;

  for (final layout in ['dial', 'tape', 'cover']) {
    testWidgets('$layout layout keeps its top bar below the status bar',
        (tester) async {
      SharedPreferences.setMockInitialValues({'forkPlayerLayout': layout});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 890);
      tester.view.padding = const FakeViewPadding(top: statusBar, bottom: 24);
      tester.view.viewPadding =
          const FakeViewPadding(top: statusBar, bottom: 24);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => LibraryProvider(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              // Same route options as showNowPlayingSheet, which needs
              // something loaded in the player before it opens.
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: false,
                builder: (_) => const NowPlayingSheet(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.getTopLeft(find.byType(NowPlayingSheet)).dy, 0);
      for (final tip in ['Close', 'Sleep timer', 'Switch layout', 'More']) {
        final top = tester.getTopLeft(find.byTooltip(tip)).dy;
        expect(top, inInclusiveRange(statusBar, statusBar + 16), reason: tip);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
