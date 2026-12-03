import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'training_effects.dart';

import 'gym_equipment.dart';
import 'figure_picker.dart';
import 'pose_demo.dart';
import 'exercise_catalog.dart';
import 'muscle_map.dart';
import 'training_overview.dart';
import 'training_log.dart';
import 'workout.dart';

class ProgressView extends StatefulWidget {
  const ProgressView({
    super.key,
    required this.data,
    required this.figure,
    required this.options,
    required this.rows,
    required this.onTrain,
  });
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final List<TrainingSet> rows;
  final ValueChanged<String> onTrain;
  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView> {
  String filter = '全部';
  String? open;

  String _weight(double kg, [Map<double, String>? labels]) =>
      labels?[kg] ?? '${widget.options.weight(kg)} ${widget.options.unit}';

  Map<double, String> _weightLabels(List<ProgressVisit> visits) {
    final weights = {
      for (final visit in visits)
        for (final set in visit.sets) set.kg,
    }.toList()..sort((a, b) => b.compareTo(a));
    final labels = <double, String>{};
    double? previous;
    var label = '';
    for (final kg in weights) {
      // Keep equivalent neighbors on one side of a display rounding boundary.
      // This map is only used to format labels, never to compare records.
      if (previous == null || compareProgressWeight(kg, previous) != 0) {
        label = _weight(kg);
      }
      labels[kg] = label;
      previous = kg;
    }
    return labels;
  }

  String _setLabel(TrainingSet set, Map<double, String> labels) =>
      '${_weight(set.kg, labels)} × ${set.reps} 次';

  String? _recordLabel(ProgressVisit visit, Map<double, String> labels) =>
      switch (visit.record) {
        ProgressRecord.weight => '重量新高',
        ProgressRecord.reps => '${_weight(visit.best.kg, labels)} 次数新高',
        null => null,
      };

  String _dateLabel(ProgressVisit visit) {
    final date = visit.date;
    final day = '${date.month} 月 ${date.day} 日';
    if (visit.sets.first.workout == null) return day;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day $hour:$minute';
  }

  String _lastChange(List<double> values) {
    if (values.length == 1) return '仅 1 场';
    final previous = values[values.length - 2];
    final current = values.last;
    if (compareProgressWeight(current, previous) == 0) return '持平';
    if (previous == 0) return '上升';
    return '${current > previous ? '+' : ''}${((current / previous - 1) * 100).round()}%';
  }

  void _showVisit(
    String name,
    ProgressVisit visit,
    Map<double, String> labels,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '本场组记录',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text('$name · ${_dateLabel(visit)}'),
            for (final (index, set) in visit.sets.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('第 ${index + 1} 组'),
                trailing: Text(_setLabel(set, labels)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final history = widget.data.visits.entries.map((e) {
      final days = [for (final visit in e.value) visit.date];
      final values = [for (final visit in e.value) visit.weightKg];
      final change = compareProgressWeight(values.last, values.first);
      final labels = _weightLabels(e.value);
      return (
        name: e.key,
        visits: e.value,
        days: days,
        values: values,
        labels: labels,
        record: _recordLabel(e.value.last, labels),
        state: days.length == 1
            ? '首次'
            : change > 0
            ? '上升'
            : change < 0
            ? '回调'
            : '持平',
      );
    }).toList()..sort((a, b) => b.days.last.compareTo(a.days.last));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('每场最重一组 · 最近 8 周'),
        const Text('同重取次数最多的一组'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 5,
          children: [
            for (final f in ['上升', '持平', '回调'])
              ChoiceChip(
                label: Text('${history.where((e) => e.state == f).length} $f'),
                selected: filter == f,
                onSelected: (_) =>
                    setState(() => filter = filter == f ? '全部' : f),
              ),
          ],
        ),
        TextButton(
          onPressed: () => setState(() => filter = '全部'),
          child: Text('查看全部 ${history.length} 个动作'),
        ),
        if (history.isEmpty)
          const Text('记下第一组后，这里会显示这个动作的重量变化。')
        else if (!history.any((e) => filter == '全部' || e.state == filter))
          Text('近 8 周没有$filter的动作'),
        for (final e in history.where(
          (e) => filter == '全部' || e.state == filter,
        ))
          LitCard(
            featured: open == e.name,
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  leading: Builder(
                    builder: (_) {
                      final entry = catalog
                          .where((x) => x.name == e.name)
                          .firstOrNull;
                      final id = entry == null ? null : equipmentImage(entry);
                      final asset =
                          exerciseThumbnail(e.name, widget.figure) ??
                          (id == null
                              ? null
                              : 'assets/equipment-clay/list/$id.webp');
                      return SizedBox(
                        width: 38,
                        child: asset == null
                            ? const Icon(Icons.fitness_center)
                            : Image.asset(asset, fit: BoxFit.contain),
                      );
                    },
                  ),
                  title: Text(e.name),
                  isThreeLine: e.record != null,
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_setLabel(e.visits.last.best, e.labels)),
                      if (e.record case final label?)
                        Text(label, style: const TextStyle(color: gold)),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 36,
                        height: 18,
                        child: CustomPaint(painter: _Chart(e.values)),
                      ),
                      const SizedBox(width: 6),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _lastChange(e.values),
                            style: const TextStyle(color: gold),
                          ),
                          if (e.values.length > 1)
                            Text(
                              '较上场',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                        ],
                      ),
                    ],
                  ),
                  onTap: () =>
                      setState(() => open = open == e.name ? null : e.name),
                ),
                if (open == e.name)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('${e.days.length} 次训练 · 每场最重一组的重量'),
                        Builder(
                          builder: (_) {
                            final active = Workout.active(
                              widget.rows,
                              DateTime.now(),
                            );
                            if (active?.counts.containsKey(e.name) == true) {
                              return const Text('本场记录中 · 结束训练后更新下次建议');
                            }
                            final advice = loadAdvice(
                              e.name,
                              widget.rows,
                              options,
                            );
                            return Text(
                              '下次起始建议 · ${_weight(advice.kg, e.labels)} · ${advice.status}',
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          key: ValueKey('progress-chart-${e.name}'),
                          height: 82,
                          child: LayoutBuilder(
                            builder: (_, constraints) =>
                                TweenAnimationBuilder<double>(
                                  key: ValueKey(e.name),
                                  tween: Tween(begin: 0, end: 1),
                                  duration: effectDuration(context, 850),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, t, _) {
                                    final chart = _Chart(
                                      e.values,
                                      grid: true,
                                      dates: e.days,
                                      reveal: t,
                                    );
                                    final size = constraints.biggest;
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      excludeFromSemantics: true,
                                      onTapUp: (tap) {
                                        final point = chart.pointNear(
                                          size,
                                          tap.localPosition,
                                        );
                                        if (point != null) {
                                          _showVisit(
                                            e.name,
                                            e.visits[point],
                                            e.labels,
                                          );
                                        }
                                      },
                                      child: CustomPaint(painter: chart),
                                    );
                                  },
                                ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${e.days.first.month}/${e.days.first.day}'),
                            Text('${e.days.last.month}/${e.days.last.day}'),
                          ],
                        ),
                        const Text('点圆点或下方场次查看各组'),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.fitness_center),
                            label: const Text('记录这个动作'),
                            onPressed: () => widget.onTrain(e.name),
                          ),
                        ),
                        for (final visit in e.visits.reversed)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_dateLabel(visit)),
                            subtitle: Text(
                              [
                                _setLabel(visit.best, e.labels),
                                ?_recordLabel(visit, e.labels),
                              ].join(' · '),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _showVisit(e.name, visit, e.labels),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Chart extends CustomPainter {
  const _Chart(this.values, {this.grid = false, this.dates, this.reveal = 1});
  final List<double> values;
  final bool grid;
  final double reveal;
  final List<DateTime>? dates;

  List<Offset> points(Size s) {
    final low = values.reduce(math.min), high = values.reduce(math.max);
    final flat = compareProgressWeight(high, low) == 0;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final fraction = values.length == 1
          ? 0.5
          : dates == null
          ? i / (values.length - 1)
          : dates![i].difference(dates!.first).inMicroseconds /
                math.max(
                  1,
                  dates!.last.difference(dates!.first).inMicroseconds,
                );
      points.add(
        Offset(
          2 + fraction * (s.width - 4),
          flat
              ? s.height / 2
              : 3 + (high - values[i]) / (high - low) * (s.height - 6),
        ),
      );
    }
    return points;
  }

  int? pointNear(Size size, Offset tap) {
    int? nearest;
    var bestDistance = 24.0 * 24;
    for (final (i, point) in points(size).indexed) {
      if (point.dx > size.width * reveal) continue;
      final distance = (tap - point).distanceSquared;
      if (distance < bestDistance) {
        nearest = i;
        bestDistance = distance;
      }
    }
    return nearest;
  }

  @override
  void paint(Canvas c, Size s) {
    if (grid) {
      final rule = Paint()..color = Colors.white12;
      for (var i = 0; i <= 3; i++) {
        c.drawLine(
          Offset(0, i * (s.height - 1) / 3),
          Offset(s.width, i * (s.height - 1) / 3),
          rule,
        );
      }
    }
    final p = Paint()
      ..color = gold
      ..strokeWidth = grid ? 2 : 1.4;
    final path = Path();
    final chartPoints = points(s);
    Offset? prev;
    for (final point in chartPoints) {
      if (prev != null) {
        final corner = Offset(point.dx, prev.dy);
        path.lineTo(corner.dx, corner.dy);
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      prev = point;
    }
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, s.width * reveal, s.height));
    if (grid && chartPoints.length > 1) {
      final area = Path.from(path)
        ..lineTo(chartPoints.last.dx, s.height)
        ..lineTo(chartPoints.first.dx, s.height)
        ..close();
      c.drawPath(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x36d8b776), Color(0x00d8b776)],
          ).createShader(Offset.zero & s),
      );
    }
    p.style = PaintingStyle.stroke;
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (grid ? 4 : 2)
        ..color = const Color(0x77c9a96e)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.drawPath(path, p);
    p.style = PaintingStyle.fill;
    for (final point in chartPoints) {
      c.drawCircle(point, grid ? 2.4 : 1.2, p);
    }
    if (grid) {
      c.drawCircle(
        chartPoints.last,
        6,
        Paint()
          ..color = const Color(0x99d8b776)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      c.drawCircle(chartPoints.last, 3, Paint()..color = brassHighlight);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.values != values ||
      old.grid != grid ||
      old.reveal != reveal ||
      old.dates != dates;
}
