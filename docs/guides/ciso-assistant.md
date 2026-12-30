# CISO Assistant

[CISO Assistant](https://github.com/intuitem/ciso-assistant-community) is an open source tool for governance, risk and
compliance work. Use it when you have to show an auditor how you meet a framework such as ISO 27001, SOC 2 or NIST. It
maps controls to the framework's requirements, keeps your risk assessments and treatment plans, and stores the evidence
for each requirement.

To install it, set up email or create the first administrator, see the
[chart README](../../argocd-helm-charts/ciso-assistant/README.md).

## Add people

1. Go to **Organization > Users > Add user**.
2. Enter the email address and save. The user gets an email with a link to set a password.
3. A new user has no rights yet. Open the user, click **Edit** and choose the **User groups**, for example
   `Global - Administrator` for an administrator.

If the email doesn't arrive, [email isn't set up](../../argocd-helm-charts/ciso-assistant/README.md#email). You can also
set a temporary password on the user's edit page. To change a user's rights later, change the groups there.

## Add evidence

Evidence shows why a requirement counts as met. You add it to the requirement inside an audit (compliance assessment).
It can have:

- a description of what it proves
- a file
- a link to where the proof already is

If your controls are in a Git repository, a wiki or a ticket system, link to them. A copy in CISO Assistant gets out of
date.
