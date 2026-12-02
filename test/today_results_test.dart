import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  testWidgets('点今日总量可查看今天所有场次的训练总结，返回仍能继续训练', (t) async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    final yesterday = midnight.subtract(const Duration(seconds: 1));
    final first = yesterday.toUtc().toIso8601String();
    final second = now.toUtc().toIso8601String();
    final log = MemoryLog()
      ..rows = [
        TrainingSet('坐姿绳索划船', 20, 10, now, workout: second),
        TrainingSet(
          '高位下拉',
          15,
          12,
          midnight,
          workout: first,
          finished: midnight,
        ),
        TrainingSet('高位下拉', 30, 9, yesterday, workout: first),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()..options = const GymOptions(pounds: true),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('胸 · 0 组'), findsOneWidget);
    expect(find.text('背 · 2 组'), findsNothing);
    expect(find.text('· 2 个动作'), findsOneWidget);
    await t.tap(find.text('今天已练'));
    await t.pumpAndSettle();
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(3)); // 两场各一分钟、两组、两个动作
    expect(find.text('1 组'), findsNWidgets(2));
    expect(find.text('分享训练卡'), findsOneWidget);
    await t.tap(find.text('完成'));
    await t.pumpAndSettle();
    expect(find.text('结束训练'), findsOneWidget);
    expect(log.rows.first.finished, isNull);
    await t.tap(find.text('热身'));
    await t.pumpAndSettle();
    expect(find.text('训练前热身'), findsOneWidget);
    expect(find.text('分享训练卡'), findsNothing);
  });
  testWidgets('当天没有记录时点卡片可查看空状态', (t) async {
    await t.pumpWidget(
      TrainingApp(
        log: MemoryLog(),
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('胸 · 0 组'), findsOneWidget);
    await t.tap(find.text('今天已练'));
    await t.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(3));
    expect(find.text('今天还没有训练记录'), findsOneWidget);
  });
}
