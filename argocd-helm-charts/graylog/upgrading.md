# Upgrading to Graylog 6.0

Notes from the upgrade to Graylog 6.0.5 and MongoDB 6.0.16. For newer versions, follow the
[upgrade steps in the README](./README.md#upgrade-instruction).

## Before you start

1. Back up MongoDB with `mongodump`, and take a snapshot of Elasticsearch or OpenSearch.
2. Keep a copy of your Helm values.
3. Check that MongoDB and the search backend are in range for the new Graylog version. This matrix is from the time of
   Graylog 6.0. The
   [upgrade guide](https://go2docs.graylog.org/current/upgrading_graylog/upgrading_graylog.html) has the current one.

   ![Supported MongoDB, Elasticsearch and OpenSearch versions for Graylog 4.0 to 6.0. Graylog 6.0 needs MongoDB 5.0.7 to 7.x and OpenSearch 1.1 to 2.15](grayLogCompatibiltyMatrix.png)

4. Check your plugins for Graylog 6.x, and remove or replace the ones that don't support it.
5. If you have custom notification templates, check them against JMTE 7.0.2, the template engine in Graylog 6.

## Upgrade

1. Upgrade the MongoDB operator. At the time that was 0.11.0 of the MongoDB Community operator, which KubeAid has since
   replaced with [`mongodb-kubernetes`](../mongodb-kubernetes/README.md).
2. Graylog 6 needs `data_dir` in `graylog.conf`, and a startup probe so that it waits for MongoDB. The Graylog chart in
   KubeAid sets both now (`data_dir = /usr/share/graylog/data`). Check that your values don't override them.
3. Set the new Graylog and MongoDB versions, and sync.
