import 'package:uuid/uuid.dart';

final _uuid = Uuid();

String newOperationId() => _uuid.v4();
