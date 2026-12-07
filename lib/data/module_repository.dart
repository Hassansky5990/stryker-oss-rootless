import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/errors/app_exception.dart';
import '../models/module_definition.dart';

class ModuleRepository {
  const ModuleRepository();

  Future<List<ModuleDefinition>> loadBuiltIn() async {
    final raw = await rootBundle.loadString('assets/modules.json');
    try {
      final modules = (jsonDecode(raw) as List)
          .whereType<Map<String, Object?>>()
          .map(ModuleDefinition.fromJson)
          .where((module) => module.id.isNotEmpty && module.title.isNotEmpty)
          .toList();
      if (modules.isEmpty) throw const InvalidInputException('No valid modules were found');
      return modules;
    } on InvalidInputException {
      rethrow;
    } catch (_) {
      throw const InvalidInputException('Unable to read the built-in module catalog');
    }
  }
}
