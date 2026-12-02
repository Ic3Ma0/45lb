import 'dart:collection';
import 'dart:math' as math;

import 'exercise_catalog.dart';
import 'muscle_map.dart';
import 'workout.dart';
import 'gym_equipment.dart';
import 'training_log.dart';

DateTime trainingDay(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month, local.day);
}

enum ProgressRecord { weight, reps }

/// Compares stored kilograms for Progress. A difference of up to one microgram
/// is treated as arithmetic noise without putting weights into rounding buckets.
int compareProgressWeight(double a, double b) =>
    (a - b).abs() <= 1e-9 ? 0 : a.compareTo(b);

int? _bestRepsAt(SplayTreeMap<double, int> history, double kg) {
  var highest = history[kg];
  for (final next in [history.lastKeyBefore, history.firstKeyAfter]) {
    for (
      var neighbor = next(kg);
      neighbor != null && compareProgressWeight(neighbor, kg) == 0;
      neighbor = next(neighbor)
    ) {
      final reps = history[neighbor]!;
      if (highest == null || reps > highest) highest = reps;
    }
  }
  return highest;
}

class ProgressVisit {
  const ProgressVisit(
    this.date,
    this.sets,
    this.best,
    this.weightKg,
    this.record,
  );

  final DateTime date;
  final List<TrainingSet> sets;
  final TrainingSet best;
  final double weightKg;
  final ProgressRecord? record;
}

class TrainingOverview {
  TrainingOverview(
    List<TrainingSet> records,
    DateTime now, [
    this.options = const GymOptions(),
  ]) : today = trainingDay(now) {
    final weekStart = DateTime(today.year, today.month, today.day - 6);
    final recent = <TrainingSet>[];
    final categories = {
      for (final e in catalog) e.name: guideCategory(e),
      legacyBench: GuideCategory.chest,
    };
    for (final set in records) {
      if (set.time.isAfter(now)) continue;
      final day = trainingDay(set.time);
      if (day.isBefore(weekStart)) continue;
      recent.add(set);
      if (day == today) (todayExercises[set.exercise] ??= []).add(set);
      setsPerDay.update(day, (n) => n + 1, ifAbsent: () => 1);
      final group = categories[set.exercise];
      if (group != null) {
        setsPerGroup.update(group, (n) => n + 1, ifAbsent: () => 1);
      } else {
        unclassified++;
      }
    }
    for (final exercise in exerciseChoices(todayExercises.keys)) {
      final sets = todayExercises[exercise.name];
      if (sets == null) continue;
      final custom = options.custom[exercise.name];
      final focus = primaryMuscle(
        custom == null
            ? exercise
            : Exercise(exercise.name, custom.region, '自定义'),
      )?.floorFocus;
      if (focus != null) {
        todaySetsByFocus[focus] = (todaySetsByFocus[focus] ?? 0) + sets.length;
      }
    }
    coverage = muscleCounts(recent, options);
    final progressStart = DateTime(today.year, today.month, today.day - 55);
    final workouts = Workout.group(records.where((s) => !s.time.isAfter(now)))
      ..sort((a, b) => a.start.compareTo(b.start));
    final priorWeight = <String, double>{};
    final priorReps = <String, SplayTreeMap<double, int>>{};
    for (final workout in workouts) {
      final date = workout.sets.first.workout == null
          ? trainingDay(workout.start)
          : workout.start.toLocal();
      final byExercise = <String, List<TrainingSet>>{};
      for (final set in workout.sets) {
        (byExercise[set.exercise] ??= []).add(set);
      }
      for (final MapEntry(key: name, value: sets) in byExercise.entries) {
        final kg = sets.map((set) => set.kg).reduce(math.max);
        final repsByWeight = priorReps.putIfAbsent(name, SplayTreeMap.new);
        if (!date.isBefore(progressStart)) {
          final best = sets
              .where((set) => compareProgressWeight(set.kg, kg) == 0)
              .reduce((a, b) => b.reps > a.reps ? b : a);
          final weight = priorWeight[name];
          final reps = _bestRepsAt(repsByWeight, kg);
          final record = weight != null && compareProgressWeight(kg, weight) > 0
              ? ProgressRecord.weight
              : reps != null && best.reps > reps
              ? ProgressRecord.reps
              : null;
          (visits[name] ??= []).add(
            ProgressVisit(date, sets, best, kg, record),
          );
        }
        // Compare against earlier sessions, including sets outside the chart window.
        priorWeight.update(
          name,
          (weight) => math.max(weight, kg),
          ifAbsent: () => kg,
        );
        for (final set in sets) {
          if (set.reps > (repsByWeight[set.kg] ?? -1)) {
            repsByWeight[set.kg] = set.reps;
          }
        }
      }
    }
  }
  late final Map<Muscle, double> coverage;
  final GymOptions options;
  final DateTime today;
  final todayExercises = <String, List<TrainingSet>>{};
  final todaySetsByFocus = <TrainingFocus, int>{};
  final setsPerDay = <DateTime, int>{};
  final setsPerGroup = <GuideCategory, int>{};
  final visits = <String, List<ProgressVisit>>{};
  int unclassified = 0;

  List<Exercise> ranked(
    Set<String> excluded,
    Set<TrainingFocus>? scope, {
    Muscle? muscle,
  }) {
    final all = [
      ...catalog,
      for (final e in options.custom.entries)
        Exercise(e.key, e.value.region, '自定义'),
    ];
    final candidates = all.where((e) {
      if (options.custom.containsKey(e.name) && excluded.contains(e.name)) {
        return false;
      }
      final primary = primaryMuscle(e);
      if (muscle != null && primary != muscle) return false;
      if (scope != null && !scope.contains(primary?.floorFocus)) return false;
      return !requiredEquipment(e).any(excluded.contains);
    }).toList();
    double count(Exercise e) {
      final m = primaryMuscle(e);
      return m == null ? 1 : (coverage[m] ?? 0) / m.target;
    }

    candidates.sort((a, b) {
      final balance = count(a).compareTo(count(b));
      if (balance != 0) return balance;
      final aRecent = visits[a.name]?.length ?? 0;
      final bRecent = visits[b.name]?.length ?? 0;
      final familiar = bRecent.compareTo(aRecent);
      return familiar != 0
          ? familiar
          : all.indexOf(a).compareTo(all.indexOf(b));
    });
    final distinct = <Muscle?>{};
    final picks = candidates
        .where((e) => distinct.add(primaryMuscle(e)))
        .take(3)
        .toList();
    return [...picks, ...candidates.where((e) => !picks.contains(e))];
  }
}
