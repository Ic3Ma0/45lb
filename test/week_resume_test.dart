import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> showWeekWorkouts(WidgetTester tester) async {
  await tap(tester, find.text('Week'));
  await tap(
    tester,
    find.descendant(
      of: find.byType(SegmentedButton<bool>),
      matching: find.text('训练'),
    ),
  );
}

Future<void> openWeek(
  WidgetTester tester,
  MemoryLog log,
  DateTime Function() now,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NavigationHome(
        log: log,
        gymStore: MemoryGym(),
        figure: DemoFigure.female,
        onSaveFigure: (_) async {},
        now: now,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await showWeekWorkouts(tester);
}

void main() {
  const exercise = '平板杠铃卧推';
  const saveSet = '记下 20 kg × 8 次';
  TrainingSet firstSet(DateTime time) => TrainingSet(
    exercise,
    20,
    8,
    time,
    workout: time.toUtc().toIso8601String(),
  );

  testWidgets('从 Week 继续同一场训练，结束后从原场次打开两组小结', (tester) async {
    final log = MemoryLog();
    await tester.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await tester.pumpAndSettle();

    await tap(tester, find.text(exercise));
    await tap(tester, find.text(saveSet));
    final workoutId = log.rows.single.workout;
    expect(workoutId, isNotNull);
    await showWeekWorkouts(tester);

    final activeRow = find.textContaining('进行中 · ');
    expect(activeRow, findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^\d+ 月 \d+ 日 · 平板杠铃卧推\n进行中 · ')),
      findsOneWidget,
    );
    await tap(tester, activeRow);
    expect(find.text('训练记录'), findsOneWidget);
    expect(find.text(exercise), findsOneWidget);
    await tap(tester, find.text(saveSet));
    final workout = Workout.group(log.rows).single;
    expect(workout.id, workoutId);
    expect(workout.counts, {exercise: 2});

    await tap(tester, find.text('Floor'));
    await tap(tester, find.text('继续 · $exercise'));
    expect(find.text('训练记录'), findsOneWidget);
    expect(find.text(exercise), findsOneWidget);
    await tap(tester, find.text('Floor'));
    await tap(tester, find.text('结束训练'));
    expect(Workout.group(log.rows).single.finished, isTrue);
    await tap(tester, find.text('完成'));

    await showWeekWorkouts(tester);
    expect(activeRow, findsNothing);
    expect(find.text('继续 · $exercise'), findsNothing);
    await tap(tester, find.textContaining('日 · $exercise'));
    final summary = tester.widget<WorkoutSummary>(find.byType(WorkoutSummary));
    expect(summary.visits.single.id, workoutId);
    expect(find.text('2 组'), findsOneWidget);
  });

  testWidgets('距失效还有 1 ms 时点选，速记沿用已校验的场次', (tester) async {
    final expiry = DateTime.now();
    final first = firstSet(expiry.subtract(const Duration(hours: 12)));
    final log = MemoryLog()..rows = [first];
    await openWeek(
      tester,
      log,
      () => expiry.subtract(const Duration(milliseconds: 1)),
    );

    await tap(tester, find.textContaining('进行中 · '));
    await tap(tester, find.text(saveSet));
    final workout = Workout.group(log.rows).single;
    expect(workout.id, first.workout);
    expect(workout.counts, {exercise: 2});
  });

  for (final entry in ['Week', '底部继续']) {
    testWidgets('$entry 的旧入口跨过 12 小时后只刷新，不打开速记', (tester) async {
      var now = DateTime.now();
      final expiry = now.add(const Duration(milliseconds: 1));
      final row = firstSet(expiry.subtract(const Duration(hours: 12)));
      final log = MemoryLog()..rows = [row];
      await openWeek(tester, log, () => now);

      final activeRow = find.textContaining('进行中 · ');
      final continueRow = find.text('继续 · $exercise');
      expect(activeRow, findsOneWidget);
      expect(continueRow, findsOneWidget);
      now = expiry;
      await tap(tester, entry == 'Week' ? activeRow : continueRow);

      expect(find.text('训练记录'), findsNothing);
      expect(activeRow, findsNothing);
      expect(continueRow, findsNothing);
      expect(find.text('该场训练已无法继续，列表已刷新。'), findsOneWidget);
      expect(log.rows, [row]);

      await tap(tester, find.textContaining('日 · $exercise'));
      final summary = tester.widget<WorkoutSummary>(
        find.byType(WorkoutSummary),
      );
      expect(summary.visits.single.id, row.workout);
      expect(find.text('1 组'), findsOneWidget);
    });
  }

  testWidgets('有另一场成为进行中时，点旧场次不会进入那一场', (tester) async {
    final now = DateTime.now();
    final first = firstSet(now.subtract(const Duration(minutes: 2)));
    final log = MemoryLog()..rows = [first];
    await openWeek(tester, log, () => now);

    const other = '坐姿腿屈伸';
    final newer = TrainingSet(
      other,
      25,
      8,
      now,
      workout: now.toUtc().toIso8601String(),
    );
    log.rows = [newer, first];
    await tap(tester, find.textContaining('进行中 · '));
    expect(find.text('训练记录'), findsNothing);
    expect(find.text('继续 · $other'), findsOneWidget);
    expect(log.rows, [newer, first]);
  });
}
