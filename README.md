# ci-templates

Reusable GitHub Actions workflows for Python (uv), Node.js (npm) and Terraform on AWS, with AWS
access through OIDC only. Every template is tested on every change against the sample projects
in `examples/`.

## Templates

| Workflow | Does | Main inputs |
| --- | --- | --- |
| `python.yml` | `uv sync --frozen`, ruff, mypy, pytest with a branch-coverage threshold | `working-directory`, `python-version`, `coverage`, `setup-command` |
| `node.yml` | `npm ci`, `npm audit`, then the npm scripts in order (lint, typecheck, test, build) | `working-directory`, `node-version`, `scripts`, `audit-level` |
| `terraform-check.yml` | `fmt -check`, init without a backend, validate, `terraform test`, checkov | `root`, `directories`, `terraform-version`, `pre-command` |
| `security.yml` | gitleaks over every commit, actionlint, the workflow policy | `workflows-directory` |

Planned: `terraform-plan.yml` and `terraform-deploy.yml` (OIDC), then `java.yml` (Maven) and
`docker.yml` (ECR), then `static-site-deploy.yml` (S3 and CloudFront).

## Use

```yaml
permissions: {}

jobs:
  backend:
    uses: <owner>/ci-templates/.github/workflows/python.yml@<40-character commit SHA> # v1.0.0
    permissions:
      contents: read
    with:
      working-directory: backend
      coverage: 100
```

- **Pin a commit SHA**, not a tag: a tag can be moved. Dependabot (`package-ecosystem:
  github-actions`) proposes new versions as pull requests.
- **Commands are passed as inputs and run from environment variables**, never pasted into the
  script, so an input cannot inject shell code.
- **The coverage threshold for Node** lives in the project's test configuration (for example
  `vitest.config.ts`); `npm test` enforces it.

## The workflow policy (`security.yml`)

- every `uses:` outside this repository is pinned to a 40-character commit SHA;
- every workflow starts with `permissions: {}`, and jobs ask for what they need;
- no `pull_request_target` trigger (it runs a fork's code with the repository's rights);
- secrets: findings reviewed by the owner go in `.gitleaksignore`, one fingerprint per line.

## AWS access (OIDC)

- `infra/aws-account`: the account's GitHub OIDC identity provider, applied once by the account
  owner, never by CI.
- `modules/github-oidc-roles`: per repository, a `<prefix>-ci-plan` role (pull requests and
  `main`) and a `<prefix>-ci-deploy` role (one GitHub environment), with exact `sub`
  conditions and a guard policy that denies changes to those roles, OIDC providers, IAM users
  and access keys.

## Self-test

`self-test.yml` runs every template from the same commit. The `*-uncovered` samples have an
untested branch and run with `expect-test-failure: true`: their jobs pass only if the coverage
gate fails them. `self-test-ok` passes only if every job passed. Tags are cut from a green
`main`.
