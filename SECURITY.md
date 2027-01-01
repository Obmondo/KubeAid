# Security policy

## Report a vulnerability

Please don't open a public issue.

Report it through [GitHub Security Advisories](https://github.com/Obmondo/KubeAid/security/advisories/new), or by email
to [info@obmondo.com](mailto:info@obmondo.com). Include:

- the chart or file, and the KubeAid release
- what an attacker can do, and what they need for it
- the steps or values that show the problem

A [maintainer](MAINTAINERS.md) confirms that we have it, works out the impact with you, and agrees with you on the fix
and on when to publish it.

## What it covers

This policy covers what is written in this repository: the wrapper charts in `argocd-helm-charts/`, their default
values and templates, the monitoring build and the scripts.

Report a vulnerability in an upstream application or chart to that project. If KubeAid still ships the vulnerable
version after a fix is out, open a normal issue or pull request here.

For ClusterAid, use [its own policy](https://github.com/Obmondo/ClusterAid/blob/main/SECURITY.md).

## Supported versions

Security fixes go to `master` and reach clusters with the next [release](https://github.com/Obmondo/KubeAid/releases).
There are no long-term support branches, so older releases don't get them. Before you report a problem, check that it
still exists on `master`.

To move a cluster to a new release, see
[Update the KubeAid release of a cluster](./docs/operations/update-kubeaid-argocd-apps.md).
