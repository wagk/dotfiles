# jq Patterns, Gotchas, and Best Practices

Everything here applies to `yq`, `xq`, and `tomlq` too -- they share
the jq filter language. For their format-specific behavior see
`yq-xq-tomlq.md`.

## Common Patterns

```bash
# Extract field from each element of a JSON array
jq -r '.[].name' data.json

# Filter array by condition
jq '[.[] | select(.status == "active")]' data.json

# Reshape: pick specific fields from each object
jq '[.[] | {id, name, email: .contact.email}]' data.json

# Convert JSON array to CSV (header + rows)
jq -r '["name","age"], (.[] | [.name, .age]) | @csv' data.json

# Count by field value (no sort required)
jq 'reduce .[].category as $c ({}; .[$c] += 1)' data.json

# Count by field value (using group_by -- sorts)
jq 'group_by(.status) | map({key: .[0].status, value: length}) | from_entries' data.json

# Merge two objects (right wins on key collision)
jq -n --argjson a '{"x":1}' --argjson b '{"x":2,"y":3}' '$a + $b'

# Recursive merge (right wins, descends into nested objects)
jq -n --argjson a '{"x":{"a":1}}' --argjson b '{"x":{"b":2}}' '$a * $b'

# Pass a shell variable into jq safely
jq --arg user "$USER" '.[] | select(.name == $user)' data.json

# Read multiple JSON files into a single array
jq -n '[inputs]' file1.json file2.json

# Update a nested field
jq '.items[] |= if .active then .score += 1 else . end' data.json

# Delete keys from all objects
jq 'del(.[] | .password, .token)' data.json

# Flatten nested arrays and deduplicate
jq '[.[].tags] | flatten | unique' data.json

# Pretty-print with sorted keys
jq -S '.' data.json

# Validate JSON (exit nonzero on invalid)
jq -e '.' < file.json > /dev/null

# Rename object keys
jq 'with_entries(if .key == "old" then .key = "new" else . end)' data.json

# Filter object keys (keep only matching)
jq 'with_entries(select(.key | test("^prefix")))' data.json

# Convert object to array of pairs and back
jq 'to_entries | map(select(.value > 0)) | from_entries' data.json

# Null-safe nested access
jq '.a // {} | .b // "default"' data.json

# Construct a lookup table from an array
jq 'INDEX(.[]; .id)' data.json

# Transform values while preserving keys
jq 'map_values(. * 100 | round)' data.json

# Sort by multiple fields
jq 'sort_by(.last_name, .first_name)' data.json

# Collect unique values of a field across all objects
jq '[.[].category] | unique' data.json

# Find all values for a key anywhere in nested structure
jq '[.. | objects | .name // empty]' data.json

# String replacement
jq '.name |= gsub("old"; "new")' data.json

# Generate shell-safe output for scripting
jq -r '.items[] | @sh "process \(.name) \(.id)"' data.json
```

### YAML, XML, and TOML

```bash
# Extract a field from a Kubernetes manifest
yq -r '.metadata.name' pod.yaml

# Filter across a multi-document manifest
yq -r 'select(.kind == "Deployment") | .metadata.name' k8s.yaml

# Slurp all YAML documents into one array
yq -s '.' k8s.yaml

# Edit YAML in place, keeping comments (targeted assignment only)
yq -Y -i '.spec.replicas = 3' deployment.yaml

# Convert between formats
yq    -c '.' config.yaml  > config.json    # YAML -> JSON
yq    -y '.' config.json                   # JSON -> YAML
tomlq -c '.' Cargo.toml   > cargo.json     # TOML -> JSON
xq    -c '.' data.xml     > data.json      # XML  -> JSON

# Read a crate version from Cargo.toml
tomlq -r '.package.version' Cargo.toml

# Read project dependencies from pyproject.toml
tomlq -r '.project.dependencies[]' pyproject.toml

# Extract XML attributes (attributes are prefixed with @)
xq -r '.root.item[]["@id"]' data.xml

# XML element occurring once is not an array -- force one
xq -r --xml-force-list item '.root.item[]["@id"]' data.xml

# XML text values are strings; convert before arithmetic
xq '[.root.item[]["#text"] | tonumber] | add' data.xml
```

## Common Mistakes

