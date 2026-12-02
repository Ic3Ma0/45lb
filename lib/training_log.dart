import 'dart:convert';
import 'dart:io';

import 'local_directory.dart';
import 'exercise_catalog.dart';

class TrainingSet {
  TrainingSet(
    String name,
    this.kg,
    this.reps,
    this.time, {
    this.workout,
    this.finished,
    this.targetSets,
    this.eventId,
  }) : exercise = exerciseName(name);
  final String exercise;
  final double kg;
  final int reps;
  final DateTime time;
  final String? workout, eventId;
  final DateTime? finished;
  final int? targetSets;
  TrainingSet finish(DateTime at) => TrainingSet(
    exercise,
    kg,
    reps,
    time,
    workout: workout,
    finished: at,
    targetSets: targetSets,
    eventId: eventId,
  );

  TrainingSet correct(double weight, int count) => TrainingSet(
    exercise,
    weight,
    count,
    time,
    workout: workout,
    finished: finished,
    targetSets: targetSets,
    eventId: eventId,
  );

  String get weight =>
      kg == kg.truncateToDouble() ? kg.toInt().toString() : kg.toString();
  String get summary => '$weight kg × $reps 次';

  Map<String, Object> toJson() => {
    'exercise': exercise,
    'kg': kg,
    'reps': reps,
    'time': time.toUtc().toIso8601String(),
    'workout': ?workout,
    if (finished != null) 'finished': finished!.toUtc().toIso8601String(),
    'targetSets': ?targetSets,
    'eventId': ?eventId,
  };
  factory TrainingSet.fromJson(Map<String, dynamic> data) => TrainingSet(
    data['exercise'] as String,
    (data['kg'] as num).toDouble(),
    data['reps'] as int,
    DateTime.parse(data['time'] as String).toLocal(),
    workout: data['workout'],
    finished: DateTime.tryParse(data['finished'] ?? '')?.toLocal(),
    targetSets: data['targetSets'],
    eventId: data['eventId'],
  );
}

class TrainingLog {
  const TrainingLog({this.directory});
  final Directory? directory;
  Future<File> _file() async {
    final dir = directory ?? await localDirectory();
    return File('${dir.path}/training-sets-v1.json');
  }

  Future<List<TrainingSet>> read() async {
    final file = await _file();
    final raw = await file.exists()
        ? jsonDecode(await file.readAsString()) as List
        : [];
    final rows = raw
        .map((r) => TrainingSet.fromJson(r as Map<String, dynamic>))
        .toList();
    final seen = rows.map((s) => s.eventId).whereType<String>().toSet();
    final inbox = Directory('${file.parent.path}/lock-sets');
    if (await inbox.exists()) {
      await for (final entry in inbox.list()) {
        if (entry is! File || !entry.path.endsWith('.json')) continue;
        final row = TrainingSet.fromJson(
          jsonDecode(await entry.readAsString()),
        );
        if (seen.add(row.eventId!)) rows.add(row);
      }
    }
    return rows..sort((a, b) => b.time.compareTo(a.time));
  }

  Future<void> save(List<TrainingSet> sets) async {
    final file = await _file();
    final pending = File('${file.path}.tmp');
    await pending.writeAsString(
      jsonEncode(sets.map((s) => s.toJson()).toList()),
      flush: true,
    );
    await pending.rename(file.path);
    // Notification actions are independent files until their exact event is in the log.
    for (final id in sets.map((s) => s.eventId).whereType<String>().toSet()) {
      if (!RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(id)) continue;
      final event = File('${file.parent.path}/lock-sets/$id.json');
      try {
        if (await event.exists()) await event.delete();
      } on FileSystemException {
        /* Already committed; read() deduplicates by ID. */
      }
    }
  }
}
