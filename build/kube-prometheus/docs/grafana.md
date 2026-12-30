# Grafana

How to log in, and all Grafana settings, are in
[Prometheus configuration](../../../docs/kubeaid/prometheus-configuration.md#grafana). For single sign-on see
[Grafana login with Keycloak](../NOTES.md).

Two related tasks are on that page as well:
[resetting the Grafana password](../../../docs/kubeaid/prometheus-configuration.md#reset-the-grafana-password) and
[the Alertmanager Secret](../../../docs/kubeaid/prometheus-configuration.md#send-alerts-somewhere) for Slack and other
receivers.

## Adding custom dashboards via GitOps

Grafana has no persistent volume, so a dashboard that exists only in the UI is gone after a restart.

1. Build the dashboard in Grafana, then export its JSON model and save it in your kubeaid-config repository, for example
   as `k8s/<cluster-name>/dashboards/my-app.json`.
2. Import it in the cluster's vars file. The path is relative to that file, and the first key is the Grafana folder:

   ```jsonnet
   grafana_dashboards: {
     'My team': {
       'my-app.json': (import 'dashboards/my-app.json'),
     },
   },
   ```

3. [Build the manifests](../../../docs/kubeaid/prometheus-configuration.md#build-the-manifests), merge them and sync the
   `kube-prometheus` app. Adding a dashboard restarts Grafana.

To change it later, edit it in Grafana, export the JSON again, overwrite the file and repeat step 3. Changes you only save
in Grafana are lost.

To ship a dashboard to every cluster, put it in a [mixin](mixins.md#add-dashboards).

## Loki data sources

If [Loki](../../../argocd-helm-charts/loki/README.md) runs in the `monitoring` namespace of the same cluster:

```jsonnet
loki: {
  enable: true,
  tenants: ['prod', 'staging'],
},
```

Each tenant gets a `loki-<tenant>` data source that queries the query-frontend directly with the tenant in
the `X-Scope-OrgID` header, so no password is needed. Without `tenants` you get one `loki` data source with
no header, for a Loki with `auth_enabled: false`.

Use `settings` to change the data source, for example the URL in Monolithic mode, which has no query-frontend:

```jsonnet
loki: {
  enable: true,
  settings: { url: 'http://loki.monitoring.svc.cluster.local:3100' },
},
```

Use `jsonData+:` in `settings` to add to `jsonData` without replacing it.

## Response compression (gzip)

Grafana can gzip its HTTP responses (the frontend JavaScript, dashboard JSON, query results) before sending
them to the browser. That saves bandwidth, and costs Grafana memory: every compressed response holds its own
gzip buffers, and opening Grafana makes the browser fetch the whole frontend in parallel. With Grafana 13,
which compresses by default, one login takes 50 to 80 MB of extra memory, enough to get the pod OOMKilled.

KubeAid therefore turns compression off (`enable_gzip = false` in the `[server]` section of `grafana.ini`).
Responses are sent uncompressed, so they are 3 to 4 times larger on the wire. The browser caches the
frontend files after the first load.

To turn it on for a cluster, set this in the cluster vars file and raise the memory limit with it:

```jsonnet
grafana_enable_gzip: true,
grafana_resources: {
  limits: { memory: '512Mi' },
  requests: { cpu: '6m', memory: '256Mi' },
},
```

## Plugins without internet access

`grafana_plugins` makes Grafana download the plugins from grafana.com at every start. In a cluster without internet access
that fails, and the plugins are missing. The build has no setting for another plugin source, so leave `grafana_plugins`
empty there.
