# GitHub access token

A token lets Argo CD or a CI job use a private GitHub repository over HTTPS. You often don't need one:

- ClusterAid sets up SSH deploy keys for kubeaid-config. See
  [Git and SSH keys](https://github.com/Obmondo/ClusterAid/blob/main/docs/setup/git-ssh-keys.md).
- A GitHub Actions workflow that only touches its own repository can use the built-in `GITHUB_TOKEN`.

A token belongs to a user and stops working when that user leaves. For automation, create it as a separate user that
can reach only the repositories it needs, for example `kubeaid-argocd`. Make that user a member of the organization that
owns the repository. An outside collaborator can't select the organization for a fine-grained token.

## Create the token

Use a fine-grained token. A classic token gives access to every repository its user can reach.

1. Log in as that user, click the profile picture, then **Settings**.
2. Go to **Developer settings > Personal access tokens > Fine-grained tokens**, and click
   **Generate new token**.
3. Fill in **Token name** and **Expiration**. Note the expiry date somewhere you will see it: Argo CD stops reading
   the repository that day.
4. Under **Resource owner**, select the organization that owns the repository.
5. Under **Repository access**, choose **Only select repositories** and select it.
6. Under **Permissions**, set **Contents** to read-only for Argo CD. A job that pushes branches and opens pull requests
   needs read and write on **Contents** and **Pull requests**.
7. Click **Generate token** and store it in your password manager. GitHub shows it once.

If the organization requires approval, the token can't read private repositories until an owner approves it.

## Use it

For Argo CD, seal it into the cluster: see
[Add a Git repository](../../../argocd-helm-charts/argo-cd/README.md#add-a-git-repository). For a CI job, store
it as a secret of the repository or organization. Never put it in a values file.

See also GitHub's page on [personal access tokens][github-pat].

[github-pat]: https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens
