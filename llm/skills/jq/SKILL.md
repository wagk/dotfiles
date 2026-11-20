---
name: jq
description: |
  Use when processing, querying, or transforming JSON, YAML, XML, or
  TOML data with jq, yq, xq, or tomlq — including piping CLI tool
  output (curl, kubectl, aws, gcloud, gh, podman, etc.) through jq,
  parsing API responses, reading Kubernetes manifests or Cargo.toml or
  pyproject.toml, extracting fields from any JSON-like query
  interface, or converting between these formats. TRIGGER when the
  task involves filtering, reshaping, or extracting data from JSON,
  YAML, XML, or TOML regardless of the source.
---

# Using jq

Run `man jq` for the full reference. This skill covers the core
language (jq 1.6). For advanced features see `references/jq-advanced.md`.
For recipes, gotchas, and best practices see `references/jq-patterns.md`.

> **Version note**: This skill was written for jq 1.6. Run `jq --version`
> to confirm the installed version before relying on builtins from later
> releases.

## Other Formats: yq, xq, tomlq

`yq` (YAML), `xq` (XML), and `tomlq` (TOML) transcode their input to
JSON and pipe it through jq, so **the entire filter language below
applies unchanged**.

| Input | Command  | Round-trip flag |
|-------|----------|-----------------|
| JSON  | `jq`     | --              |
| YAML  | `yq`     | `-y` / `-Y`     |
| XML   | `xq`     | `-x`            |
| TOML  | `tomlq`  | `-t` / `-T`     |

Without a round-trip flag all three emit JSON. See
`references/yq-xq-tomlq.md` for format-specific behavior and gotchas
(XML has no arrays or numbers, TOML datetimes degrade to strings, YAML
`yes` is a string, `yq -Y` leaks metadata keys into the filter).

Two unrelated tools are named `yq`. This skill documents the Python one
(`kislyuk/yq`); confirm with `yq --version`, which must print a `jq`
version line. The Go implementation (`mikefarah/yq`) uses a different
filter language.

## Destructive Operations: FORBIDDEN

**Never redirect jq output back to the input file.** The shell
truncates the file before jq reads it, destroying the data. This
includes:

- `jq '.' file.json > file.json` -- **data loss**
- `jq '.' file.json | sponge file.json`
- `jq '.' file.json | tee file.json`
- Any shell construct that overwrites a file jq is reading from

To modify a JSON file in place, always write to a temporary file first:

```bash
jq '.key = "value"' file.json > file.json.tmp && mv file.json.tmp file.json
```

Or use `mktemp`:

```bash
tmp=$(mktemp) && jq '.key = "value"' file.json > "$tmp" && mv "$tmp" file.json
```

The same hazard applies to `yq`, `xq`, and `tomlq`. Those three do
provide a safe in-place flag, which `jq` lacks -- but it takes no
backup, and it requires an output-format flag:

```bash
yq    -y -i '.key = "value"' file.yaml
xq    -x -i '.key = "value"' file.xml
tomlq -t -i '.key = "value"' file.toml
```

## Core Filters

Every filter takes an input and produces one or more outputs.

| Filter     | Effect                                                                  |
|------------|-------------------------------------------------------------------------|
| `.`        | Identity -- pass input unchanged (also pretty-prints)                   |
| `.foo`     | Object field access; `null` if missing, error if input is not an object |
| `.foo?`    | Same as `.foo` but suppresses errors on non-objects                     |
| `.["foo"]` | Generic field access; required for keys with special characters         |
| `.[n]`     | Array index (0-based); negative indices count from end (`-1` = last)    |
| `.[m:n]`   | Array/string slice; half-open interval `[m, n)`                         |
| `.[]`      | Iterate all values of array or object (produces multiple outputs)       |
| `.[]?`     | Same as `.[]` but suppresses errors on non-iterables                    |
| `a, b`     | Comma -- produce all outputs of `a`, then all outputs of `b`            |
| `a \| b`   | Pipe -- feed each output of `a` as input to `b`                         |
| `..`       | Recursive descent; equivalent to `recurse(.[]?)`                        |
| `(expr)`   | Grouping                                                                |

Note: `.foo.bar` is equivalent to `.foo | .bar`.

## Types and Construction

### Array Construction: `[]`

Collect all outputs of an expression into an array.
`[.[] | f]` runs `f` for each element and collects results.
`[1, 2, 3]` is `[]` applied to the expression `1, 2, 3`.

### Object Construction: `{}`

- Literal keys: `{a: .x, b: .y}` or `{"a": .x}`
- Shorthand: `{foo}` is `{foo: .foo}`; `{$var}` is `{var: $var}`
- Computed keys: `{(.key): .value}` -- parenthesize the key expression
- Multiple outputs in a value produce multiple objects

## Operators

