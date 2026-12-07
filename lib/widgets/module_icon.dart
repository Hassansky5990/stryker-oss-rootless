import 'package:flutter/material.dart';

import '../models/module_definition.dart';

IconData moduleIcon(ModuleKind kind) => switch (kind) {
      ModuleKind.deviceAudit => Icons.phone_android,
      ModuleKind.hostDiscovery => Icons.lan_outlined,
      ModuleKind.portScan => Icons.settings_ethernet,
      ModuleKind.webInspect => Icons.language,
      ModuleKind.workspaceAudit => Icons.folder_open,
      ModuleKind.terminal => Icons.terminal,
      ModuleKind.remoteSensor => Icons.sensors,
    };
