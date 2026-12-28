# OpsBridge

OpsBridge connects Mattermost and Gitea. Install it if you use both and handle alerts in Mattermost.

## Install

[Add the Argo CD app](../Readme.md#add-an-app). The Deployment goes to the namespace in
`opsbridge.namespace` (default `monitoring`), whatever the Argo CD application says. Create a Secret named
`opsbridge-secrets` there with these keys:

| Key | Value |
| --- | --- |
| `GITEA_TOKEN` | Gitea API token |
| `MATTERMOST_BOT_TOKEN` | Token of the Mattermost bot |
| `GITEA_BASIC_USER`, `GITEA_BASIC_PASS` | Only if a proxy in front of Gitea asks for basic auth |

## Configuration

Set all of these, the defaults are examples:

```yaml
opsbridge:
  config:
    giteaUrl: https://gitea.example.com
    giteaOwner: operations
    giteaRepo: infrastructure
    mattermostUrl: https://chat.example.com
    qaChannelName: alerts-qa
    qaChannelTags: "@alice"
    defaultAlertTags: "@operations"
```

## Check it works

```bash
kubectl logs -n monitoring deploy/opsbridge
```
