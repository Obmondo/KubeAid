# KubeAid Governance

This document defines governance policies for the KubeAid project.

## Mission

> Kubernetes, the same way everywhere, with the upkeep of its components done for you.

Running Kubernetes in production means keeping up with deprecated charts,
breaking API changes and security updates. Our goal is to do that work once for
all our users: one set of tested charts and defaults that installs and runs the
same way on every cloud and on bare metal, delivered as regular updates that can
be reviewed in Git.

KubeAid aims to make GitOps the default way to run the whole platform. Every
change is a Git commit that Argo CD applies, so a cluster's history can be
audited and reproduced.

## Values

* **Technical quality:** We aim to provide the safest, most predictable
  Kubernetes platform available on any supported provider.
* **Security:** Charts are vendored and reviewed, defaults are tested, and
  updates are shipped on a regular cycle.
* **Community first:** The health of the project and its users comes before
  the release schedule or goals of any single sponsoring organization. Every
  contributor participates as an individual peer.
* **Fairness:** Contributions are evaluated on their technical
  merit and value to the project, regardless of the contributor's employer.
* **Transparency:** Development happens in the open. Issues, pull requests and
  design discussions are where decisions are made by default.

## Maintainers

Maintainers are the stewards of KubeAid. Being a maintainer is a privilege
that comes with responsibility. It is reserved for individuals who have
demonstrated sustained commitment to the project's health and growth.

A maintainer is more than a contributor with write access. They are expected
to:

* Collaborate effectively with the wider community.
* Facilitate reviews by connecting contributors with the right expertise.
* Uphold high standards for code quality and test coverage.
* Take ownership of issues through to resolution.

All current maintainers are listed in [MAINTAINERS.md](MAINTAINERS.md).

### Changes in leadership

The maintainer group is self-governing. New maintainers must be nominated by
an existing maintainer. Both appointments and removals are decided by a
**two-thirds (⅔) majority vote** of current maintainers.

A maintainer who steps down, or is removed by vote, is acknowledged for their
past contributions in the project's history and release notes.

### GitHub permissions

* **Maintainers:** Have write access to the repository: they manage issues,
  review pull requests and merge code.
* **Chart updates:** The automated weekly chart update cycle is overseen by
  maintainers, since its output is delivered directly to users' mirrors.

## Communication

Discussion and design decisions happen in GitHub issues and pull requests by
default. Anything sensitive, such as an unpatched vulnerability or a Code of
Conduct report, is instead handled privately among maintainers, as described
below.

## Code of Conduct enforcement

KubeAid follows the [CNCF Community Code of Conduct](CODE_OF_CONDUCT.md).
Reports concerning general community members are reviewed and resolved by the
maintainers.

**Reports against a maintainer:** the maintainer in question is recused from
the discussion entirely. The remaining maintainers designate someone to
oversee the resolution, involving an independent third party if needed to
keep the process fair.

## Decision making

### Lazy consensus

Most day-to-day changes operate on lazy consensus: a proposal or change is
assumed accepted unless an objection is raised within a reasonable timeframe.
This keeps the project moving without unnecessary process.

### Voting

Any maintainer may call for a formal vote on a specific decision, held in a
GitHub Discussion, a maintainers-only channel (for security or conduct
matters), or during a live discussion.

* **Standard decisions** require a **simple majority (>50%)** of active
  maintainers.
* **Changes to this governance document** require a **two-thirds (⅔)
  supermajority** of active maintainers.
