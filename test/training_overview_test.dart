import 'package:material_ui/material_ui.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/progress_view.dart';
import 'package:forty_five_lb/training_effects.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';

import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  test('周与八周窗口独立，兼容旧记录，每场按最重一组展示', () {
    final now = DateTime(2026, 11, 30, 12);
    TrainingSet row(String name, int offset, double kg) =>
        TrainingSet(name, kg, 8, DateTime(2026, 11, 30 + offset));
    final data = TrainingOverview([
      row('卧推', -6, 30),
      row('卧推', 0, 42.5),
      TrainingSet('卧推', 20, 9, DateTime(2026, 11, 30, 10)),
      row('自创', -6, 0),
      row('自创', -7, 0),
      row('卧推', -55, 20),
      row('卧推', -56, 100),
      row('卧推', 1, 125),
    ], now);
    expect(data.todaySetsByFocus, {TrainingFocus.chest: 2});
    expect(data.setsPerDay.length, 2);
    expect(data.setsPerGroup[GuideCategory.chest], 3);
    expect(data.unclassified, 1);
    expect(data.visits[legacyBench]!.length, 3);
    expect(data.visits[legacyBench]!.last.date, data.today);
    expect(data.visits[legacyBench]!.last.best.kg, 42.5);
    expect(
      data
          .ranked({'哑铃', '杠铃', '训练凳'}, {TrainingFocus.legs})
          .every(
            (e) =>
                e.region == '腿臀' &&
                !requiredEquipment(e).contains('训练凳') &&
                e.equipment != '哑铃' &&
                e.equipment != '杠铃',
          ),
      isTrue,
    );
    expect(data.ranked({}, null).take(3).any((e) => e.region == '胸部'), isFalse);
  });

  test('Progress 按场次选重量与次数，严格比较此前同动作历史', () {
    const name = '平板杠铃卧推';
    final day = DateTime(2026, 11, 30);
    TrainingSet set(DateTime start, double weight, int reps, int minute) =>
        TrainingSet(
          name,
          weight,
          reps,
          start.add(Duration(minutes: minute)),
          workout: start.toIso8601String(),
        );
    final outside = DateTime(2026, 9, 1, 8);
    final early = day.add(const Duration(hours: 8));
    final later = day.add(const Duration(hours: 12));
    final tie = day.add(const Duration(hours: 15));
    final fewer = day.add(const Duration(hours: 17));
    final data = TrainingOverview([
      set(fewer, 60, 1, 0),
      set(tie, 60, 10, 0),
      set(later, 60, 8, 5),
      set(later, 60, 10, 0),
      set(early, 40, 6, 5),
      set(early, 60, 8, 0),
      TrainingSet('深蹲', 100, 20, early, workout: early.toIso8601String()),
      set(outside, 40, 6, 0),
    ], day.add(const Duration(hours: 18)));
    final visits = data.visits[name]!;
    expect(visits.map((v) => v.date), [early, later, tie, fewer]);
    expect(visits.map((v) => v.best.kg), [60, 60, 60, 60]);
    expect(visits.map((v) => v.best.reps), [8, 10, 10, 1]);
    expect(visits.map((v) => v.record), [
      ProgressRecord.weight,
      ProgressRecord.reps,
      null,
      null,
    ]);
    expect(visits.first.sets.map((s) => (s.kg, s.reps)), [(60, 8), (40, 6)]);
  });

  test('同重纪录比较所有历史组，而不只是过往场次的代表组', () {
    const name = '平板杠铃卧推';
    final today = DateTime(2026, 11, 30, 12);
    final old = DateTime(2026, 9, 1, 8);
    final data = TrainingOverview([
      TrainingSet(name, 80, 1, old),
      TrainingSet(name, 60, 12, old.add(const Duration(minutes: 5))),
      TrainingSet(name, 60, 10, DateTime(2026, 11, 29, 8)),
      TrainingSet(name, 60, 13, DateTime(2026, 11, 30, 8)),
    ], today);
    expect(data.visits[name]!.map((v) => v.record), [
      null,
      ProgressRecord.reps,
    ]);
  });

  test('Progress 不会把仅显示值相同的实际重量合并', () {
    const name = '平板杠铃卧推';
    const pounds = GymOptions(pounds: true);
    final lighter = pounds.toKg(70);
    final heavier = pounds.toKg(70.01);
    expect(pounds.weight(heavier), pounds.weight(lighter));
    final data = TrainingOverview(
      [
        TrainingSet(name, lighter, 8, DateTime(2026, 11, 29, 8)),
        TrainingSet(name, heavier, 6, DateTime(2026, 11, 30, 8)),
      ],
      DateTime(2026, 11, 30, 12),
      pounds,
    );
    expect(data.visits[name]!.last.record, ProgressRecord.weight);
  });

  test('Progress 同重纪录取比较范围内所有历史组的最高次数', () {
    const name = '平板杠铃卧推';
    const kg = 180.1124582795;
    final data = TrainingOverview([
      TrainingSet(name, kg - 2e-14, 12, DateTime(2026, 11, 27, 8)),
      TrainingSet(name, kg + 4e-10, 14, DateTime(2026, 11, 27, 9)),
      TrainingSet(name, kg + 2e-9, 20, DateTime(2026, 11, 27, 10)),
      TrainingSet(name, kg, 13, DateTime(2026, 11, 28, 8)),
      TrainingSet(name, kg, 15, DateTime(2026, 11, 29, 8)),
    ], DateTime(2026, 11, 30, 12));
    expect(data.visits[name]!.map((v) => v.record), [
      null,
      null,
      ProgressRecord.reps,
    ]);
  });

  test('器械配置保存后新实例可读回', () async {
    final dir = await Directory.systemTemp.createTemp('gym-store-');
    addTearDown(() => dir.delete(recursive: true));
    final store = GymStore(directory: dir);
    expect(await store.readExcluded(), isEmpty);
    await store.saveExcluded({'坐姿腿屈伸机', '哑铃'});
    expect(await GymStore(directory: dir).readExcluded(), {'坐姿腿屈伸机', '哑铃'});
  });

  testWidgets('Progress 展示代表组、纪录和较上场变化，图与场次均能打开组记录', (t) async {
    const exercise = '平板杠铃卧推';
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day - 2, 8);
    final last = DateTime(today.year, today.month, today.day - 1, 8);
    TrainingSet record(double kg, int reps, DateTime start, int minute) =>
        TrainingSet(
          exercise,
          kg,
          reps,
          start.add(Duration(minutes: minute)),
          workout: start.toIso8601String(),
        ).finish(start.add(const Duration(minutes: 15)));
    final log = MemoryLog()
      ..rows = [
        record(60, 8, last, 5),
        record(60, 10, last, 0),
        record(40, 6, first, 5),
        record(60, 8, first, 0),
        record(40, 6, first.subtract(const Duration(days: 60)), 0),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Progress'));
    await t.pumpAndSettle();

    final title = find.text('每场最重一组 · 最近 8 周');
    expect(title.hitTestable(), findsOneWidget);
    expect(find.text('记录这个动作'), findsNothing);
    expect(find.text('60 kg × 10 次'), findsOneWidget);
    expect(find.text('60 kg 次数新高'), findsOneWidget);
    expect(find.text('持平'), findsOneWidget);

    await t.tap(find.text(exercise));
    await t.pumpAndSettle();
    expect(find.text('60 kg × 8 次 · 重量新高'), findsOneWidget);
    final chart = find.byKey(const ValueKey('progress-chart-$exercise'));
    final chartRect = t.getRect(chart);
    await t.tapAt(Offset(chartRect.left + 3, chartRect.center.dy));
    await t.pumpAndSettle();
    final details = find.byType(BottomSheet);
    Finder inSheet(String label) =>
        find.descendant(of: details, matching: find.text(label));
    expect(inSheet('60 kg × 8 次'), findsOneWidget);
    expect(inSheet('40 kg × 6 次'), findsOneWidget);
    expect(inSheet('60 kg × 10 次'), findsNothing);

    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    final lastVisit = find.text('60 kg × 10 次 · 60 kg 次数新高');
    await t.ensureVisible(lastVisit);
    await t.pumpAndSettle();
    expect(lastVisit.hitTestable(), findsOneWidget);
    await t.tap(lastVisit);
    await t.pumpAndSettle();
    expect(inSheet('60 kg × 10 次'), findsOneWidget);
    expect(inSheet('60 kg × 8 次'), findsOneWidget);
    expect(inSheet('40 kg × 6 次'), findsNothing);
  });

  testWidgets('Progress 在窄屏点重叠标记可以选中同日每场训练', (t) async {
    const exercise = '平板杠铃卧推';
    const options = GymOptions();
    final rows = [
      for (final (date, reps) in [
        (DateTime(2026, 10, 15, 10), 6),
        (DateTime(2026, 12, 2, 10), 8),
        (DateTime(2026, 12, 2, 10, 30), 9),
        (DateTime(2026, 12, 2, 11), 10),
      ])
        TrainingSet(
          exercise,
          60,
          reps,
          date,
          workout: date.toIso8601String(),
        ).finish(date.add(const Duration(minutes: 5))),
    ];
    await t.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              ProgressView(
                data: TrainingOverview(rows, DateTime(2026, 12, 3), options),
                figure: DemoFigure.male,
                options: options,
                rows: rows,
                onTrain: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.text(exercise));
    await t.pumpAndSettle();
    final chart = find.byKey(const ValueKey('progress-chart-$exercise'));
    final chartRect = t.getRect(chart);
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String label) =>
        find.descendant(of: sheet, matching: find.text(label));

    Future<void> openChooser() async {
      await t.tapAt(Offset(chartRect.right - 12, chartRect.center.dy));
      await t.pumpAndSettle();
      expect(inSheet('选择训练场次'), findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.byType(LitCard)),
        findsNWidgets(3),
      );
    }

    await openChooser();
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(find.text('本场组记录'), findsNothing);

    for (final (time, reps) in [('10:30', 9), ('10:00', 8), ('11:00', 10)]) {
      await openChooser();
      expect(
        find.descendant(of: chart, matching: find.text('3')),
        findsOneWidget,
      );
      expect(inSheet('10 月 15 日 10:00'), findsNothing);
      final card = find.ancestor(
        of: inSheet('12 月 2 日 $time'),
        matching: find.byType(LitCard),
      );
      expect(t.widget<LitCard>(card).featured, isTrue);
      final touch = find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (w) => w is InkWell && w.onTap != null,
        ),
      );
      final overlay = t.widget<InkWell>(touch).overlayColor;
      expect(overlay?.resolve({WidgetState.pressed}), isNotNull);
      final bounds = t.getRect(touch);
      final press = await t.startGesture(
        Offset(bounds.left + 5, bounds.center.dy),
      );
      await t.pump(const Duration(milliseconds: 150));
      expect(inSheet('选择训练场次'), findsOneWidget);
      await press.up();
      await t.pumpAndSettle();
      expect(inSheet('本场组记录'), findsOneWidget);
      expect(inSheet('$exercise · 12 月 2 日 $time'), findsOneWidget);
      expect(inSheet('60 kg × $reps 次'), findsOneWidget);
      await t.tap(find.byTooltip('关闭'));
      await t.pumpAndSettle();
    }

    await t.tapAt(Offset(chartRect.left + 3, chartRect.center.dy));
    await t.pumpAndSettle();
    expect(inSheet('本场组记录'), findsOneWidget);
    expect(inSheet('选择训练场次'), findsNothing);
    expect(inSheet('60 kg × 6 次'), findsOneWidget);
  });

  for (final (entered, start, step, label) in [
    ('70', '65', 5.0, '70 lb'),
    ('397.08', '396.98', 0.1, '397.1 lb'),
    ('40.85', '35.85', 5.0, '40.9 lb'),
  ]) {
    testWidgets('Progress 对手输和加档记下的 $entered lb 使用相同的重量', (t) async {
      const exercise = '平板杠铃卧推';
      const pounds = GymOptions(pounds: true);
      final manual = pounds.toKg(double.parse(entered));
      final incremented = pounds.toKg(double.parse(start)) + pounds.toKg(step);
      expect(manual, isNot(incremented));
      final previous = DateTime.now().subtract(const Duration(days: 1));
      final log = MemoryLog()
        ..rows = [TrainingSet(exercise, manual, 8, previous)];
      final gym = MemoryGym()
        ..options = GymOptions(
          pounds: true,
          steps: {exercise: pounds.toKg(step)},
        );
      await t.pumpWidget(
        TrainingApp(
          log: log,
          gymStore: gym,
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();

      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      Future<void> enterWeight(String value) async {
        await tap(find.byTooltip('选择重量档位'));
        await t.enterText(find.byType(TextFormField), value);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
      }

      Finder inProgress(String label) => find.descendant(
        of: find.byType(ProgressView),
        matching: find.text(label),
      );

      await tap(find.text(exercise));
      await enterWeight(start);
      await tap(find.byTooltip('增加重量'));
      await tap(find.text('记下 ${pounds.weight(incremented)} lb × 8 次'));
      expect(log.rows.first.kg, incremented);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Progress'));
      expect(inProgress('重量新高'), findsNothing);
      expect(inProgress('$label × 8 次'), findsOneWidget);
      expect(inProgress('持平'), findsOneWidget);
      expect(inProgress('1 持平'), findsOneWidget);

      await tap(find.text(exercise));
      expect(inProgress('$label × 8 次'), findsNWidgets(3));
      await tap(find.text('记录这个动作'));
      await enterWeight(entered);
      await tap(find.byTooltip('增加次数'));
      await tap(find.byTooltip('增加次数'));
      await tap(find.text('记下 ${pounds.weight(manual)} lb × 10 次'));
      expect(log.rows.first.kg, manual);
      expect(log.rows[1].kg, incremented);
      expect(log.rows.last.kg, manual);
      expect(log.rows.first.workout, log.rows[1].workout);
      await t.pageBack();
      await t.pumpAndSettle();

      expect(inProgress('$label × 10 次'), findsOneWidget);
      expect(inProgress('$label 次数新高'), findsOneWidget);
      expect(inProgress('持平'), findsOneWidget);
      expect(inProgress('重量新高'), findsNothing);
      final chartFinder = find.byKey(
        const ValueKey('progress-chart-$exercise'),
      );
      if (chartFinder.evaluate().isEmpty) await tap(find.text(exercise));
      final chart = t.getRect(chartFinder);
      await t.tapAt(Offset(chart.right - 3, chart.center.dy));
      await t.pumpAndSettle();
      final details = find.byType(BottomSheet);
      for (final reps in [8, 10]) {
        expect(
          find.descendant(of: details, matching: find.text('$label × $reps 次')),
          findsOneWidget,
        );
      }
    });
  }

  testWidgets('从推荐记组并查看周统计、重量历史，修改器械后推荐同步更新', (t) async {
    final log = MemoryLog();
    final gym = MemoryGym();
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: gym,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label);
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      if (target.hitTestable().evaluate().isEmpty) {
        await t.drag(find.byType(ListView).first, const Offset(0, -240));
        await t.pumpAndSettle();
      }
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap('平板杠铃卧推');
    await tap('记下 20 kg × 8 次');
    expect(log.rows.single.exercise, '平板杠铃卧推');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('胸 · 1 组'), findsOneWidget);
    await tap('Week');
    expect(find.text('1 组 · 1 个训练日'), findsOneWidget);
    await tap('Progress');
    await tap('平板杠铃卧推');
    expect(
      find.descendant(
        of: find.byType(ProgressView),
        matching: find.text('20 kg × 8 次'),
      ),
      findsNWidgets(2),
    );
    await tap('My gym');
    await tap('可用器械');
    await tap('杠铃');
    await tap('保存');
    expect(gym.excluded, {'杠铃'});
    await tap('Floor');
    final ranked = TrainingOverview(
      log.rows,
      DateTime.now(),
    ).ranked(gym.excluded, {TrainingFocus.chest});
    expect(ranked.any((e) => e.name == '平板杠铃卧推'), isFalse);
    expect(find.text('平板杠铃卧推'), findsNothing);
    await tap('今天已练');
    expect(find.text('平板杠铃卧推'), findsOneWidget, reason: '本次已完成动作仍保留在训练摘要');
    await tap('完成');
    await tap('Progress');
    expect(find.text('平板杠铃卧推'), findsOneWidget);
  });
}