| Mistake                              | Problem                                                           | Fix                                                                          |
|--------------------------------------|-------------------------------------------------------------------|------------------------------------------------------------------------------|
| `.foo` on a non-object               | Crashes with error                                                | Use `.foo?` or check `type == "object"`                                      |
| Using `//` as null-coalescing        | `//` treats `false`, `null` as falsy but `0` and `""` as truthy   | For null-only: `if . == null then default else . end`                        |
| `map(f)` vs `.[] \| f`               | Bare `.[] \| f` produces multiple top-level outputs, not an array | `map(f)` wraps in `[]`; use it when an array is expected                     |
| Expecting `select` to return `false` | `select` produces `empty` (no output), not `false`                | Wrap in `[...]` to collect filtered results                                  |
| `--arg name 42`                      | `--arg` always passes a string `"42"`                             | Use `--argjson name 42` for numbers, booleans, or structured JSON            |
| Double-quoting filter in shell       | Shell expands `$` inside `"..."`                                  | Always single-quote the jq filter: `jq '.foo'`                               |
| Assuming `group_by` preserves order  | `group_by` always sorts groups by the grouping key                | If original order matters, use `reduce` instead                              |
| `@csv` on non-array                  | `@csv`/`@tsv` require array input                                 | `[.a, .b] \| @csv` not `.a, .b \| @csv`                                      |
| Confusing `-s` and `-n`              | `-s` slurps all inputs into one array; `-n` uses `null` as input  | `inputs` requires `-n`, multi-file processing often needs `-s`               |
| `{foo}` with non-identifier key      | Shorthand only works for identifier-like keys                     | Use `{(.key): .value}` for computed keys                                     |
| `..` on large documents              | Recursive descent visits every node                               | Use specific paths when possible                                             |
| `=` vs `\|=` confusion               | `=` passes original input to RHS; `\|=` passes value at path      | `.a = .b` sets `.a` to top-level `.b`; `.a \|= .b` sets `.a` to `.a.b`       |
| Missing `else` in `if`               | `else` clause is required                                         | Always include `else . end` (or `else empty end`)                            |
| `reduce` with wrong init type        | Init value type must match accumulator usage                      | `reduce .[] as $x (0; . + $x)` for sum, `({}; ...)` for objects              |
| `nan` output looks like `null`       | NaN is not valid JSON; jq 1.6 serializes it as `null` in output   | Use `isnan` to test: `nan \| isnan` => `true`; `nan \| . == null` => `false` |

## Best Practices

- **Always single-quote** the jq filter on the command line to prevent
  shell expansion of `$`, `()`, etc.
- **Use `--arg`/`--argjson`** to pass external values into filters.
  Never interpolate shell variables into the filter string.
- **Use `-e`** in scripts to detect false/null results via exit status.
- **Use `--slurpfile`** to load lookup data from a separate file rather
  than embedding it in the filter.
- **Use `-r`** when piping jq output to non-JSON consumers (`grep`,
  `xargs`, `while read`, etc.).
- **Use `@sh`** when generating shell commands from JSON data.
- **Prefer `--argjson`** over `--arg` for any non-string value.
- **Prefer `map(select(...))`** over `.[] | select(...)` when the
  result should be an array.
- **Use `// empty`** to skip null values in iteration rather than
  producing `null` in output.
- **Pipe through `jq '.'`** to validate and pretty-print JSON from any
  source before further processing.

## Worked Examples

### API Response Processing

Given a paginated API that returns `{"data": [...], "next": "..."}`:

```bash
# Extract names from all pages (assuming pages saved as page*.json)
jq -r '.data[].name' page*.json

# Combine all pages into a single array
jq -n '[inputs.data[]]' page*.json

# Filter and reshape
jq -n '[inputs.data[] | select(.active) | {id, name, email}]' page*.json
```

### Log File Analysis

Given newline-delimited JSON logs:

```bash
# Count log levels
jq -s 'group_by(.level) | map({key: .[0].level, value: length}) | from_entries' logs.json

# Filter errors in a time range
jq 'select(.level == "error" and .timestamp > "2024-01-01")' logs.json

# Extract unique error messages
jq -s '[.[] | select(.level == "error") | .message] | unique' logs.json
```

### Config File Transformation

```bash
# Set a nested config value
jq '.database.host = "newhost.example.com"' config.json

# Merge environment-specific overrides
jq -s '.[0] * .[1]' base-config.json env-config.json

# Remove all null values recursively
jq 'walk(if type == "object" then with_entries(select(.value != null)) else . end)' config.json
```

### CSV Round-Trip

```bash
# JSON array to CSV with header
jq -r '(.[0] | keys_unsorted) as $cols |
  $cols, (.[] | [.[$cols[]]] | @csv)' data.json

# CSV to JSON (given header line + data lines)
jq -Rn '
  [inputs | split(",")] |
  .[0] as $header |
  .[1:][] | [$header, .] | transpose | map({key: .[0], value: .[1]}) | from_entries
' data.csv
```
