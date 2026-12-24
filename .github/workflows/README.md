# CI/CD workflows

| Workflow | Trigger | Checks |
|---|---|---|
| `backend-ci.yml` | All PRs/main pushes; reusable by deployments | Score collector and push service: clean install without lifecycle scripts, typechecks, tests, dependency audit; infrastructure tests |
| `push-deploy.yml` | Manual, separate push environments | Push service verification and image build, then deploys it |
| `app-ci.yml` | PRs/main pushes touching `app/` or the workflow | Remote-data security tests and unsigned Debug build using the committed Swift lockfile |
| `security.yml` | PRs/main pushes, weekly, manual | Full-history secret scanning and recurring dependency audits |
| `website-deploy.yml` | `website/` main pushes, manual | Clean install, Eleventy build and built-site verification, then GitHub Pages deploy |

Actions are pinned to commit SHAs. Dependabot proposes npm (push, scores, website) and Actions updates.
Fork PR verification has read-only permissions and receives no deployment
identity. Original icon assets are GPL-3.0-only; no audio is bundled.

Outside pull requests are not accepted (see CONTRIBUTING.md), but forks can
still open them. Configure GitHub main protection with required backend, app,
and secret checks and no force pushes. Keep prod restricted to main, require a
deployment reviewer, and require approval before running workflows from
outside forks.
These account settings are separate from committed workflow files; verify the
check names against the current workflows when changing branch protection.

The macOS release is still archived/uploaded manually from Xcode; CI never
uploads to the App Store. Push deployment secrets/variables are
documented in [backend/push/README.md](../../backend/push/README.md).
