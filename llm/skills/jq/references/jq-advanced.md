# jq Advanced Reference

Advanced language features for jq 1.6. Read `SKILL.md` for core
filters, builtins, and CLI flags.

## Variable Binding: `as`

```jq
expr as $var | ...
```

Bind the output of `expr` to `$var` for the rest of the pipeline.
Variables are immutable and lexically scoped.

```jq
.realnames as $names | .posts[] | {title, author: $names[.author]}
```

### Destructuring

```jq
. as {realnames: $names, posts: [$first, $second]} | ...
. as [$a, $b, {c: $c}] | ...
```

Array destructuring binds by index (missing elements bind to `null`).
Object destructuring binds by key.

### Scoping

Variables are scoped over the rest of the expression that defines them.
`.a as $x | (.b | $x)` works; `(.a as $x | .b) | $x` does not.
A new binding with the same name shadows the old one within its scope.

## Defining Functions: `def`

```jq
def name: body;
def name(arg1; arg2): body;
```

Arguments are **filters** (callbacks), not values. The argument is
re-evaluated each time it appears in the body, with whatever `.` is
at that point.

```jq
def double(f): f | f;
5 | double(. * 2)    # => 20 (not 10)
```

For value semantics, bind the argument to a variable:

```jq
def addvalue(f): f as $f | map(. + $f);
def addvalue($f): map(. + $f);          # shorthand
```

Multiple definitions with the same name but different arities are
separate functions. A redefinition replaces the previous one only for
subsequent references.

### Recursion

Recursive functions are permitted. Tail calls are optimized when the
expression to the left of the recursive call produces at most one
output per input.

```jq
def until(cond; update):
  def _until: if cond then . else (update | _until) end;
  _until;

def while(cond; update):
  def _while: if cond then ., (update | _while) else empty end;
  _while;

def repeat(exp):
  def _repeat: exp, _repeat;
  _repeat;
```

## `try`/`catch` and `?`

```jq
try expr catch handler       # handler receives error message as string
try expr                     # suppress errors (use empty as handler)
expr?                        # postfix shorthand for try expr
```

```jq
try .a catch ". is not an object"
[.[] | try .a]               # skip elements where .a raises an error
try error("fail") catch .    # => "fail"
```

### Breaking Out of Control Structures

```jq
label $out | reduce .[] as $item (null;
  if .== false then break $out else ... end)
```

`break $label` causes the nearest `label $label` to produce `empty`.
The label must be lexically visible from the break.

## `$ENV` and `env`

```jq
$ENV.HOME     # read an environment variable
env.PATH      # alternative: env is a builtin producing the env object
```

Both are read-only. To pass external values, use `--arg`/`--argjson`.

## Generators and Limits

| Function                         | Behavior                           |
|----------------------------------|------------------------------------|
| `limit(n; expr)`                 | First `n` outputs of `expr`        |
| `first(expr)`                    | First output of `expr`             |
| `last(expr)`                     | Last output of `expr`              |
| `nth(n; expr)`                   | Nth output (0-based)               |
| `first` / `last`                 | First/last element of input array  |
| `nth(n)`                         | Nth element of input array         |
| `isempty(expr)`                  | True if `expr` produces no outputs |
| `range(a;b)` / `range(a;b;step)` | Number sequence generator          |

## Looping Constructs

### `while(cond; update)`

Emit `.`, then apply `update` and emit again, repeating while `cond`
is true.

```jq
[while(. < 100; . * 2)]     # input 1 => [1,2,4,8,16,32,64]
```

### `until(cond; update)`

Apply `update` repeatedly until `cond` is true, then emit.

```jq
0 | until(. >= 10; . + 3)   # => 12
```

### `recurse(f)` / `recurse(f; cond)` / `recurse`

Recursively apply `f`, emitting each intermediate value.
`recurse` without arguments is `recurse(.[]?)` (depth-first traversal).

```jq
recurse(.children[]) | .name    # extract names from tree structure
```

## `foreach`

```jq
foreach expr as $var (init; update)
foreach expr as $var (init; update; extract)
```

Like `reduce` but can emit intermediate values. For each output of
`expr`, evaluate `update` to produce a new state; optionally apply
`extract` to emit an output.

```jq
# Running total, emitting intermediate sums
[foreach .[] as $x (0; . + $x)]
# [1,2,3,4,5] => [1,3,6,10,15]

# Running total with extract to reshape each emission
[foreach .[] as $x (0; . + $x; {running: ., item: $x})]
# [1,2,3] => [{"running":1,"item":1},{"running":3,"item":2},{"running":6,"item":3}]
```

## I/O