| Op  | Numbers    | Strings                               | Arrays          | Objects                    |
|-----|------------|---------------------------------------|-----------------|----------------------------|
| `+` | Arithmetic | Concatenation                         | Concatenation   | Shallow merge (right wins) |
| `-` | Arithmetic | --                                    | Remove elements | --                         |
| `*` | Arithmetic | String repeat (`"ab" * 2` = `"abab"`) | --              | Recursive merge            |
| `/` | Arithmetic | Split (`"a,b" / ","` = `["a","b"]`)   | --              | --                         |
| `%` | Modulo     | --                                    | --              | --                         |

`null + x` = `x` for any type. Division by zero raises an error.

## Essential Builtins

| Function                                      | Behavior                                                                         |
|-----------------------------------------------|----------------------------------------------------------------------------------|
| `length`                                      | String: unicode codepoints. Array: elements. Object: keys. `null`: 0             |
| `utf8bytelength`                              | Byte length of string in UTF-8                                                   |
| `keys`                                        | Object keys as sorted array; array indices as `[0..length-1]`                    |
| `keys_unsorted`                               | Object keys in insertion order                                                   |
| `values`                                      | Object/array values as array                                                     |
| `has(k)`                                      | True if object has key `k` or array has index `k`                                |
| `in(obj)`                                     | Inverse of `has`: `"k" \| in(obj)`                                               |
| `type`                                        | Returns `"null"`, `"boolean"`, `"number"`, `"string"`, `"array"`, `"object"`     |
| `empty`                                       | Produce zero outputs                                                             |
| `error(msg)`                                  | Raise error with message                                                         |
| `halt`                                        | Stop program, exit 0                                                             |
| `halt_error(n)`                               | Stop program, print input to stderr, exit `n` (default 5)                        |
| `add`                                         | Sum array (arithmetic, concat, or merge depending on type); `[] \| add` = `null` |
| `any` / `any(cond)`                           | True if any element satisfies condition                                          |
| `all` / `all(cond)`                           | True if all elements satisfy condition                                           |
| `flatten` / `flatten(n)`                      | Flatten nested arrays; optional depth limit                                      |
| `range(n)` / `range(a;b)` / `range(a;b;step)` | Generate number sequence                                                         |
| `del(path)`                                   | Remove key/index from object/array                                               |
| `to_entries`                                  | Object to `[{key, value}, ...]`                                                  |
| `from_entries`                                | Inverse; accepts `key`/`Key`/`name`/`Name` and `value`/`Value`                   |
| `with_entries(f)`                             | `to_entries \| map(f) \| from_entries`                                           |
| `tonumber`                                    | Parse string as number                                                           |
| `tostring`                                    | Convert to string (strings unchanged, others JSON-encoded)                       |
| `tojson` / `fromjson`                         | Serialize/parse embedded JSON strings                                            |
| `reverse`                                     | Reverse array                                                                    |
| `contains(b)`                                 | True if `b` is fully contained in input (recursive for objects/arrays)           |
| `inside(b)`                                   | Inverse of `contains`                                                            |
| `indices(s)`                                  | All positions of `s` in input string/array                                       |
| `index(s)` / `rindex(s)`                      | First/last position of `s`                                                       |
| `startswith(s)` / `endswith(s)`               | Boolean prefix/suffix test                                                       |

### Type Selectors

Filters that pass through only matching types (produce `empty` otherwise):
`arrays`, `objects`, `iterables`, `booleans`, `numbers`, `strings`, `nulls`, `values`, `scalars`, `normals`, `finites`.

## Conditionals and Comparisons

```
if A then B elif C then D else E end
```

Truthiness: only `false` and `null` are falsy. `0`, `""`, `[]`, `{}` are truthy.

| Operator             | Notes                                                                  |
|----------------------|------------------------------------------------------------------------|
| `==`, `!=`           | Deep equality; no implicit type coercion                               |
| `<`, `<=`, `>`, `>=` | Sort order: null < false < true < numbers < strings < arrays < objects |
| `and`, `or`          | Boolean; produce only `true`/`false`                                   |
| `not`                | Builtin function, used as filter: `expr \| not`                        |
| `a // b`             | Alternative -- `a` unless `a` is `false` or `null`, then `b`           |

## select, map, reduce

| Function                        | Behavior                                                        |
|---------------------------------|-----------------------------------------------------------------|
| `select(cond)`                  | Pass input through if `cond` is true; produce `empty` otherwise |
| `map(f)`                        | `[.[] \| f]` -- apply `f` to each element, collect into array   |
| `map_values(f)`                 | `.[] \|= f` -- apply `f` to each value, preserving structure    |
| `reduce .[] as $x (init; expr)` | Accumulate: start from `init`, apply `expr` for each value      |

## Sorting and Grouping

| Function                  | Notes                                                                              |
|---------------------------|------------------------------------------------------------------------------------|
| `sort` / `sort_by(f)`     | Sort array; sort order: null < false < true < numbers < strings < arrays < objects |
| `group_by(f)`             | Group into sub-arrays by `f`; **always sorts**                                     |
| `unique` / `unique_by(f)` | Deduplicate (sorts output)                                                         |
| `min` / `max`             | Min/max of array                                                                   |
| `min_by(f)` / `max_by(f)` | Min/max by expression                                                              |

