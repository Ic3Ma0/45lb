import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/training_log.dart';

class MemoryGym extends GymStore {
  GymOptions options = const GymOptions();
  @override
  Future<GymOptions> readOptions() async => options;
  @override
  Future<void> saveOptions(GymOptions value) async {
    options = value;
  }

  Set<String> excluded = {};
  @override
  Future<Set<String>> readExcluded() async => {...excluded};
  @override
  Future<void> saveExcluded(Set<String> value) async => excluded = {...value};
}

class MemoryLog extends TrainingLog {
  List<TrainingSet> rows = [];
  @override
  Future<List<TrainingSet>> read() async => rows;
  @override
  Future<void> save(List<TrainingSet> sets) async => rows = sets;
}
