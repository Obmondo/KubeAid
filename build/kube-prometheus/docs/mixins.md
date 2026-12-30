# Mixins

A mixin is a set of Prometheus alerts, recording rules and Grafana dashboards. There are two kinds:

- Local mixins live in `mixins/` and are written in KubeAid, for example `argo-cd` and `orphan-pvc`.
- Upstream mixins are downloaded with `jb` into `libraries/<version>/vendor/`, for example `ceph` and `opensearch`.

Both are listed in the `mixins` array in `common-template.jsonnet` and switched per cluster with `addMixins`. What each
one covers and how to switch it is in
[Prometheus configuration](../../../docs/kubeaid/prometheus-configuration.md#alerts).

## Add an alert

If it fits an existing local mixin, add it to that `mixin.libsonnet` and continue with
[Test the rules](#test-the-rules). Otherwise make a new mixin.

1. Create `mixins/<name>/mixin.libsonnet`:

   ```jsonnet
   {
     prometheusAlerts+:: {
       groups+: [
         {
           name: '<name>',
           rules: [
             {
               alert: 'MyAppDown',
               expr: 'absent(up{job="my-app"} == 1)',
               'for': '10m',
               labels: { severity: 'critical' },
               annotations: {
                 summary: 'my-app has no healthy target',
                 description: 'Prometheus has not scraped my-app for 10 minutes.',
               },
             },
           ],
         },
       ],
     },
   }
   ```

   Always set `summary`. If it is missing, the build fills in the first line of `description`.

2. Add it to the `mixins` array in `common-template.jsonnet`:

   ```jsonnet
   addMixin(
     '<name>',
     (import 'mixins/<name>/mixin.libsonnet'),
     vars,
   ),
   ```

3. Add the same name to `addMixins` in `lib/default_vars.libsonnet`. Use `false` unless every cluster needs it:

   ```jsonnet
   '<name>': false,
   ```

4. Generate `prometheus.yaml` and write a test, as described next.
5. Add a row to the table in
   [Prometheus configuration](../../../docs/kubeaid/prometheus-configuration.md#switch-alert-sets-on-and-off), and the
   alert to the [alert reference](../../../docs/operations/alert-reference.md).

## Test the rules

`mixin.libsonnet` is the source. `prometheus.yaml` next to it is a generated copy that promtool can read. Never edit it
by hand. Regenerate it after every change, from the mixin's folder:

```sh
jsonnet -e '(import "mixin.libsonnet").prometheusAlerts' | gojsontoyaml > prometheus.yaml
```

Put unit tests in the same folder, with `rule_files: [prometheus.yaml]`, in a file named:

- `<alert>_test.yaml` when it tests one alert, with the alert name in snake case: `kube_hpa_maxed_out_test.yaml` for
  `KubeHpaMaxedOut`
- `tests.yaml` when it tests several alerts

CI fails on any other `.yaml` file name in a mixin folder, so that no test is skipped because of its name.

Then check the rules and run the test:

```sh
promtool check rules prometheus.yaml
promtool test rules <test-file>.yaml
```

CI does the same for every mixin. It also fails when `prometheus.yaml` is not what `mixin.libsonnet` generates, and runs
`mixtool lint --prometheus --grafana=false mixin.libsonnet`.

To see an alert fire on a test cluster, [build its manifests](../README.md#try-a-change) with the mixin switched on and
apply the one file:

```sh
kubectl apply -n monitoring -f <cluster-dir>/kube-prometheus/<name>-prometheus-rules.yaml
```

## Add dashboards

A mixin's `grafanaDashboards` go into Grafana when the mixin is on. The
[`keycloak`](../mixins/keycloak/dashboards/dashboards.libsonnet) mixin adds two dashboards that way. In its shortest form:

```jsonnet
{
  grafanaDashboards+:: {
    'my-app.json': (import 'my-app.json'),
  },
}
```

File names must be unique over all mixins. A dashboard for one cluster belongs in that cluster's vars file, see
[Grafana](grafana.md#adding-custom-dashboards-via-gitops).

## Add an upstream mixin

1. Add the download to `setup-version.sh`, after the existing ones:

   ```sh
   jb install "github.com/<org>/<repo>/<path-to-mixin>@main"
   ```

2. Run the same command in every version directory:

   ```sh
   cd build/kube-prometheus/libraries/v0.19.0
   jb install "github.com/<org>/<repo>/<path-to-mixin>@main"
   ```

   Don't delete and recreate the version instead. That also updates every other mixin that follows a branch.

3. Add it to `common-template.jsonnet` and `lib/default_vars.libsonnet` as in steps 2 and 3 of
   [Add an alert](#add-an-alert), with the vendor path as the import:

   ```jsonnet
   (import 'github.com/<org>/<repo>/<path-to-mixin>/mixin.libsonnet'),
   ```

To update one later, see [Update an upstream mixin](upgrading.md#update-an-upstream-mixin).

## Add a setting

1. Add the default to `lib/default_vars.libsonnet`, with a comment when the name doesn't say enough.
2. Use it as `vars.<name>` in `common-template.jsonnet`. If it can't have a default, read it with `std.get` or guard it
   with `std.objectHas`.
3. If a wrong value would build but fail on the cluster, add a check to `lib/validate.libsonnet` and a test to
   `tests/validate_vars_test.jsonnet`.
4. Add it to the [settings](../../../docs/kubeaid/prometheus-configuration.md#settings).

To have a namespace scraped whenever a mixin is on, add it to `scrape_namespaces` in `common-template.jsonnet`, as
`sealedsecrets` and `keycloak` do.
