# glab Command Reference

Written against glab 1.67.0. Which commands are forbidden or need
approval is defined only in SKILL.md.

## Glossary

- **IID**: Per-project MR/issue number (`!123`, `#45`). What `glab` arguments take.
- **ID**: Instance-wide numeric ID. Pipelines and jobs are addressed by ID.
- **Host**: GitLab instance hostname. `glab config get host` prints the default.
- **Project path**: `GROUP/SUBGROUP/PROJECT`. In raw `glab api` URLs encode `/` as `%2F`.
- **Ref**: Branch or tag name. A jj bookmark pushed to the remote is a branch.

## Global Selection

```sh
-R, --repo HOST/GROUP/PROJECT   # Also accepts OWNER/REPO, full URL, or Git URL
glab api --hostname HOST ...    # Host for glab api when -R is not given
```

MR arguments accept an IID (`123`) or a source branch name
(`BRANCH`, `OWNER:BRANCH`).

## Authentication and Config

```sh
glab auth status                # Hosts, login state, token source (never pass -t)
glab config get host            # Default host
glab config get git_protocol    # ssh or https
glab config get pager
```

## Merge Requests

### Read

```sh
glab mr list                       # Open MRs (default 30 per page)
glab mr list -A                    # All states
glab mr list -M / -c               # Merged / closed only
glab mr list --author USER
glab mr list --reviewer=@me
glab mr list --assignee=@me
glab mr list -s SRC -t TARGET      # By source / target branch
glab mr list -l LABEL --not-label LABEL
glab mr list --search TEXT         # Title and description
glab mr list --draft / --not-draft
glab mr list -g GROUP              # Group-wide; ignored with -R; subgroup paths returned 404 in testing
glab mr list -P N -p PAGE -F json

glab mr view MR                    # Title, body, state
glab mr view MR -c                 # Plus comments and activity
glab mr view MR -c -F json         # JSON; notes under .Notes (capital N), system notes included

glab mr diff MR --raw              # Unified diff, pipeable
glab mr diff MR --color=never

glab mr approvers MR               # Eligible approvers
glab mr issues MR                  # Issues the MR closes
```

Useful `mr list -F json` / `mr view -F json` fields: `iid`, `title`,
`state`, `draft`, `source_branch`, `target_branch`, `sha`,
`detailed_merge_status`, `has_conflicts`, `author.username`,
`reviewers[].username`, `labels`, `web_url`, `updated_at`.
Per note: `.system`, `.author.username`, `.body`.

### Write

```sh
glab mr create -s SRC -b TARGET -t TITLE -d BODY -l ai-generated --yes
glab mr create ... --draft --reviewer USER --remove-source-branch --squash-before-merge
glab mr update MR --ready | --draft
glab mr update MR -t TITLE -d BODY
glab mr update MR -l ADD -u REMOVE
glab mr update MR --reviewer +USER | --reviewer -USER
glab mr note MR -m TEXT [--unique] # --unique skips if identical note exists
glab mr close MR / glab mr reopen MR
```

`mr create` defaults the source branch to the current Git branch, which
does not exist in jj repos: always pass `-s`. The user pushes the
bookmark first. Not yet exercised from a jj repo.

## CI/CD Pipelines and Jobs

### Read

```sh
glab ci list -r REF -P 1 -F json        # Latest pipeline for a ref (deterministic)
glab ci list -s failed -u USER --source merge_request_event
glab ci list --sha SHA
glab ci get -p PIPELINE_ID -F json      # Pipeline + .jobs[]
glab ci get -p PIPELINE_ID -d           # Extended job details (text)
glab ci status -b REF                   # One-shot job table + pipeline URL
glab ci status -b REF -c                # Compact
glab ci trace JOB_ID                    # Job log; returns at once for finished jobs, streams running ones
glab ci lint                            # Validate .gitlab-ci.yml
glab ci lint --dry-run --ref REF --include-jobs
glab ci config compile [FILE]           # Fully expanded CI config
glab job artifact REF JOB_NAME -p DIR [-l]  # Download artifacts; -l prints paths (`ci artifact` is deprecated)
```

`ci get -b REF` picks a pipeline by the ref's commit SHA and can return a
tag pipeline instead of the branch pipeline. Use `ci list -r REF` to get
the ID first.

Useful `ci get -F json` fields: `id`, `ref`, `sha`, `status`, `source`,
`web_url`, `jobs[].id`, `jobs[].name`, `jobs[].stage`, `jobs[].status`.

`ci trace` prints raw ANSI escape sequences and GitLab
`section_start`/`section_end` markers. Filter with
`sed 's/\x1b\[[0-9;]*[mK]//g'` when grepping.

### Write

```sh
glab ci run -b REF [--variables KEY:VAL]
glab ci run --mr                         # MR pipeline
glab ci retry JOB_ID
glab ci trigger JOB_ID                   # Play a manual job
glab ci cancel pipeline ID [--dry-run]
glab ci cancel job ID
glab schedule run ID
```

## Issues

```sh
glab issue list -O json                  # NOTE: -O, not -F
glab issue list -A / -c                  # All / closed
glab issue list -a USER --author USER -l LABEL --search TEXT
glab issue list -g GROUP
glab issue view IID -F json              # NOTE: -F here
glab issue view IID -c                   # With comments
```

Write: `issue create -t TITLE -d BODY -l ai-generated --yes`,
`issue update IID ...`, `issue note IID -m TEXT`, `issue close IID`,
`issue reopen IID`.

## REST API

```sh
glab api -R HOST/G/P projects/:id                 # Placeholders resolve from -R
glab api --hostname HOST projects/G%2FP           # Without -R
glab api -R HOST/G/P 'projects/:id/merge_requests?state=merged&per_page=100' --paginate | jq -s 'add'
glab api -i ENDPOINT                              # Include response headers
glab api graphql -f query='query { ... }'         # GraphQL; always POST
```

The default method is `GET` with no parameters and `POST` once
parameters are added. Put query parameters in the endpoint string for
reads.

Endpoint placeholders (`:id`, `:fullpath`, `:branch`, `:namespace`,
`:repo`, `:group`, `:user`, `:username`) resolve from `-R`, else from the
current directory's repo. Without either they fail; `:branch` fails in
jj repos (detached HEAD).

`/jobs/:job_id/trace` and `/repository/files/.../raw` return raw text,
not JSON.

## Repositories, Releases, Variables, Labels

```sh
glab repo view [HOST/G/P] -F json         # Project metadata
glab repo view -b BRANCH
glab repo archive -f tar.gz [-s SHA]      # Download a source archive (does not archive the project)
glab repo list
glab repo search -s TEXT                  # Default host; set GITLAB_HOST to override
glab repo contributors
glab release list / glab release view TAG
glab release download TAG -D DIR [-n GLOB]
glab variable list                        # get/export print secret values
glab label list
glab schedule list
glab token list
glab user events                          # Default host
```

Write: `release create|upload`, `variable set|update`, `label create`,
`repo create|fork|update|mirror|publish`, `snippet create`.
