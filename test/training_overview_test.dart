import 'package:material_ui/material_ui.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';

import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  test('周与八周窗口独立，兼容旧记录，每场保留最后的工作重量', () {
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
    expect(data.visits[legacyBench]![data.today]!.kg, 20);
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

  test('器械配置保存后新实例可读回', () async {
    final dir = await Directory.systemTemp.createTemp('gym-store-');
    addTearDown(() => dir.delete(recursive: true));
    final store = GymStore(directory: dir);
    expect(await store.readExcluded(), isEmpty);
    await store.saveExcluded({'坐姿腿屈伸机', '哑铃'});
    expect(await GymStore(directory: dir).readExcluded(), {'坐姿腿屈伸机', '哑铃'});
  });

  testWidgets('Progress 展开前说明每场最后一组重量，列表和明细都显示最后一组', (t) async {
    const exercise = '平板杠铃卧推';
    final first = DateTime.now().subtract(const Duration(days: 1));
    final last = first.add(const Duration(minutes: 5));
    final finished = last.add(const Duration(minutes: 5));
    final workout = first.toIso8601String();
    TrainingSet record(double kg, int reps, DateTime time) => TrainingSet(
      exercise,
      kg,
      reps,
      time,
      workout: workout,
    ).finish(finished);
    final log = MemoryLog()..rows = [record(40, 6, last), record(60, 8, first)];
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

    final title = find.text('每场最后一组重量 · 最近 8 周');
    expect(title.hitTestable(), findsOneWidget);
    expect(find.text('记录这个动作'), findsNothing);
    expect(find.text('40 kg'), findsOneWidget);

    await t.tap(find.text(exercise));
    await t.pumpAndSettle();
    expect(find.text('记录这个动作'), findsOneWidget);
    expect(find.text('40 kg'), findsNWidgets(2));
    expect(find.text('60 kg'), findsNothing);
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
    expect(find.text('20 kg'), findsNWidgets(2));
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
