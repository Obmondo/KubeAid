# GitLab access token

A token lets Argo CD or a CI job use a private GitLab project over HTTPS. For kubeaid-config you don't need one: use
two SSH deploy keys, as described in
[Git and SSH keys](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/git-ssh-keys.md).

A project access token works on one project and doesn't belong to a person. Self-managed GitLab has them in every tier.
On GitLab.com they need Premium or Ultimate.

## Create the token

1. Open the project, then **Settings > Access tokens**.
2. Click **Add new token**.
3. Enter a name. Everyone who can see the project can see it.
4. Set an expiration date. Without one, the token expires after 365 days. Note the date somewhere you will see it:
   Argo CD stops reading the repository that day.
5. Select a role. **Reporter** is enough to read a private project; pushing a branch takes **Developer**.
6. Select the scopes from the table below.
7. Click **Create project access token** and store the token in your password manager. GitLab shows it once.

| Scope | Allows |
| --- | --- |
| `read_repository` | Pulling the repository. Enough for Argo CD |
| `write_repository` | Pulling and pushing |
| `read_registry` | Pulling container images |
| `write_registry` | Pushing container images, together with `read_registry` |
| `read_api` | Reading everything through the API |
| `api` | Everything through the API, including creating merge requests |

Without project access tokens, create a separate user that can reach only this project, and make a
[personal access token](https://docs.gitlab.com/user/profile/personal_access_tokens/) for it with the same scopes.

## Use it

For Argo CD, seal it into the cluster: see
[Add a Git repository](../../../argocd-helm-charts/argo-cd/README.md#add-a-git-repository). For a CI job, store
it as a masked CI/CD variable. Never put it in a values file.

GitLab's own page: [Project access tokens](https://docs.gitlab.com/user/project/settings/project_access_tokens/).
