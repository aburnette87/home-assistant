# Home Assistant configuration — instructions for Claude

This repo (`aburnette87/home-assistant`, **public**) is the Home Assistant
`/config` directory, kept as configuration-as-code. GitHub is the source of truth.
Home Assistant (VM 200 on Proxmox node3) runs whatever branch is checked out
in its `/config` clone. The full human workflow is in
[docs/git-workflow.md](docs/git-workflow.md).

## Repo map

Everything is YAML-mode. There are no UI-managed automations, scripts or dashboards to keep in sync.

| Path | What it holds |
| --- | --- |
| `configuration.yaml` | Only loads `integrations/` as packages (`!include_dir_named`) |
| `integrations/*.yaml` | One package per integration: `automation`, `script`, `scene`, `lovelace`, `frontend`, `http`, `template`, `input_boolean`, `shell_command`, ... |
| `automations.yaml` + `automations/` | Automations (`automation split: !include_dir_list`, one per file) |
| `scripts.yaml` + `scripts/` | Scripts (`script split: !include_dir_named`) |
| `scenes.yaml` + `scenes/hue_control_proxy/` | Scenes (one per file) |
| `input_booleans/` | `input_boolean` helpers (`!include_dir_merge_named`) |
| `dashboards/` | YAML-mode Lovelace dashboards, registered in `integrations/lovelace.yaml` |
| `blueprints/` | Custom blueprints (`blueprints/*/homeassistant` is ignored) |
| `customize/`, `themes/`, `www/` | Customizations, themes, local frontend files |
| `esphome/` | ESPHome device configs |
| `tools/git_deploy.sh` | Deploy script run on HA by `shell_command.git_deploy` |

## Hard rules

1. **Edit config only in this repo, on this PC.** Never write config through
   ha-mcp: no `ha_config_set_*`, `ha_config_remove_*`, dashboard or helper
   create/delete tools, file tools or YAML tools. Those writes land on HA
   outside Git. They dirty `/config`, block deploys and drift from GitHub. If
   something can only be done in the UI, tell the user and stop.
2. **The repo is public.** Never commit `secrets.yaml`, tokens, webhook URLs,
   coordinates or anything in `.gitignore`. Put secrets in `secrets.yaml` and
   reference them with `!secret`.
3. **Branch from an up-to-date `main`**, named `fix/...` or `feature/...`.
   Never commit to `main` directly.
4. **Never merge into `main`.** No `gh pr merge`, no local merge, no push to
   `main`, even if asked in passing. The user reviews and merges every PR on GitHub.
5. **Every PR links an issue.** If the user names one, use it. Otherwise,
   create one with `gh issue create` before opening the PR: a short title, a
   summary of the request, and the metadata from rule 9. Tell the user its
   number. The PR body must contain `Closes #N`.
6. **Ask before any ha-mcp write that isn't a deploy, a reload or a test.** That covers
   `ha_set_entity`, `ha_set_device`, `ha_set_integration`, `ha_remove_*`,
   `ha_manage_app`, `ha_restart` and service calls with physical effects. Entity, device and
   integration changes live in `.storage`, which Git doesn't track. They can't be
   reviewed or rolled back through this repo.
7. **HA stays on the working branch while its PR waits for review.** That's
   expected. Say so plainly in the report. Return HA to `main` once the user
   says the PR is merged. Otherwise, the goal at rest is HA on `main` with a
   clean tree.
8. Match the existing style: one item per file in split directories, LF line
   endings (`.gitattributes`), 2-space YAML indent.
9. **Set the metadata on every issue and PR.**
   - **Issue, when you create or edit one:** labels, type and the `All Issues`
     project. On an edit, fill in whichever of these is missing.
     - Labels: `home assistant`, plus `bug`, `enhancement` or `documentation` as fits.
     - Type: `Bug` for a defect, `Feature` for new or changed behavior, `Task`
       for anything else.
     - Create: `gh issue create --label "home assistant,<label>" --type <type> --project "All Issues"`
     - Edit: `gh issue edit <N> --add-label "home assistant,<label>" --type <type> --add-project "All Issues"`
   - **PR, when you open one:** assign `aburnette87` and set the same labels as
     its issue.
   - The project flags need the `project` token scope. If `gh` reports that it's
     missing, ask the user to run `gh auth refresh -s project`. Until then, set
     everything else and tell the user the project is still unset.

