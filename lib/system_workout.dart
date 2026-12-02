import 'package:flutter/services.dart';

import 'workout.dart';

const workoutChannel = MethodChannel('45lb/workout');
Future<void> configureReminders(GymOptions options) async {
  await workoutChannel.invokeMethod('reminders', {
    'days': options.remind ? options.days.toList() : <int>[],
  });
}

Future<void> requestWorkoutNotifications() async {
  await workoutChannel.invokeMethod('permission');
}

Future<void> clearLockSet() async => workoutChannel.invokeMethod('clearLock');
