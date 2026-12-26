# Applications

This is the complete list of open source applications that KubeAid currently already supports.

You can pick any application - and simply add an argocd application in your
`kubeaid-config/k8s/<clustername>/argocd-apps/templates/` - and then a values file if you want to adjust settings of
the application.

For these applications we've written:

- documentation,
- examples of usecases,
- extended support f.ex. for firewalling of ingress and egress (see kubeaid-addon application)
- aligned use of common applications like postgresql and other normally embedded subcharts - so they use operators
  whereever possible, to ensure that every incarnation of f.ex. postgresql - is aligned to work the exact same way,
  where the same documentation works for all instances.

## Adding new applications

### TODO : needs to be extended to support helm pull - so we can give helm urls - incl. OCI urls

run `./bin/manage-helm-chart.sh --add-helm-chart <chart name> <chart url> <chart version>`
