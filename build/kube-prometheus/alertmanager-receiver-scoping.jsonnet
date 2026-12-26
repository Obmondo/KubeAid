// Scopes AlertmanagerClusterFailedToSendAlerts's critical/warning split to the
// "obmondo" receiver, so a non-obmondo webhook failure doesn't page like a real
// obmondo paging failure.
//
// Without this, alertmanager_notifications_total/_failed_total only carry an
// `integration` label (webhook/email/...), not which receiver - so
// AlertmanagerClusterFailedToSendAlerts can't tell the "obmondo" webhook apart
// from any other webhook receiver on the same cluster. See
// https://github.com/prometheus/alertmanager/issues/2527.
//
// Only applies when the cluster actually has an "obmondo" receiver - otherwise
// every alert would fall into the "warning" (receiver != obmondo) bucket and
// never page anyone, silently changing behaviour for clusters not connected to
// Obmondo.
function(vars, kp)
  if std.objectHas(vars, 'connect_obmondo') && vars.connect_obmondo then {
    'alertmanager-prometheusRule': kp.alertmanager.prometheusRule {
      spec+: {
        groups: std.map(
          (
            function(group)
              if group.name == 'alertmanager.rules' then
                group {
                  rules: std.map(
                    (
                      function(rule)
                        if rule.alert == 'AlertmanagerClusterFailedToSendAlerts' && rule.labels.severity == 'critical' then
                          rule {
                            annotations+: {
                              description: 'The minimum notification failure rate to %s (%s) sent from any instance in the %s cluster is %s.' % [
                                '{{ $labels.receiver_name }}', '{{ $labels.integration }}', '{{$labels.job}}', '{{ $value | humanizePercentage }}',
                              ],
                            },
                            expr: std.strReplace(
                              std.strReplace(rule.expr, 'integration=~`.*`', 'receiver_name="obmondo"'),
                              'by (namespace,service, integration)', 'by (namespace,service, receiver_name, integration)'
                            ),
                          }
                        else if rule.alert == 'AlertmanagerClusterFailedToSendAlerts' && rule.labels.severity == 'warning' then
                          rule {
                            annotations+: {
                              description: 'The minimum notification failure rate to %s (%s) sent from any instance in the %s cluster is %s.' % [
                                '{{ $labels.receiver_name }}', '{{ $labels.integration }}', '{{$labels.job}}', '{{ $value | humanizePercentage }}',
                              ],
                            },
                            expr: std.strReplace(
                              std.strReplace(rule.expr, 'integration!~`.*`', 'receiver_name!="obmondo"'),
                              'by (namespace,service, integration)', 'by (namespace,service, receiver_name, integration)'
                            ),
                          }
                        else
                          rule
                    ),
                    group.rules
                  ),
                }
              else
                group
          ),
          kp.alertmanager.prometheusRule.spec.groups
        ),
      },
    },
  } else {}