| Function            | Behavior                                                            |
|---------------------|---------------------------------------------------------------------|
| `input`             | Read one JSON value from stdin/files                                |
| `inputs`            | Read all remaining JSON values (requires `-n` flag)                 |
| `debug`             | Print `["DEBUG:", value]` to stderr; pass value through             |
| `stderr`            | Print input to stderr raw (no decoration, no newline); pass through |
| `input_filename`    | Name of file currently being filtered                               |
| `input_line_number` | Line number of current input                                        |

`inputs` is the streaming counterpart of `--slurp`. Use `-n` to
suppress normal input reading, then `inputs` to consume:

```bash
jq -n '[inputs | select(.level == "error")]' *.json
```

## Path Expressions

| Function        | Behavior                                                          |
|-----------------|-------------------------------------------------------------------|
| `path(expr)`    | Array representation of path (strings for keys, ints for indices) |
| `paths`         | All paths in input                                                |
| `paths(filter)` | Paths where value matches filter; e.g., `paths(scalars)`          |
| `getpath(p)`    | Value at path `p`                                                 |
| `setpath(p; v)` | Set value at path `p` to `v` (returns modified input)             |
| `delpaths(ps)`  | Delete array of paths                                             |
| `leaf_paths`    | Alias for `paths(scalars)` (deprecated)                           |

```jq
path(.a[0].b)                  # => ["a",0,"b"]
getpath(["a","b"])             # => value at .a.b
setpath(["a","b"]; 1)          # => {"a":{"b":1}} (from null input)
[paths(type == "string")]      # all paths to string values
```

## SQL-Style Operators

| Function                              | Behavior                                                      |
|---------------------------------------|---------------------------------------------------------------|
| `INDEX(stream; expr)`                 | Build lookup object: `{(expr): item}` for each item in stream |
| `IN(stream)`                          | True if `.` appears in stream                                 |
| `IN(source; s)`                       | True if any value in `source` appears in `s`                  |
| `JOIN($idx; stream; expr; join_expr)` | Join stream to index by expr                                  |
| `JOIN($idx; stream; expr)`            | Same with `.` as join expression                              |
| `JOIN($idx; expr)`                    | Join input to index by expr                                   |

```jq
# Build a lookup map from an array
INDEX(.[]; .id)

# Check membership
.name | IN("alice", "bob", "carol")

# Join two datasets
INDEX(.users[]; .id) as $users |
  [.orders[] | . + {user: $users[.user_id]}]
```

## Streaming

The `--stream` flag parses input as a stream of `[path, leaf-value]`
pairs (scalars, empty arrays, empty objects) and `[path]` (end of
array/object). Use for very large JSON where loading the full structure
is impractical.

| Function                | Behavior                      |
|-------------------------|-------------------------------|
| `tostream`              | Convert value to stream form  |
| `fromstream(expr)`      | Reconstruct value from stream |
| `truncate_stream(expr)` | Remove leading path elements  |

```bash
# Process large file in streaming fashion
jq --stream 'select(.[0][0] == "target_key")' huge.json
```

## Modules

Modules are `.jq` files. Default search path: `~/.jq`,
`$ORIGIN/../lib/jq`, `$ORIGIN/../lib`. Override with `-L`.

```jq
import "path/to/module" as MOD;       # prefix symbols with MOD::
include "path/to/module";             # import into current namespace
import "path/to/data" as $DATA;       # import .json file as $DATA::DATA

module { version: 1 };                # optional metadata
```

`modulemeta` takes a module name and returns its metadata including
`deps`.

## Additional Builtins

| Function          | Behavior                                                                 |
|-------------------|--------------------------------------------------------------------------|
| `walk(f)`         | Apply `f` depth-first to every component                                 |
| `builtins`        | List all builtins as `["name/arity", ...]`                               |
| `$__loc__`        | Object with `file` and `line` of current position                        |
| `bsearch(x)`      | Binary search in sorted array; returns index or `(-1 - insertion_point)` |
| `combinations`    | All combinations of elements from arrays in input array                  |
| `combinations(n)` | All combinations of `n` repetitions of input array                       |
| `transpose`       | Transpose matrix (array of arrays); pads with null                       |

### Math Functions

Standard C math library functions (IEEE754 double precision):

- One-argument: `acos`, `asin`, `atan`, `ceil`, `cos`, `exp`, `floor`,
  `log`, `log2`, `log10`, `round`, `sin`, `sqrt`, `tan`, `fabs`,
  `trunc`, `rint`, `nearbyint`, `significand`, and others.
- Two-argument: `atan2`, `pow`, `fmax`, `fmin`, `hypot`, `remainder`,
  and others.
- Three-argument: `fma`.
- Special values: `infinite`, `nan`, `isinfinite`, `isnan`, `isnormal`,
  `isfinite`.
