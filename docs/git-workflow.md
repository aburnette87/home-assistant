# My Home Assistant Git workflow

My Home Assistant Git workflow follows a **configuration-as-code approach**, where GitHub acts as the central source of truth, VS Code serves as my development environment, and Home Assistant serves as my production environment.

Rather than modifying configuration files directly on Home Assistant, I prefer to develop locally, commit changes to GitHub, and deploy those changes to Home Assistant.

Claude Code can carry out the whole loop for me. It edits this repository locally and uses the ha-mcp integration to deploy, validate and test on Home Assistant. See [Claude-assisted workflow](#9-claude-assisted-workflow).

## 1. Architecture

```
+-------------------------------------------------------------+
| Windows PC — VS Code / Claude Code                          |
| Development environment                                     |
| Edit, stage, commit and test changes                        |
+-------------------------------------------------------------+
                |           ^
                v           |
            git push    git pull
+-------------------------------------------------------------+
| GitHub — aburnette87/home-assistant                         |
| Central repository · Source of truth                        |
| +--------------------+ +--------------------+               |
| | main               | | working branch     |               |
| | stable             | | pending validation |               |
| +--------------------+ +--------------------+               |
+-------------------------------------------------------------+
            |                       |
            v                       v
        git pull                git pull
        Production              Testing
+-------------------------------------------------------------+
| Home Assistant — VM 200                                     |
| Production environment · Proxmox node3                      |
| /config - Local Git repository                              |
| Deploy → Validate → Test → Verify                           |
+-------------------------------------------------------------+
```

Repository: <https://github.com/aburnette87/home-assistant>

## 2. Development workflow

All development takes place on my Windows PC using VS Code.

### Step 1 — Synchronize my local repository

Before making changes, ensure my local repository is up to date.

```
git switch main
git pull
```

### Step 2 — Create a feature branch

Create a separate branch for the changes I intend to make.

```
git switch -c fix/home-arrival-automation
```

This isolates my changes from my production branch.

### Step 3 — Modify configuration files

Make my changes in VS Code. These might include:

- Automations
- Scripts
- Dashboards
- Templates
- Integration configurations
- Frontend resources

### Step 4 — Stage and commit changes

```
git status
git diff
git add .
git commit -m "Fix home arrival automation"
```

### Step 5 — Push changes to GitHub

```
git push -u origin fix/home-arrival-automation
```

At this point, the changes are available for testing but have not been merged into main.

## 3. Testing workflow

### Step 6 — Deploy the working branch to Home Assistant

Call the `shell_command.git_deploy` service with the branch name. It runs [`tools/git_deploy.sh`](../tools/git_deploy.sh) on Home Assistant, which:

- refuses to run if `/config` has uncommitted changes
- runs `git fetch`, `git switch` and `git pull --ff-only`

I can call it from **Developer Tools → Actions**, or Claude calls it through ha-mcp:

```yaml
action: shell_command.git_deploy
data:
  branch: fix/home-arrival-automation
```

**Manual fallback:** in the Home Assistant terminal:

```
cd /config
git status
git fetch origin
git switch fix/home-arrival-automation
git pull
```

Home Assistant is now running from my working branch's configuration files, although the running application may still need to reload them.

### Step 7 — Validate the configuration

Check the configuration for errors before applying the changes. Use **Developer Tools → YAML → Check configuration**, or the ha-mcp config check (`ha_get_system_health` with `include="config_check"`). In the terminal, the equivalent is:

```
ha core check
```

If validation fails, correct the configuration in VS Code and repeat the commit, push, and deploy process.

### Step 8 — Apply the changes

Depending on the configuration files modified, reload the relevant configuration or perform a full Home Assistant restart.

| Changed | Apply with |
| --- | --- |
| Automations | `automation.reload` |
| Scripts | `script.reload` |
| Scenes | `scene.reload` |
| Input booleans | `input_boolean.reload` |
| Templates | `template.reload` |
| Customizations | `homeassistant.reload_core_config` |
| Themes | `frontend.reload_themes` |
| Existing YAML dashboards | Refresh the browser |
| New packages, `lovelace` resources, `http`, `shell_command` | Full restart |

A full restart, in the terminal:

```
ha core restart
```

### Step 9 — Test and verify the changes

Perform functional and regression testing to ensure that:

- The original issue is resolved or the new feature works as intended.
- No new issues have been introduced.
- Existing functionality continues to work.
- Home Assistant logs contain no unexpected errors or warnings related to the changes.

If testing fails, return to VS Code, make additional changes, and repeat the testing workflow.

There is no need to create another working branch for each iteration.

```mermaid
flowchart TD
    A[Modify configuration in VS Code] --> B[Commit and push]
    B --> C[Deploy branch to Home Assistant]
    C --> D[Validate configuration]
    D --> E{Configuration valid?}
    E -->|No| A
    E -->|Yes| F[Reload or restart]
    F --> G[Functional and regression testing]
    G --> H{Testing successful?}
    H -->|No| A
    H -->|Yes| I[Ready to merge into main]
```

## 4. Production workflow

### Step 10 — Merge the working branch into `main`

Once the changes have been successfully tested and verified, merge the working branch into `main` through a GitHub pull request.

Every pull request links an issue: its description contains `Closes #N`, so merging it closes the issue. Claude opens the pull request after its own tests pass, but **I review and merge every pull request myself**. Claude never merges into `main`.

Issues and pull requests also carry consistent metadata:

| Item | Labels | Type | Project | Assignee |
| --- | --- | --- | --- | --- |
| Issue | `home assistant`, plus `bug`, `enhancement` or `documentation` | `Bug`, `Feature` or `Task` | `All Issues` | |
| Pull request | Same as its issue | | | `aburnette87` |

Setting the project with `gh` needs the `project` token scope, which I add once with `gh auth refresh -s project`.

To open a pull request myself:

```
gh pr create --base main --head fix/home-arrival-automation --assignee aburnette87 --label "home assistant,bug"
```

The `main` branch now contains the tested and approved configuration.

### Step 11 — Synchronize Home Assistant with `main`

Return Home Assistant to the stable branch:

```yaml
action: shell_command.git_deploy
data:
  branch: main
```

Or manually, in the Home Assistant terminal:

```
cd /config
git status
git switch main
git pull
```

If the resulting configuration is identical to the tested working branch, another Home Assistant restart is generally unnecessary.

If the merge introduced additional configuration changes, validate and apply those changes as appropriate.

After the working branch has been merged into `main`, I typically **do not** delete the working branch.

## 5. Branching strategy

| Environment                     | Responsibility                                              |
| ------------------------------- | ----------------------------------------------------------- |
| VS Code / Claude Code           | Develop and modify configurations                           |
| Working branch                  | Isolate unverified changes                                  |
| GitHub                          | Version control and change history                          |
| Home Assistant (working branch) | Configuration validation, functional and regression testing |
| `main`                          | Tested and approved configuration                           |
| Home Assistant (`main`)         | Normal production operation                                 |

## 6. Workflow principles

My workflow follows a **configuration-as-code approach with pre-merge deployment and validation**.

The governing principles are:

- Configuration changes originate in the local repository, never on Home Assistant itself.
- GitHub maintains the authoritative configuration.
- Working branches isolate changes from `main`.
- Working branches are deployed to Home Assistant for testing.
- Changes must pass functional and regression testing before merging.
- `main` represents the last known working configuration.
- Home Assistant returns to `main` after successful testing and merging.
- Sensitive information is excluded from the public repository.

## 7. Workflow summary

```
DEVELOPMENT
  Synchronize local repository
    → Create working branch
    → Modify configuration
    → Stage, commit and push

TESTING
  Deploy working branch to Home Assistant (shell_command.git_deploy)
    → Validate configuration
    → Reload or restart
    → Functional and regression testing
       Failed: return to development and repeat testing
       Passed: proceed to production

PRODUCTION
  Merge working branch into main
    → Synchronize Home Assistant with main
    → Clean up working branch (optional)
```

## 8. Considerations

Because I use the same Home Assistant instance for testing and production, unverified changes can temporarily affect my live environment. However, maintaining a stable `main` branch gives me a straightforward rollback mechanism: deploy `main`, validate, then restart.

```
git switch main
git pull
ha core check
ha core restart
```

This assumes a clean Git working tree and rolls back Git-tracked configuration, not necessarily runtime data or integration state.

`tools/git_deploy.sh` refuses to switch branches when `/config` has uncommitted changes. If it reports a dirty tree, something was edited on Home Assistant directly (for example through the UI). Commit it from the repo side or discard it before deploying.

The defining principle of my workflow is:

**Develop → Deploy → Test → Verify → Merge**

Rather than merging changes and then determining whether they work, I establish that they work before allowing them into `main`.

## 9. Claude-assisted workflow

Claude Code runs on my PC, in this repository. The ha-mcp integration (the **HA-MCP Server** entry, connected to Claude Code at local scope) lets it act on Home Assistant.

```
Claude Code (PC repo) --edit / commit / push--> GitHub (working branch)
   |-- ha-mcp: shell_command.git_deploy(branch) --> HA /config: fetch / switch / pull
   |-- ha-mcp: config check -> reload / restart -> states, traces, logs
   |-- gh: issue + pull request -> I review and merge -> git_deploy(main)
```

| Who | Does |
| --- | --- |
| Me | Describe the change, do my own functional testing, review and merge every pull request |
| Claude | Create or link the issue, branch, edit, commit, push, deploy, validate, reload, verify with states, traces and logs, open the pull request (never merge), return HA to `main` after I merge |
| ha-mcp | Claude's access to Home Assistant: services, config check, reload/restart, states, traces, logs |

Guardrails:

- Claude never writes configuration through ha-mcp. The config-write tools are disabled, and the File & YAML Tools entry is not installed, so every change goes through Git.
- The ha-mcp webhook URL lives only in my user Claude Code config (`~/.claude.json`), never in this public repository.
- Claude's working rules are in [`CLAUDE.md`](../CLAUDE.md).
