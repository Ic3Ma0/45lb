import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  testWidgets('从 Week 继续同一场训练，结束后从原场次打开两组小结', (tester) async {
    const exercise = '平板杠铃卧推';
    const saveSet = '记下 20 kg × 8 次';
    final log = MemoryLog();
    await tester.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> showWeekWorkouts() async {
      await tap(find.text('Week'));
      await tap(
        find.descendant(
          of: find.byType(SegmentedButton<bool>),
          matching: find.text('训练'),
        ),
      );
    }

    await tap(find.text(exercise));
    await tap(find.text(saveSet));
    final workoutId = log.rows.single.workout;
    expect(workoutId, isNotNull);
    await showWeekWorkouts();

    final activeRow = find.textContaining('进行中 · ');
    expect(activeRow, findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^\d+ 月 \d+ 日 · 平板杠铃卧推\n进行中 · ')),
      findsOneWidget,
    );
    await tap(activeRow);
    expect(find.text('训练记录'), findsOneWidget);
    expect(find.text(exercise), findsOneWidget);
    await tap(find.text(saveSet));
    final workout = Workout.group(log.rows).single;
    expect(workout.id, workoutId);
    expect(workout.counts, {exercise: 2});

    await tap(find.text('Floor'));
    await tap(find.text('继续 · $exercise'));
    expect(find.text('训练记录'), findsOneWidget);
    expect(find.text(exercise), findsOneWidget);
    await tap(find.text('Floor'));
    await tap(find.text('结束训练'));
    expect(Workout.group(log.rows).single.finished, isTrue);
    await tap(find.text('完成'));

    await showWeekWorkouts();
    expect(activeRow, findsNothing);
    expect(find.text('继续 · $exercise'), findsNothing);
    await tap(find.textContaining('日 · $exercise'));
    final summary = tester.widget<WorkoutSummary>(find.byType(WorkoutSummary));
    expect(summary.visits.single.id, workoutId);
    expect(find.text('2 组'), findsOneWidget);
  });
}
