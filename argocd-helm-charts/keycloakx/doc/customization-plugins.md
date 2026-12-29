# Own login page and plugins for Keycloak

Both work the same way: an init container puts files in a shared volume, and Keycloak reads them when it starts. All
values go under `keycloakx:` in the values file. `extraInitContainers`, `extraVolumes` and `extraVolumeMounts` are
strings, so if you use a theme and a plugin, put both in the same string.

## Keycloak custom login page

1. Create a folder with your theme:

   ```text
   custom/
     login/
       theme.properties
       resources/css/custom.css
       resources/img/logo.png
   ```

   Build on one of Keycloak's themes and change only what you need. In `theme.properties`:

   ```properties
   parent=keycloak.v2
   import=common/keycloak
   styles=css/styles.css css/custom.css
   ```

   A copy of the whole theme also works, but you then have to update it with every Keycloak version. See
   [Keycloak's guide to themes](https://www.keycloak.org/ui-customization/themes).

2. Build an image with the folder at `/custom`, and push it to your registry.

3. Set these values and sync:

   ```yaml
   keycloakx:
     extraInitContainers: |
       - name: custom-theme
         image: registry.example.com/keycloak-theme:1.0.0
         command: ["sh", "-c", "cp -R /custom/* /theme"]
         volumeMounts:
           - name: theme
             mountPath: /theme
     extraVolumeMounts: |
       - name: theme
         mountPath: /opt/keycloak/themes/custom
     extraVolumes: |
       - name: theme
         emptyDir: {}
   ```

4. In the admin console, go to **Realm settings > Themes** and choose `custom` as **Login theme**.

If the login page breaks, choose the old theme again. The `master` realm has its own setting, so leave that one on the
default to be able to log in.

## Adding a webhook event plugin to Keycloak

[keycloak-webhook](https://github.com/vymalo/keycloak-webhook) sends events such as logins and failed logins to an HTTP
address.

1. Download the plugin with an init container, and put its settings in a ConfigMap. Without the settings, the plugin
   doesn't show up in the admin console:

   ```yaml
   keycloakx:
     extraInitContainers: |
       - name: download-webhook-plugin
         image: curlimages/curl:8.5.0
         command:
           - sh
           - -c
           - |
             set -e
             VERSION=0.10.0-rc.1
             BASE=https://github.com/vymalo/keycloak-webhook/releases/download/v${VERSION}
             curl -fL -o /providers/keycloak-webhook-core.jar \
               ${BASE}/keycloak-webhook-provider-core-${VERSION}-all.jar
             curl -fL -o /providers/keycloak-webhook-http.jar \
               ${BASE}/keycloak-webhook-provider-http-${VERSION}-all.jar
         volumeMounts:
           - name: providers
             mountPath: /providers
     extraVolumes: |
       - name: providers
         emptyDir: {}
     extraVolumeMounts: |
       - name: providers
         mountPath: /opt/keycloak/providers
     extraEnvFrom: |
       - configMapRef:
           name: keycloak-webhook
   ```

   ```yaml
   apiVersion: v1
   kind: ConfigMap
   metadata:
     name: keycloak-webhook
     namespace: keycloakx
   data:
     WEBHOOK_HTTP_BASE_PATH: http://webhook-test:9000
     WEBHOOK_EVENTS_TAKEN: LOGIN,LOGIN_ERROR
   ```

   > [!WARNING]
   > Don't put them in `keycloakx.extraEnv`. That replaces the chart's own value, which has the database login, and
   > Keycloak doesn't start.

   The init container needs the internet on every start. If GitHub is down when the pod restarts, Keycloak stays down
   too. For production, put the files in an image, as with the theme.

2. In the admin console, choose the realm of your users, not `master`. Go to
   **Realm settings > Events > Event listeners**, add `webhook-http` and save.

3. Test it with a small receiver, log in once, and look at what arrives:

   ```sh
   kubectl -n keycloakx run webhook-test --image=busybox --restart=Never -- \
     sh -c "while true; do nc -l -p 9000 -v; done"
   kubectl -n keycloakx expose pod webhook-test --port=9000
   kubectl -n keycloakx logs -f webhook-test
   ```

   Delete it afterwards:

   ```sh
   kubectl -n keycloakx delete pod,service webhook-test
   ```

The plugin supports only basic authentication towards the receiver.
