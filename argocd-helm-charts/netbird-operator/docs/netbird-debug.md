# Debugging NetBird cluster access

For when you have joined the mesh, but `kubectl` or a service behind a NetBird network doesn't work.

## How it fits together

The [netbird-operator chart](../) adds two kinds of peers to the mesh for each cluster:

- The cluster proxy forwards `kubectl` to the API server and passes on your NetBird user and groups. Kubernetes RBAC
  then decides what you may do.
- The network router makes services inside the cluster reachable, such as the internal Traefik.

The chart creates two NetBird groups: `k8s-<cluster>` for the cluster proxy and the cluster's network resources, and
`k8s-<cluster>-access` for the people who may reach them. A NetBird access policy connects the two. You create that
policy in the dashboard.

So a request passes two checks: the policy (is there a connection at all) and RBAC (what may you do). ClusterAid's
[NetBird VPN architecture](https://github.com/Obmondo/ClusterAid/blob/main/docs/architecture/netbird-vpn-architecture.md)
has diagrams of both.

## On your machine

1. Check the connection:

   ```sh
   netbird status -d
   netbird kubernetes list
   ```

   If the list shows your clusters, the mesh and the cluster proxies work: go to step 4. If the command fails, or a
   cluster is missing, continue with step 2.

2. Reconnect:

   ```sh
   netbird down
   netbird up --management-url https://netbird.example.com
   ```

3. If that doesn't help, remove the peer and log in again:

   ```sh
   netbird deregister
   netbird up --management-url https://netbird.example.com
   ```

4. Write the kubeconfig again and see who the cluster thinks you are:

   ```sh
   netbird kubernetes write-kubeconfig <cluster-name>
   kubectl --context <cluster-name> auth whoami
   ```

   `Groups` lists your NetBird groups. If one is missing, ask your NetBird admin. With JWT group sync the groups come
   from Keycloak, so the admin adds you there, and you log in again.

   `write-kubeconfig` can fail with `lookup <address>.in-addr.arpa. ... no such host`. That is also an access problem:
   ask the admin to check your access to the cluster, as described below.

5. If the groups are right and `kubectl` answers `Forbidden`, the mesh works and RBAC is what's missing. See
   [in the cluster](#in-the-cluster).

6. Restart your machine. This has helped in cases where everything else was correct.

## In the NetBird dashboard

These steps need an admin.

1. Under **Access Control > Policies**, find the policy for the cluster and check that it is on.

   ![Policies in the NetBird dashboard](./images/netbird-access-control-policies.png)

2. Open the policy. **Sources** must contain a group the user is in. The direction should be one way, from the people to
   the cluster.

3. Check that **Destinations** contains the cluster's group. Groups are listed under **Team > Groups**, and
   network resources under **Networks**.

4. If you can't tell which policy causes the problem, turn them off one at a time and run `netbird kubernetes list`
   after each change. Turn each one on again before the next.

5. Under **Networks**, find the cluster's network. **Routing Peers** must show its network router.

   ![Networks in the NetBird dashboard](./images/netbird-networks.png)

6. Open the network router. Its group must be the one its network expects.

   ![Network router in the NetBird dashboard](./images/netbird-network-router-peer.png)

7. Under **Peers > Servers**, the cluster proxies and the network router should be connected. There are three
   cluster proxy peers for each cluster by default.

   ![Cluster proxies in the NetBird dashboard](./images/netbird-servers-clusterproxy.png)

## In the cluster

You need another way in if the mesh is down, such as SSH to a control plane node.

1. Check that the operator, the cluster proxy and the network router run:

   ```sh
   kubectl -n netbird get pods
   kubectl -n netbird get clusterproxy,networkrouter
   ```

   The operator can't start without the Secret `netbird-mgmt-api-key`, whose key `NB_API_KEY` holds a NetBird API token.

2. Read the logs of the Pod that has a problem:

   ```sh
   kubectl -n netbird logs <pod>
   ```

3. For `Forbidden`, check what a group may do:

   ```sh
   kubectl auth can-i --list --as=test --as-group=<netbird-group>
   ```

   The bindings come from `clusterProxy.rbac` in the values. ClusterAid fills it from `cluster.netbird.clusterProxy.rbac`.

## Cross-cluster requests get a 404

This happened with fluent-bit on `cluster-b` pushing logs to Loki on `cluster-a` through a `networkEgresses` entry.
The fluent-bit pods stayed `0/1` and every push failed with `loki.cluster-a.example.com:443, HTTP status=404`.

The network router on `cluster-b` had been recreated, so NetBird gave it a new network and group. The
`cluster-a.example.com` DNS zone was still distributed to the old group only. The router fell back to public DNS
and resolved `traefik-internal.traefik.cluster-a.example.com` to the public ingress IP, which has no internal routes
and answers 404.

Check what the router resolves from `cluster-b`. It should print `cluster-a`'s internal traefik IP:

```sh
kubectl --context cluster-b -n netbird exec deploy/networkrouter-cluster-b -c netbird -- \
  nslookup traefik-internal.traefik.cluster-a.example.com
```

To fix it in the NetBird admin UI:

1. Get the current network ID of `cluster-b`'s router:

   ```sh
   kubectl --context cluster-b -n netbird get networkrouter cluster-b -o jsonpath='{.status.networkID}'
   ```

   Find that network under **Networks** and copy its router group (`networkrouter-cluster-b`).
2. Under **DNS > Zones**, open `cluster-a.example.com` and add that group to **Distribution groups**.
3. Add the same group as a source on the policy for `cluster-a`'s traefik resource, if it isn't there.

Run the `nslookup` again. Once it returns the internal IP, fluent-bit sends its buffered logs and goes `1/1`.

Zones only resolve for peers in their distribution groups, see
[Custom Zones](https://docs.netbird.io/manage/dns/custom-zones). How a NetworkRouter creates its network is in
[Routing Peer](https://docs.netbird.io/manage/integrations/kubernetes/routing-peer).
