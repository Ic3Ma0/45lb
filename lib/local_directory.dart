import 'dart:io';

import 'package:flutter/services.dart';

Future<Directory> localDirectory() async {
  final path = await const MethodChannel('45lb/storage')
      .invokeMethod<String>('directory');
  if (path == null) throw StateError('无法获取应用存储目录');
  return Directory(path);
}
