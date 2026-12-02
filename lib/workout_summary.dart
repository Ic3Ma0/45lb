import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'training_effects.dart';

import 'system_workout.dart';

import 'figure_picker.dart';
import 'muscle_map.dart';
import 'training_log.dart';
import 'workout.dart';

class WorkoutSummary extends StatefulWidget {
  const WorkoutSummary({
    super.key,
    required this.visits,
    this.day,
    required this.rows,
    required this.figure,
    required this.options,
  });
  final List<Workout> visits;
  final DateTime? day;
  final List<TrainingSet> rows;
  final DemoFigure figure;
  final GymOptions options;
  @override
  State<WorkoutSummary> createState() => _WorkoutSummaryState();
}

class _WorkoutSummaryState extends State<WorkoutSummary> {
  final card = GlobalKey();
  bool sharing = false;
  Future<void> share() async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      await Scrollable.ensureVisible(card.currentContext!);
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      await workoutChannel.invokeMethod('share', bytes!.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('分享卡未能打开，请重试')));
      }
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visits = widget.visits;
    final day = widget.day;
    final date = day ?? visits.single.start;
    final nextFrom = day ?? visits.single.end;
    final sets = [for (final visit in visits.reversed) ...visit.sets];
    final counts = <String, int>{};
    for (final set in sets) {
      counts.update(set.exercise, (n) => n + 1, ifAbsent: () => 1);
    }
    final best = {for (final visit in visits) ...visit.bests(widget.rows)};
    // Exclude the overnight portion of a visit and gaps between separate visits.
    int minutes = 0;
    for (final visit in visits) {
      if (day == null) {
        minutes += visit.minutes;
      } else {
        final start = visit.start.isBefore(day) ? day : visit.start;
        final tomorrow = DateTime(day.year, day.month, day.day + 1);
        final end = visit.end.isAfter(tomorrow) ? tomorrow : visit.end;
        minutes += math.max(1, end.difference(start).inMinutes);
      }
    }
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: sharing || sets.isEmpty ? null : share,
                  icon: const Icon(Icons.ios_share),
                  label: const Text('分享训练卡'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('完成'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EffectEntrance(
                    child: RepaintBoundary(
                      key: card,
                      child: AspectRatio(
                        aspectRatio: 4 / 5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xff191817),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: const Color(0xff504533)),
                            gradient: const RadialGradient(
                              center: Alignment(0, -.32),
                              radius: .85,
                              colors: [
                                Color(0xff51432d),
                                Color(0xff29251e),
                                Color(0xff191817),
                              ],
                              stops: [0, .53, 1],
                            ),
                          ),

                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Expanded(
                                  child: FittedBox(
                                    child: BodyMap(
                                      figure: widget.figure,
                                      counts: muscleCounts(
                                        sets,
                                        widget.options,
                                      ),
                                      summary: true,
                                      height: 180,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xff403821),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color(0x66c9a96e),
                                        blurRadius: 17,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    best.isEmpty
                                        ? Icons.check_circle
                                        : Icons.emoji_events,
                                    color: gold,
                                    size: 30,
                                  ),
                                ),
                                Text(
                                  sets.isEmpty ? '今天还没有训练记录' : '训练完成',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),
                                Text('${date.month} 月 ${date.day} 日 · 45 LB'),
                                if (best.isNotEmpty)
                                  Text(
                                    '个人新高 · ${best.join('、')}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: gold),
                                  ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    for (final item in [
                                      (minutes, '分钟'),
                                      (sets.length, '组'),
                                      (counts.length, '个动作'),
                                    ])
                                      Expanded(
                                        child: Card(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 9,
                                            ),
                                            child: Column(
                                              children: [
                                                Text(
                                                  '${item.$1}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .headlineSmall,
                                                ),
                                                Text(item.$2),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (sets.isNotEmpty)
                    Text(visits.length > 1 ? '今日训练' : '本次训练'),
                  for (final e in counts.entries)
                    ListTile(
                      leading: Icon(
                        best.contains(e.key)
                            ? Icons.emoji_events
                            : Icons.check_circle_outline,
                        color: gold,
                      ),
                      title: Text(e.key),
                      trailing: Text('${e.value} 组'),
                    ),
                  for (final nextDay in List.generate(
                    7,
                    (i) => (nextFrom.weekday + i) % 7 + 1,
                  ).where(widget.options.days.contains).take(1))
                    Text(
                      [
                        '下次训练日',
                        '周${'一二三四五六日'[nextDay - 1]}',
                        ?widget.options.focusOn(nextDay)?.label,
                      ].join(' · '),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
