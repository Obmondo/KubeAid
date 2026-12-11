// Modified version if 'addMixin' ('kube-prometheus/lib/mixin.libsonnet' in
// kube-prometheus) to avoid some unnecessary repetition.
local defaults = {
  namespace: 'monitoring',
  labels: {
    prometheus: 'k8s',
  },
};

// Obmondo's alert API rejects an alert without a `summary` annotation, and the
// summary/description convention is what notification templates expect. Some
// upstream mixins (Mimir, from the Cortex mixin) only set `message`, so alerts
// without a summary get the first line of their description, or of their
// message when there is no description.
local firstLine(s) = std.split(std.stripChars(s, ' \n'), '\n')[0];

local withSummary(groups) = [
  g {
    rules: [
      if std.objectHas(rule, 'alert') then (
        local a = std.get(rule, 'annotations', {});
        local text = std.get(a, 'description', std.get(a, 'message', ''));
        if std.get(a, 'summary', '') == '' && text != ''
        then rule { annotations+: { summary: firstLine(text) } }
        else rule
      ) else rule
      for rule in g.rules
    ],
  }
  for g in groups
];

// We could do the `import` here, but if there are any errors in the import
// we'll get a stack trace pointing to this generic import statement. For
// debugging purposes it's much easier to have the stack trace to point to the
// place of the import.
function(name, obj, config)
  if std.get(config.addMixins, name, false) then
    {
      _config:: defaults + config { name: name } + std.get(config.mixin_configs, name, {}),

      local m = self,
      local mixin = obj { _config+: m._config },

      local prometheusRules = if std.objectHasAll(mixin, 'prometheusRules') || std.objectHasAll(mixin, 'prometheusAlerts') then {
        apiVersion: 'monitoring.coreos.com/v1',
        kind: 'PrometheusRule',
        metadata: {
          name: name,
          labels: m._config.labels,
          namespace: m._config.namespace,
        },
        spec: {
          local r = if std.objectHasAll(mixin, 'prometheusRules') && std.objectHas(mixin.prometheusRules, 'groups') then mixin.prometheusRules.groups else [],
          local a = if std.objectHasAll(mixin, 'prometheusAlerts') && std.objectHas(mixin.prometheusAlerts, 'groups') then mixin.prometheusAlerts.groups else [],
          groups: withSummary(a + r),
        },
      },

      local grafanaDashboards = if std.objectHasAll(mixin, 'grafanaDashboards') then (
        if std.objectHas(m._config, 'dashboardFolder') then {
          [m._config.dashboardFolder]+: mixin.grafanaDashboards,
        } else (mixin.grafanaDashboards)
      ) else null,

      prometheusRules: prometheusRules,
      grafanaDashboards: grafanaDashboards,
      name: name,
    }
