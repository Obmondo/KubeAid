# Troubleshooting Metal3

Start with the host. The `ERROR` column and the events usually name the cause:

```sh
kubectl -n metal3 get bmh
kubectl -n metal3 describe bmh <host>
```

Then read the logs of the operator and of Ironic:

```sh
kubectl -n metal3 logs deploy/baremetal-operator-controller-manager
kubectl -n metal3 logs deploy/metal3-metal3-ironic -c ironic
```

Ironic's name is `metal3-metal3-ironic` when the Application is named `metal3`.

| The host is stuck in | Check |
|---|---|
| `registering` | The BMC address, the credentials Secret, and that the Ironic node reaches the BMC |
| `inspecting` | That the BMC can read the boot ISO from port 6185, and that the server gets a network address |
| `provisioning` | That the server reaches the image URL, and that the checksum matches |

The [firewall table](./README.md#firewall) lists the ports.

## Ask the BMC over Redfish

These commands talk to the server's BMC without Metal3. They show whether the address and credentials work. Paths differ
between vendors: `Systems/1` and `Managers/1` may have other names. List them with
`https://<bmc-ip>/redfish/v1/Systems` and `https://<bmc-ip>/redfish/v1/Managers`.

```sh
export BMC=https://<bmc-ip>
export BMC_AUTH='<user>:<password>'
```

State of the server, and its power state only:

```sh
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Systems/1" | jq
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Systems/1" | jq .PowerState
```

Power on. Use `ForceOff` to cut the power:

```sh
curl -k -u "$BMC_AUTH" -X POST -H 'Content-Type: application/json' \
  "$BMC/redfish/v1/Systems/1/Actions/ComputerSystem.Reset" \
  -d '{"ResetType": "On"}'
```

Boot from the network once. Use `Hdd` to boot from disk:

```sh
curl -k -u "$BMC_AUTH" -X PATCH -H 'Content-Type: application/json' \
  "$BMC/redfish/v1/Systems/1" \
  -d '{"Boot": {"BootSourceOverrideTarget": "Pxe", "BootSourceOverrideEnabled": "Once"}}'
```

Virtual media: list the devices, insert an image, eject it. This tests whether the BMC supports it at all:

```sh
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Managers/1/VirtualMedia" | jq

curl -k -u "$BMC_AUTH" -X POST -H 'Content-Type: application/json' \
  "$BMC/redfish/v1/Managers/1/VirtualMedia/CD/Actions/VirtualMedia.InsertMedia" \
  -d '{"Image": "http://images.example.com/image.iso", "Inserted": true, "WriteProtected": true}'

curl -k -u "$BMC_AUTH" -X POST -H 'Content-Type: application/json' \
  "$BMC/redfish/v1/Managers/1/VirtualMedia/CD/Actions/VirtualMedia.EjectMedia" -d '{}'
```

Processors, memory and disks. The disk serial number for `rootDeviceHints` is in the storage output:

```sh
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Systems/1/Processors" | jq
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Systems/1/Memory" | jq
curl -k -u "$BMC_AUTH" "$BMC/redfish/v1/Systems/1/Storage" | jq
```

### Servers without Redfish

Use IPMI for older hardware. Virtual media isn't available then, so the server has to boot over PXE:

```yaml
spec:
  bmc:
    address: ipmi://<bmc-ip>
    credentialsName: server1-bmc-credentials
```

## Ask Ironic

The Bare Metal Operator owns the nodes in Ironic. Use the API to read their state. Changes you make there are
overwritten, or leave the host and Ironic disagreeing, so change the `BareMetalHost` instead.

Read the password and set up the call:

```sh
export IRONIC=https://<ironic-ip>:6385
export IRONIC_AUTH="$(kubectl -n metal3 get secret ironic-basic-auth -o jsonpath='{.data.username}' | base64 -d):$(
  kubectl -n metal3 get secret ironic-basic-auth -o jsonpath='{.data.password}' | base64 -d)"

ironic() {
  curl -sk -u "$IRONIC_AUTH" -H 'X-OpenStack-Ironic-API-Version: latest' "$@"
}
```

The version header matters. Without it Ironic answers as its oldest API version and leaves out newer fields.

List the nodes, then look at one. `last_error` has the reason a step failed:

```sh
ironic "$IRONIC/v1/nodes" | jq '.nodes[] | {name, uuid, provision_state, power_state}'
ironic "$IRONIC/v1/nodes/<node-uuid>" | jq '{provision_state, last_error, driver_info, instance_info}'
ironic "$IRONIC/v1/nodes/<node-uuid>/states" | jq
```

Hardware found by inspection. The operator also stores it in the cluster:

```sh
ironic "$IRONIC/v1/nodes/<node-uuid>/inventory" | jq
kubectl -n metal3 get hardwaredata <host> -o yaml
```

### Power

The operator sets the power state back to `spec.online` of the host. To keep a server off, change it there:

```sh
kubectl -n metal3 patch bmh <host> --type merge -p '{"spec": {"online": false}}'
```

To reboot a `provisioned` host, annotate it. The operator removes the annotation when the power is back:

```sh
kubectl -n metal3 annotate bmh <host> reboot.metal3.io=""
```

### Inspect again

After you change the hardware, set this annotation. It is ignored unless the host is `available`:

```sh
kubectl -n metal3 annotate bmh <host> inspect.metal3.io=""
```
