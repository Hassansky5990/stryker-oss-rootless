enum ModuleCategory { network, web, system }

enum ModuleKind {
  deviceAudit,
  hostDiscovery,
  portScan,
  webInspect,
  workspaceAudit,
  terminal,
  remoteSensor,
}

enum ModuleRisk { low, medium }

extension ModuleCategoryX on ModuleCategory {
  String get label => switch (this) {
        ModuleCategory.network => 'Network',
        ModuleCategory.web => 'Web',
        ModuleCategory.system => 'System',
      };
}

extension ModuleKindX on ModuleKind {
  String get wireValue => switch (this) {
        ModuleKind.deviceAudit => 'device_audit',
        ModuleKind.hostDiscovery => 'host_discovery',
        ModuleKind.portScan => 'port_scan',
        ModuleKind.webInspect => 'web_inspect',
        ModuleKind.workspaceAudit => 'workspace_audit',
        ModuleKind.terminal => 'terminal',
        ModuleKind.remoteSensor => 'remote_sensor',
      };

  static ModuleKind fromWire(String value) => ModuleKind.values.firstWhere(
        (kind) => kind.wireValue == value,
        orElse: () => ModuleKind.deviceAudit,
      );
}

class ModuleDefinition {
  const ModuleDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.kind,
    required this.risk,
    required this.targetRequired,
  });

  final String id;
  final String title;
  final String description;
  final ModuleCategory category;
  final ModuleKind kind;
  final ModuleRisk risk;
  final bool targetRequired;

  String get riskLabel => risk == ModuleRisk.low ? 'Passive' : 'Active';

  factory ModuleDefinition.fromJson(Map<String, Object?> json) {
    return ModuleDefinition(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled module',
      description: json['description'] as String? ?? '',
      category: ModuleCategory.values.firstWhere(
        (category) => category.name == json['category'],
        orElse: () => ModuleCategory.system,
      ),
      kind: ModuleKindX.fromWire(json['kind'] as String? ?? 'device_audit'),
      risk: json['risk'] == 'medium' ? ModuleRisk.medium : ModuleRisk.low,
      targetRequired: json['targetRequired'] == true,
    );
  }
}