## Deploy → validate → apply → test loop

Use ha-mcp for everything on the HA side.

1. **Push** the working branch: `git push -u origin <branch>`.
2. **Deploy:** call `shell_command.git_deploy` with `{"branch": "<branch>"}`
   through `ha_call_service`, returning the response. Check `returncode`:
   - `0`: deployed. stdout shows before/after branch and commit.
   - `2`: bad branch name.
   - `3`: `/config` has uncommitted changes on HA. **Stop and tell the user.**
     Don't try to clean it up.
   - other: a git command failed. Read stderr.
   - If the shell command is unavailable, ask the user to run the manual commands
     from `docs/git-workflow.md` Step 6.
3. **Validate:** `ha_get_system_health(include="config_check")`. If it fails,
   fix it in the repo, commit, push, and deploy again.
4. **Apply** with the smallest reload that covers the change:
   | Changed | Apply with |
   | --- | --- |
   | `automations*`, `blueprints/automation` | `automation.reload` |
   | `scripts*`, `blueprints/script` | `script.reload` |
   | `scenes*` | `scene.reload` |
   | `input_booleans/` | `input_boolean.reload` |
   | a `template:` package (none today) | `template.reload` |
   | `customize/` | `homeassistant.reload_core_config` |
   | `themes/` | `frontend.reload_themes` |
   | `dashboards/*.yaml` (existing dashboard) | nothing; the browser refresh picks it up |
   | a new package, `integrations/lovelace.yaml`, `http`, `frontend` resources, `shell_command` | full restart (`ha_restart`); confirm with the user first |
5. **Test:**
   - Read the affected entities' states.
   - Trigger the changed automation or script where that is safe.
   - Read `ha_get_automation_traces` for the changed automation.
   - Read `ha_get_logs` for new errors or warnings.
   - Ask the user before you trigger anything that physically matters: locks,
     alarm, garage door, or anything that wakes people up.
6. **Open the PR** once your own tests pass:
   `gh pr create --base main --head <branch> --assignee aburnette87 --label "home assistant,<label>"`.
   The body contains:
   - `Closes #N`
   - a summary of the change
   - what was deployed, checked and tested on HA, with the results
   - anything left for the user to test
   - the attribution line

   Report the PR link to the user and stop. HA stays on the branch for their review.

On failure, fix it on the **same branch** and repeat the loop. Don't create a new branch.
Fixes requested in review also go on the same branch: push, deploy, test, then
comment on the PR with what changed (`gh pr comment`). Don't open a second PR.

A change that HA never reads, such as `CLAUDE.md`, `docs/` or `README.md`, skips
the deploy and test steps. Open the PR and say there was nothing to deploy.

## After the user merges

The user merges on GitHub. When they say it's merged:

1. `git switch main && git pull` locally.
2. Call `shell_command.git_deploy` with `{"branch": "main"}`. If `main` is
   identical to the tested branch, no reload is needed. Otherwise, validate and
   apply as above.
3. Confirm HA is on `main` with a clean tree.
4. Keep the working branch. The user doesn't delete merged branches.

## After a Home Assistant upgrade

`HA_VERSION` (no dot) is the Core version shown by the README badge.
`.HA_VERSION` is HA's own file: it's ignored, so never track it. After an
upgrade, read the Core version through ha-mcp, write it to `HA_VERSION` (just
the version and a newline), and commit it on a branch, such as
`chore/ha-<version>` or the branch that's already open. It goes through the
normal test loop and reaches the badge when the user merges it to `main`.

## Rollback

`shell_command.git_deploy` with `{"branch": "main"}`, then the config check,
then `ha_restart`. This restores Git-tracked config only, not `.storage`,
entity registry or integration state.
