# awsm-component-ast

> [!WARNING]
> **Experimental.** It does **not** yet handle real Component Model binaries or run components end to end. It is being rebuilt against the official test corpus.

[![CI](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml/badge.svg)](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml)

Syntax tree, types and names of the **WebAssembly Component Model** in pure Crystal. The other component shards build on it; most programs want [`awsm-component-runtime`](https://github.com/awsm-cr/awsm-component-runtime) instead.

```yaml
dependencies:
  awsm-component-ast:
    github: awsm-cr/awsm-component-ast
```

## Contents

- `Awsm::Component::AST`: the definitions of a component, a direct image of the binary format in which definitions refer to each other by index.
- `Awsm::Component::Types`: resolved types without indices. Value types compare by structure, resource types by identity. The size of a type's expansion is bounded, so traversals always end soon.
- `Awsm::Component::Abi`: memory layouts and core signatures as defined by the Canonical ABI, for 32- and 64-bit memories.
- `Awsm::Component::Names` and `Semver`: parsing and matching of import and export names.

```crystal
require "awsm-component-ast"

include Awsm::Component

type = Types::FuncType.build({"path" => Types::STRING}, result: Types::ResultType.new(Types::U64))
type.to_s # => "func(path: string) -> result<u64>"

Names.parse("wasi:http/types@0.2.1").as(Names::InterfaceName).key # => "wasi:http/types@0.2"
```

## Development

```bash
crystal spec
crystal spec -Dmt
crystal tool format --check
```

## License

MIT, see [LICENSE](LICENSE).
