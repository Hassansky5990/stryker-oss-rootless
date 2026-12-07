enum EngineId {
  sandbox,
  proot,
  qemu;

  String get wireValue => name;

  String get label => switch (this) {
        EngineId.sandbox => 'App sandbox',
        EngineId.proot => 'proot userland',
        EngineId.qemu => 'QEMU virtual machine',
      };

  static EngineId fromWire(String value) => EngineId.values.firstWhere(
        (engine) => engine.name == value,
        orElse: () => EngineId.sandbox,
      );
}
