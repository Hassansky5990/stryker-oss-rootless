import 'package:uuid/uuid.dart';

const _uuid = Uuid();

String newOperationId() => _uuid.v4();
