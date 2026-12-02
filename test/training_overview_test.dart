import 'package:material_ui/material_ui.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/progress_view.dart';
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
