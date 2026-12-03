import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/quick_set_panel.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

const bench = '平板杠铃卧推';

Future<void> tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('休息结束后就地撤回第 5 组，续练和 Week 保留原来的 4 组', (t) async {
    t.view.physicalSize = const Size(360, 786);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final start = DateTime.now().subtract(const Duration(minutes: 5));
    final original = [
      for (var i = 3; i >= 0; i--)
        TrainingSet(
          bench,
          70,
          8,
          start.add(Duration(minutes: i)),
          workout: start.toUtc().toIso8601String(),
          targetSets: 4,
        ),
    ];
    final log = MemoryLog()..rows = original;
    Future<void> open(MemoryLog store) async {
      await t.pumpWidget(
        TrainingApp(
          log: store,
          gymStore: MemoryGym()..options = const GymOptions(rest: 1),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, '继续 · $bench');
    }

    await open(log);
    final save = find.text('记下 70 kg × 8 次');
    await t.tap(save.hitTestable());
    await t.pumpAndSettle();
    expect(find.text('今日已记 5 组'), findsOneWidget);
    expect(log.rows.skip(1), original);
    // The rest timer uses wall-clock time.
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('休息结束'), findsOneWidget);
    final undo = find.text('撤回上一组').hitTestable();
    expect(t.getBottomLeft(undo).dy, lessThan(t.getTopLeft(save).dy));
    await t.tap(undo);
    await t.pumpAndSettle();
    expect(find.text('今日已记 4 组'), findsOneWidget);
    expect(find.text('4 组'), findsOneWidget);
    expect(find.text('撤回上一组'), findsNothing);
    expect(log.rows, original);

    final restored = await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('undo-set-');
      try {
        await TrainingLog(directory: dir).save(log.rows);
        return await TrainingLog(directory: dir).read();
      } finally {
        await dir.delete(recursive: true);
      }
    });
    expect(restored!.map((s) => s.toJson()), original.map((s) => s.toJson()));
    await t.pumpWidget(const SizedBox());
    await open(MemoryLog()..rows = restored);
    expect(find.text('已记 4 组 · 更正'), findsOneWidget);
    expect(find.text('4 组'), findsOneWidget);
    await tap(t, 'Week');
    await t.tap(
      find.descendant(
        of: find.byType(SegmentedButton<bool>),
        matching: find.text('训练'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('4 组 · 1 个动作'), findsOneWidget);
  });

  testWidgets('只更正选中的组，续练、训练小结和下次建议读取更正后的数据', (t) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final time = DateTime.now().subtract(const Duration(days: 1));
    final previous = TrainingSet(
      bench,
      50,
      8,
      time,
      workout: 'previous',
      finished: time,
    );
    final log = MemoryLog()..rows = [previous];
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          figure: DemoFigure.male,
          initialExercise: bench,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('已记 1 组 · 更正'), findsNothing);

    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('增加重量'));
      await t.pumpAndSettle();
    }
    await tap(t, '记下 60 kg × 8 次');
    final first = log.rows.first;
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byTooltip('减少重量'));
      await t.pumpAndSettle();
    }
    await tap(t, '6');
    await tap(t, '记下 40 kg × 6 次');
    final second = log.rows.first;

    await tap(t, '已记 2 组 · 更正');
    expect(find.text('第 3 组'), findsNothing);
    expect(
      t.getTopLeft(find.text('第 1 组')).dy,
      lessThan(t.getTopLeft(find.text('第 2 组')).dy),
    );
    await tap(t, '第 1 组');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '40');
    await t.enterText(fields.at(1), '7');
    await tap(t, '保存');
    expect(log.rows.first, same(second));
    expect(log.rows[1].toJson(), {...first.toJson(), 'kg': 40.0, 'reps': 7});
    expect(log.rows.last, same(previous));
    expect(find.text('记下 40 kg × 6 次'), findsOneWidget);

    final restored = await t.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp(
        'corrected-sets-',
      );
      try {
        await TrainingLog(directory: directory).save(log.rows);
        return await TrainingLog(directory: directory).read();
      } finally {
        await directory.delete(recursive: true);
      }
    });
    final reopenedLog = MemoryLog()..rows = restored!;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      TrainingApp(
        log: reopenedLog,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '继续 · $bench');
    await tap(t, '已记 2 组 · 更正');
    expect(find.text('40 kg × 7 次'), findsOneWidget);
    expect(find.text('40 kg × 6 次'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, '结束训练');
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.text('2 组'), findsOneWidget);
    expect(find.textContaining('个人新高'), findsNothing);
    final workout = Workout.group(reopenedLog.rows).first;
    expect(workout.id, first.workout);
    expect(workout.finished, isTrue);
    expect(workout.sets.map((row) => (row.kg, row.reps)), [(40, 7), (40, 6)]);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: reopenedLog,
          figure: DemoFigure.male,
          initialExercise: bench,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('上次训练  40 kg × 7、6 次'), findsOneWidget);
    expect(t.widget<QuickSetPanel>(find.byType(QuickSetPanel)).advice.kg, 40);
    expect(find.text('已记 2 组 · 更正'), findsNothing);
  });

  testWidgets('更正为本场另一组的磅制显示重量后，结算和建议使用同一原始重量', (t) async {
    const options = GymOptions(pounds: true);
    final start = DateTime.now().subtract(const Duration(minutes: 2));
    final workoutId = start.toUtc().toIso8601String();
    final oldTime = start.subtract(const Duration(days: 1));
    final previous = TrainingSet(bench, 40, 12, oldTime, finished: oldTime);
    final first = TrainingSet(
      bench,
      60,
      12,
      start,
      workout: workoutId,
      targetSets: 2,
    );
    final second = TrainingSet(
      bench,
      40,
      12,
      start.add(const Duration(minutes: 1)),
      workout: workoutId,
      targetSets: 2,
    );
    final log = MemoryLog()..rows = [second, first, previous];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()..options = options,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '继续 · $bench');
    await tap(t, '已记 2 组 · 更正');
    expect(find.text('88.2 lb × 12 次'), findsOneWidget);
    await tap(t, '第 1 组');
    await t.enterText(find.byType(TextFormField).first, '88.2');
    await tap(t, '保存');
    expect(log.rows.take(2).map((row) => row.kg), [40, 40]);
    await tap(t, '已记 2 组 · 更正');
    expect(find.text('88.2 lb × 12 次'), findsNWidgets(2));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, '结束训练');
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.textContaining('个人新高'), findsNothing);
    final advice = loadAdvice(bench, log.rows, options);
    expect(advice.kg, 45);
    expect(options.weight(advice.kg), '99.2');
    expect(advice.status, '可加重');
  });

  testWidgets('公斤制按小数步长记组后，更正复用已有重量并正确建议加重', (t) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const options = GymOptions(steps: {bench: 0.1});
    final start = DateTime.now().subtract(const Duration(minutes: 2));
    final oldTime = start.subtract(const Duration(days: 1));
    final previous = TrainingSet(
      bench,
      39.699999999999996,
      12,
      oldTime,
      finished: oldTime,
    );
    final first = TrainingSet(
      bench,
      40,
      12,
      start,
      workout: start.toUtc().toIso8601String(),
      targetSets: 2,
    );
    final log = MemoryLog()..rows = [first, previous];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()..options = options,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '继续 · $bench');
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byTooltip('减少重量'));
      await t.pumpAndSettle();
    }
    await tap(t, '记下 39.7 kg × 12 次');
    final second = log.rows.first;
    expect(second.kg, previous.kg);
    await tap(t, '已记 2 组 · 更正');
    expect(find.text('39.7 kg × 12 次'), findsOneWidget);
    await tap(t, '第 1 组');
    await t.enterText(find.byType(TextFormField).first, '39.7');
    await tap(t, '保存');
    expect(log.rows.first, same(second));
    expect(log.rows[1].kg, second.kg);
    expect(log.rows.last, same(previous));
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, '结束训练');
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.textContaining('个人新高'), findsNothing);
    final advice = loadAdvice(bench, log.rows, options);
    expect(options.weight(advice.kg), '39.8');
    expect(advice.status, '可加重');
  });

  testWidgets('校验更正输入，保留未修改的重量精度，仍可撤销刚记的一组', (t) async {
    final log = MemoryLog();
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          figure: DemoFigure.male,
          initialExercise: bench,
          options: const GymOptions(pounds: true),
        ),
      ),
    );
    await t.pumpAndSettle();
    final panel = find.byType(QuickSetPanel);
    final setPanel = t.widget<QuickSetPanel>(panel);
    const originalKg = 40.025;
    setPanel.onWeight(originalKg);
    await t.pumpAndSettle();
    await tap(t, '记下 88.2 lb × 8 次');

    await tap(t, '已记 1 组 · 更正');
    await tap(t, '第 1 组');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '-1');
    await t.enterText(fields.at(1), '0');
    await tap(t, '保存');
    expect(find.text('请输入有效的非负重量'), findsOneWidget);
    expect(find.text('请输入至少 1 次'), findsOneWidget);
    expect(log.rows.single.reps, 8);
    await t.enterText(fields.at(0), '88.2');
    await t.enterText(fields.at(1), '7');
    await tap(t, '保存');
    expect(log.rows.single.kg, originalKg);
    expect(log.rows.single.reps, 7);
    expect(find.text('记下 88.2 lb × 7 次'), findsOneWidget);
    await tap(t, '已记 1 组 · 更正');
    await tap(t, '第 1 组');
    await t.enterText(fields.at(0), '90.125');
    await tap(t, '保存');
    expect(log.rows.single.kg, const GymOptions(pounds: true).toKg(90.125));
    await tap(t, '撤回上一组');
    expect(log.rows, isEmpty);
    expect(find.text('已记 1 组 · 更正'), findsNothing);
  });
}
