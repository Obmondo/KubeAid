// Some alerts of the upstream Mimir mixin pick their pods by container name
// alone. Loki names its containers the same way (distributor, ingester,
// compactor), and so does the Prometheus Operator's Alertmanager, so those
// alerts can fire for pods that are not Mimir's. MimirDistributorGcUsesTooMuchCpu,
// for example, fires for Loki's distributor when both run in one namespace.
//
// This keeps the alerts below to pods with "mimir" in their name. The
// mimir-distributed chart names its pods that way by default, but a
// nameOverride or fullnameOverride without "mimir" stops these alerts from
// firing. MimirIngesterRestarts needs no change: upstream already joins it per
// pod with cortex_build_info.
local alerts = [
  'MimirAlertmanagerAllocatingTooMuchMemory',
  'MimirAllocatingTooMuchMemory',
  'MimirCompactorOOMKilled',
  'MimirDistributorGcUsesTooMuchCpu',
];

{
  onlyMimirPods(groups):: [
    group {
      rules: [
        if std.member(alerts, std.get(rule, 'alert', '')) then
          rule { expr: std.strReplace(rule.expr, '{container', '{pod=~".*mimir.*", container') }
        else rule
        for rule in group.rules
      ],
    }
    for group in groups
  ],
}