## String Operations

| Function                                   | Notes                                                      |
|--------------------------------------------|------------------------------------------------------------|
| `split(s)`                                 | Split on literal string `s`                                |
| `join(s)`                                  | Join array with separator `s`                              |
| `test(re)` / `test(re; flags)`             | Boolean regex match (PCRE)                                 |
| `match(re)` / `match(re; flags)`           | Match object: `.string`, `.offset`, `.length`, `.captures` |
| `capture(re)`                              | Named captures to object: `capture("(?<name>...)")`        |
| `scan(re)`                                 | Stream of all non-overlapping matches                      |
| `sub(re; repl)` / `sub(re; repl; flags)`   | Replace first match                                        |
| `gsub(re; repl)` / `gsub(re; repl; flags)` | Replace all matches                                        |
| `ltrimstr(s)` / `rtrimstr(s)`              | Remove literal prefix/suffix                               |
| `ascii_downcase` / `ascii_upcase`          | Case conversion (ASCII only)                               |
| `explode` / `implode`                      | String to/from codepoint array                             |

Regex flags: `g` (global), `i` (case-insensitive), `m` (multiline), `x` (extended), `s` (single-line), `n` (ignore empty), `l` (longest).

### String Interpolation

```
"Hello, \(.name)! You have \(.count) items."
```

Any valid filter inside `\()` within a double-quoted string.

## Format Strings

Use `@name` as a filter or combine with string interpolation.

| Format     | Effect                                                     |
|------------|------------------------------------------------------------|
| `@text`    | `tostring`                                                 |
| `@json`    | Serialize as JSON                                          |
| `@html`    | Escape `<>&'"` as HTML entities                            |
| `@uri`     | Percent-encode                                             |
| `@csv`     | Render array as CSV line (double-quoted strings)           |
| `@tsv`     | Render array as TSV line                                   |
| `@sh`      | Shell-quote (single quotes); arrays become space-separated |
| `@base64`  | Base64 encode (RFC 4648)                                   |
| `@base64d` | Base64 decode                                              |

Combined form: `@uri "https://example.com/q=\(.query)"` -- the literal parts are not escaped, only interpolated expressions are.

## Dates

| Function                       | Notes                                          |
|--------------------------------|------------------------------------------------|
| `now`                          | Current Unix timestamp (float)                 |
| `todate` / `todateiso8601`     | Unix timestamp to ISO 8601 string              |
| `fromdate` / `fromdateiso8601` | ISO 8601 string to Unix timestamp              |
| `strftime(fmt)`                | Format time (GMT); uses C `strftime` format    |
| `strptime(fmt)`                | Parse time string to broken-down time array    |
| `gmtime`                       | Unix timestamp to broken-down time array (UTC) |
| `mktime`                       | Broken-down time array to Unix timestamp       |

ISO 8601 format string: `"%Y-%m-%dT%H:%M:%SZ"`.

## Assignment

| Operator                            | Behavior                                                    |
|-------------------------------------|-------------------------------------------------------------|
| `=`                                 | Plain assignment; RHS receives same input as LHS            |
| `\|=`                               | Update: RHS receives value at LHS path; `empty` RHS deletes |
| `+=`, `-=`, `*=`, `/=`, `%=`, `//=` | Arithmetic update; `a op= b` is `a \|= . op b`              |

The LHS is a path expression (`.foo`, `.[0]`, `.[] \| select(...)`).
Complex assignment: `(.posts[] \| select(.author == "admin") \| .comments) += ["noted"]`.

## CLI Flags

| Flag                      | Effect                                           |
|---------------------------|--------------------------------------------------|
| `-r` / `--raw-output`     | Print strings without JSON quotes                |
| `-R` / `--raw-input`      | Read each line as a string, not JSON             |
| `-e` / `--exit-status`    | Exit 1 if last output is false/null, 5 on error  |
| `-c` / `--compact-output` | One JSON value per line, no pretty-printing      |
| `-n` / `--null-input`     | Use `null` as input; needed for `inputs`         |
| `-s` / `--slurp`          | Read all inputs into a single array              |
| `-j` / `--join-output`    | Like `-r` but no trailing newline                |
| `-S` / `--sort-keys`      | Sort object keys in output                       |
| `-C` / `-M`               | Force color / monochrome                         |
| `-a` / `--ascii-output`   | Escape non-ASCII as `\uXXXX`                     |
| `--unbuffered`            | Flush after each JSON object                     |
| `-f file`                 | Read filter from file                            |
| `--arg name val`          | Bind string to `$name`                           |
| `--argjson name val`      | Bind parsed JSON to `$name`                      |
| `--slurpfile name file`   | Bind array of JSON values from file to `$name`   |
| `--rawfile name file`     | Bind raw file contents as string to `$name`      |
| `--args`                  | Remaining args are strings in `$ARGS.positional` |
| `--jsonargs`              | Remaining args are JSON in `$ARGS.positional`    |
| `--tab`                   | Indent with tabs                                 |
| `--indent n`              | Indent with `n` spaces (max 8)                   |
