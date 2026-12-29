# Metal3

[Metal3](https://metal3.io) installs operating systems on physical servers from Kubernetes. You describe a server as a
`BareMetalHost` resource, and Metal3 turns it on through its BMC (the remote management controller), inspects the
hardware and writes an image to disk.

This chart installs the Bare Metal Operator, which reconciles `BareMetalHost` resources, and
[Ironic](https://docs.openstack.org/ironic/latest/), the OpenStack service that does the provisioning. It doesn't
install the Cluster API provider for Metal3, and ClusterAid doesn't use this chart.

## Install

You need:

- [`cert-manager`](../cert-manager/README.md), because TLS is on by default
- a node that can reach the BMC network. Ironic runs on the host network, and `ironicIP` is the address the servers and
  their BMCs reach it on.

Deploy it to the namespace `metal3`. The templates have that name hard-coded. See [Applications](../Readme.md) for how
to add one.

```yaml
metal3:
  global:
    ironicIP: 192.0.2.10
```

Basic authentication for Ironic is on by default. The chart generates a password for the user `ironic` and stores it in
the Secret `ironic-basic-auth`. Argo CD renders the chart without access to the cluster, so it generates a new password
each time. Tell it to leave the Secret alone, in the Application:

```yaml
spec:
  ignoreDifferences:
    - kind: Secret
      name: ironic-basic-auth
      jsonPointers:
        - /data
  syncPolicy:
    syncOptions:
      - RespectIgnoreDifferences=true
```

### Boot method

Virtual media works without further settings: Ironic tells the BMC to mount an ISO image over the management network.
The BMC must support Redfish virtual media.

PXE boot needs a provisioning network where Ironic runs the DHCP server:

```yaml
metal3:
  global:
    enable_dnsmasq: true
    enable_pxe_boot: true
    dhcpRange: 192.0.2.20,192.0.2.80
    provisioningInterface: eno1
```

### Firewall

Allow these connections. Replies follow the same path.

| From | To | Port | Used for |
|---|---|---|---|
| Ironic node | BMC | TCP 443 or 80 | Redfish |
| Ironic node | BMC | UDP 623 | IPMI |
| BMC | Ironic node | TCP 6185 (`vmediaTLSPort`) | Reads the boot ISO |
| Server | Ironic node | TCP 6385, 6185 | Ironic API, images |
| Ironic node | Server | TCP 9999 | Agent that writes the image |

PXE boot also needs, from the server to the Ironic node: UDP 67 (DHCP), UDP 69 (TFTP), UDP 4011 (ProxyDHCP), UDP 547
(DHCPv6) and TCP 6180 (images over HTTP).

## Add a server

> [!WARNING]
> Before the first installation, and each time you remove the image, Metal3 deletes the partition tables of all disks in
> the server, also of those it doesn't install to. To keep the other disks, set `automatedCleaningMode: disabled` in the
> `spec` of the `BareMetalHost` ([automated cleaning](https://book.metal3.io/bmo/automated_cleaning)). Always set
> `rootDeviceHints`, so that it installs to the right disk.

Write the resources yourself, starting from the files in [`examples/`](./examples/), and keep them next to your other
manifests in kubeaid-config. The chart has a `bmh:` value that renders them, but the `BareMetalHost` it produces has the
network data and the root disk hint in the wrong place, so neither takes effect.

1. Create a Secret in the namespace `metal3` with the keys `username` and `password` for the BMC. Store it as a
   SealedSecret.
2. Create the `BareMetalHost` from [`bmh.yaml`](./examples/bmh.yaml):

   | Field | What to set |
   |---|---|
   | `bootMACAddress` | MAC address of the network card the server boots from |
   | `bmc.address` | `redfish-virtualmedia://<bmc-ip>/redfish/v1/Systems/1`. The path after the address differs between vendors. |
   | `bmc.credentialsName` | The Secret from step 1 |
   | `rootDeviceHints.serialNumber` | Serial number of the disk to install to |
   | `image.url`, `image.checksum` | The image and its checksum, or a URL to a checksum file |

3. Create the Secrets it refers to: the network configuration for the installer
   ([`preprovisioning-networkdata.yaml`](./examples/preprovisioning-networkdata.yaml), where `ip` must be the server's
   IP address), the network configuration for the installed system
   ([`networkdata.yaml`](./examples/networkdata.yaml)), and cloud-init user data
   ([`userdata.yaml`](./examples/userdata.yaml)). They contain a root password hash, so seal them too.

Ubuntu cloud images are at <https://cloud-images.ubuntu.com>. For RHEL, download the KVM guest image (`.qcow2`) from
<https://access.redhat.com/downloads/content/rhel> and put it on a web server the machines can reach, with the output
of `sha256sum` in a file next to it.

## Check it works

```sh
kubectl -n metal3 get pods
kubectl -n metal3 get bmh -w
```

A new host goes through `registering`, `inspecting`, `preparing`, `available`, `provisioning` and `provisioned`. When
you remove its image it goes through `deprovisioning`, where cleaning runs again, back to `available`. The
[state machine](https://book.metal3.io/bmo/state_machine) describes every state.

If a host stops on the way, see [Troubleshooting](./Troubleshoot.md).
