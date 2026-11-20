# yq, xq, tomlq: jq for YAML, XML, and TOML

`yq`, `xq`, and `tomlq` are thin wrappers from the Python `yq` package
(<https://github.com/kislyuk/yq>). Each transcodes its input format to
JSON, pipes it through `jq`, and optionally transcodes the result back.

**The filter language is jq.** Everything in `SKILL.md`,
`jq-patterns.md`, and `jq-advanced.md` applies unchanged. This file
covers only the wrapper-specific behavior.

## Identifying the Implementation

There are two unrelated tools named `yq`. This reference describes the
Python one. Confirm with:

```bash
yq --version
# yq 4.1.2
# jq-1.6
```

If the output does not include a `jq` version line, the installed `yq`
is the Go implementation (`mikefarah/yq`), which has a **different**
filter language, and nothing here applies.

`xq --version` and `tomlq --version` print the same two-line form.

To install, `uv tool install yq` puts all three on PATH. They call the
`jq` already on PATH, which must be installed separately: the version
line and any errors from unknown flags come from that `jq`.

## Destructive Operations: FORBIDDEN

The shell-redirect hazard from `SKILL.md` applies identically:

- `yq -y '.' f.yaml > f.yaml` -- **data loss**
- `xq -x '.' f.xml > f.xml` -- **data loss**
- `tomlq -t '.' f.toml > f.toml` -- **data loss**
- Same for `| sponge` and `| tee` onto the input file

Unlike bare `jq`, these wrappers provide a safe in-place flag:

```bash
yq    -y -i '.name = "app"'  config.yaml
yq    -Y -i '.name = "app"'  config.yaml   # also preserves comments
xq    -x -i '.root.a = "1"'  data.xml
tomlq -t -i '.owner.n = "p"' config.toml
```

`-i` requires an output-format flag. Without one:

```
yq: -i/--in-place can only be used with -y/-Y/-t/-T/-x
```

`-i` takes no backup. For anything you cannot regenerate, write to a
temporary file and `mv` instead.

## Output Format Flags

By default **all three emit JSON**, not their input format. Round-trip
requires an explicit flag.

| Tool    | Flag                     | Effect                                             |
|---------|--------------------------|----------------------------------------------------|
| `yq`    | `-y` / `--yaml-output`   | Emit YAML                                          |
| `yq`    | `-Y` / `--yaml-roundtrip`| Emit YAML preserving comments, styles, and tags    |
| `xq`    | `-x` / `--xml-output`    | Emit XML                                           |
| `tomlq` | `-t` / `--toml-output`   | Emit TOML                                          |
| `tomlq` | `-T` / `--toml-roundtrip`| Emit TOML preserving comments and scalar types     |

All jq flags pass through: `-r`, `-c`, `-e`, `-s`, `-S`, `--arg`,
`--argjson`, `--slurpfile`, etc.

```bash
yq -r '.metadata.name' pod.yaml
yq -r --arg ns kube-system '.items[] | select(.metadata.namespace == $ns) | .metadata.name' all.yaml
xq -r '.root.item[]["@id"]' data.xml
tomlq -r '.package.version' Cargo.toml
```

Parse errors exit 1 for all three. `-e` behaves as in jq.

## yq Specifics

### Multi-document YAML

Each `---`-separated document becomes a separate JSON value, exactly
like a stream of JSON inputs to jq.

```bash
yq '.kind' k8s.yaml          # one output per document
yq -s '.' k8s.yaml           # slurp all documents into one array
yq -n '[inputs.kind]' k8s.yaml
```

With `-y`, multiple outputs are re-emitted with `---` separators.

### Markdown Front Matter

No front-matter support. Go `yq`'s `--front-matter=extract` is passed
through to `jq`, which rejects it (`jq: Unknown option`, exit 2).
Feeding the whole `.md` file parses the body as further YAML documents
and fails (`ScannerError`, exit 1) as soon as the body contains
something like `key: value` mid-line.

Extract the block between the first two `---` lines first:

```bash
awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f' doc.md | yq -r '.name'
```

### Scalar Resolution

YAML scalars are resolved by PyYAML before jq sees them. Measured on
yq 4.1.2:

| YAML input | JSON value |
|------------|------------|
| `true`     | `true`     |
| `yes`      | `"yes"`    |
| `on`       | `"on"`     |
| `~`        | `null`     |
| `null`     | `null`     |
| (empty)    | `null`     |
| `010`      | `10`       |
| `0o10`     | `8`        |
| `0x10`     | `16`       |

Do not assume `yes`/`no`/`on`/`off` are booleans; compare against the
strings, or normalize first. Verify with `yq -c .` on the actual file
before writing a filter that depends on a scalar's type.

On output, `-y` defaults to YAML 1.1 grammar and quotes `'on'`,
`'yes'`, and similar to keep them from being read back as booleans.
`--yaml-output-grammar-version 1.2` emits them bare.

### Anchors and Aliases Are Expanded

Anchors (`&a`) and aliases (`*a`) are resolved to their full value on
input and are **not** reconstructed on output, not even under `-Y`:

```yaml
# input                # yq -Y '.' output
anchor: &a {x: 1}      anchor: {x: 1}
ref: *a                ref: {x: 1}
```

A round-trip through `yq` therefore duplicates anchored content. If a
file's anchors are load-bearing (Docker Compose, GitLab CI templates),
do not round-trip it in place.

### `-Y` Leaks Metadata Keys Into the Filter

`-Y` preserves comments, flow style, and custom tags by injecting extra
items into the JSON that jq sees:

```bash
$ yq -Y 'keys' tag.yaml
- __yq_style_10NiHRqqMAh4aWGG3PJAvlhxRj6TwUSZmreEXg==__
- __yq_style_q9N1NMfZou+5Rl3pMc1wVf/biHlWOumAeNbW1Q==__
- __yq_tag_q9N1NMfZou+5Rl3pMc1wVf/biHlWOumAeNbW1Q==__
- a
- list
```

Injection is triggered by comments (`__yq_comment_before_*`), flow
style (`{a: 1}`, `[1, 2]`), quoted scalars, block literals (`|`, `>`),
and custom tags (`__yq_style_*`, `__yq_tag_*`). Only fully plain
block-style YAML with no comments is clean -- which is rare in a real
configuration file.

So `-Y` is unsafe with any filter that enumerates or counts structure:
`keys`, `length`, `to_entries`, `with_entries`, `map_values`,
`..`, `walk`, `paths`. Use `-Y` only for targeted assignments
(`.a.b = "x"`, `del(.c)`). Use `-y` when the filter reshapes the
document; comments, styles, and tags are lost, but the JSON is clean.

### Duplicate Keys

Silently resolved last-wins. `{a: 1, a: 2}` becomes `{"a":2}` with no
warning.

## xq Specifics

XML has no native types or arrays, so the JSON mapping is lossy in both
directions.

| XML construct                     | JSON representation                         |
|-----------------------------------|---------------------------------------------|
| Attribute `attr="v"`              | `"@attr": "v"`                              |
| Text alongside attributes         | `"#text": "..."`                            |
| Text with no attributes           | bare string value                           |
| Element appearing once            | scalar or object -- **not** an array        |
| Element appearing more than once  | array                                       |
| Empty element `<empty/>`          | `null`                                      |

```bash
$ printf '<r attr="v"><item id="1">first</item><item id="2">second</item><empty/></r>' | xq -c .
{"r":{"@attr":"v","item":[{"@id":"1","#text":"first"},{"@id":"2","#text":"second"}],"empty":null}}

$ printf '<r><item>only</item></r>' | xq -c .
{"r":{"item":"only"}}
```

### Everything Is a String

There is no numeric or boolean inference: `<n>42</n>` becomes
`{"n":"42"}`. Use `tonumber` before arithmetic or comparison.

### The Cardinality Trap

The single-vs-array difference is the most common source of broken
filters: `.r.item[]` works on a two-item document and errors on a
one-item document. Two fixes:

```bash
xq -r '.r.item | if type == "array" then .[] else . end' data.xml
xq -r --xml-force-list item '.r.item[]' data.xml   # always an array
```

`--xml-force-list ELT` may be repeated for multiple element names.

### Other xq Flags

| Flag                         | Effect                                                     |
|------------------------------|------------------------------------------------------------|
| `--xml-short-empty-elements` | Emit `<e/>` instead of `<e></e>` when writing XML          |
| `--xml-root NAME`            | Wrap output in a `NAME` element; needed for fragments      |
| `--xml-force-list ELT`       | Always represent `ELT` as an array (repeatable)            |
| `--xml-dtd`                  | Preserve the document type definition                      |
| `--xml-item-depth N`         | Stream items at depth `N` instead of loading the whole file|

## tomlq Specifics

### Datetimes Become Strings

TOML datetimes and dates have no JSON equivalent, so they arrive as
strings:

```bash
$ printf 'd = 1979-05-27T07:32:00Z\nld = 1979-05-27\n' | tomlq -c .
{"d":"1979-05-27T07:32:00+00:00","ld":"1979-05-27"}
```

`-t` writes them back as **quoted strings**, silently changing the
type. `-T` restores real TOML datetimes:

```bash
$ tomlq -t . d.toml          $ tomlq -T . d.toml
d = "1979-05-27T07:32:00+00:00"   d = 1979-05-27T07:32:00Z
ld = "1979-05-27"                 ld = 1979-05-27
```

Use `-T` for any file containing dates, times, or comments you need to
keep.

### `inf` Produces Invalid JSON

TOML `inf` is emitted as the bare token `DBL_MAX`, which is not valid
JSON:

```bash
$ printf 'i = inf\n' | tomlq -c .
{"i":DBL_MAX}
```

Piping that to another JSON consumer fails, and `-t` aborts:

```
tomlq: Error running jq: JSONDecodeError: Expecting value: line 5 column 10 (char 82).
```

Strip or replace infinite values before round-tripping.

### Structure Mapping

Standard: `[table]` becomes a nested object, `[[array_of_tables]]`
becomes an array of objects.

```bash
$ printf 'title = "x"\n[owner]\nname = "pang"\n[[fruit]]\nn = "apple"\n' | tomlq -c .
{"title":"x","owner":{"name":"pang"},"fruit":[{"n":"apple"}]}
```

## Choosing a Tool

| Input                | Command  |
|----------------------|----------|
| JSON                 | `jq`     |
| YAML                 | `yq`     |
| XML, HTML-as-XML     | `xq`     |
| TOML                 | `tomlq`  |

Cross-format conversion falls out of the flag combinations:

```bash
yq    -c '.'  config.yaml  > config.json    # YAML -> JSON
yq    -y '.'  config.json                   # JSON -> YAML  (JSON is valid YAML)
tomlq -c '.'  Cargo.toml   > cargo.json     # TOML -> JSON
xq    -c '.'  data.xml     > data.json      # XML  -> JSON
```

The input format is fixed by which binary you invoke; only the output
format is selectable.

Using the wrong binary for the input is not reliably caught. `tomlq`
on YAML raises a decode error and exits 1, but `yq` on XML succeeds
and returns the whole document as a single YAML string:

```bash
$ printf '<r><a>1</a></r>' | yq -c .
"<r><a>1</a></r>"
```

Match the binary to the input format.

## Wrapper Gotchas Summary

| Gotcha                                | Consequence                              | Fix                                        |
|---------------------------------------|------------------------------------------|--------------------------------------------|
| Forgetting `-y`/`-x`/`-t`             | Output is JSON, not the input format     | Add the output flag                        |
| `-i` without an output flag           | Hard error, no edit performed            | Combine `-i` with `-y`/`-Y`/`-x`/`-t`/`-T` |
| `yq -Y` with `keys`/`length`/`walk`   | `__yq_style_*` keys pollute results      | Use `-y`, or a targeted assignment filter  |
| Round-tripping YAML with anchors      | Anchors expand and duplicate content     | Do not round-trip; edit by hand            |
| `yq` on a Markdown file               | Body parsed as YAML; `ScannerError`      | Extract front matter with `awk` first      |
| Treating YAML `yes`/`on` as boolean   | Comparison against `true` never matches  | Compare against the string                 |
| `xq` single-element access with `[]`  | Errors on documents with one occurrence  | `--xml-force-list ELT`                     |
| `xq` arithmetic on element text       | Values are strings                       | `tonumber`                                 |
| `tomlq -t` on a file with datetimes   | Datetimes silently become quoted strings | Use `-T`                                   |
| `tomlq` on a file containing `inf`    | Emits invalid JSON (`DBL_MAX`)           | Strip infinite values first                |
| Assuming Go `yq` syntax               | Filters silently differ                  | Check `yq --version` for a jq version line |
