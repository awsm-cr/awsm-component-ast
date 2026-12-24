# awsm-component-ast

> [!WARNING]
> **Experimental.** It does **not** yet handle real Component Model binaries or run components end to end. It is being rebuilt against the official test corpus.

[![CI](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml/badge.svg)](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml)

Shared Abstract Syntax Tree and type hierarchy for the **WebAssembly Component Model** in pure Crystal.

`awsm-component-ast` decouples the component data model from binary decoding, static validation, and runtime execution so [`awsm-component-wasm`](https://github.com/awsm-cr/awsm-component-wasm), [`awsm-component-validator`](https://github.com/awsm-cr/awsm-component-validator), and [`awsm-component-runtime`](https://github.com/awsm-cr/awsm-component-runtime) can compose cleanly without circular dependencies.

## Features & Capabilities

- **Component Binary AST (`Awsm::Component::ComponentAST`)**:
  - `Component` root node with separate index spaces for core modules, core instances, core types, nested components, component instances, aliases, types, canonicals (`lift`/`lower`/resource ops), start, imports, exports, and values
- **Component Type Hierarchy (`Awsm::Component::Binary`)**:
  - `ComponentValType` binary opcodes (primitives `0x74..0x7f`, containers `0x6a..0x72`, resources `0x68..0x69`, concurrency `stream`/`future` `0x65..0x66`)
  - `ComponentType` union: `PrimitiveType`, `RecordType` (`RecordField`), `VariantType` (`VariantCase`), `ListType`, `TupleType`, `FlagsType`, `EnumType`, `OptionType`, `ResultType`, `OwnType`, `BorrowType`

## Installation

Add `awsm-component-ast` to your `shard.yml`:

```yaml
dependencies:
  awsm-component-ast:
    github: awsm-cr/awsm-component-ast
```

Run `shards install`.

## Usage

```crystal
require "awsm-component-ast"

comp = Awsm::Component::ComponentAST::Component.new

person_type = Awsm::Component::Binary::RecordType.new([
  Awsm::Component::Binary::RecordField.new("name", Awsm::Component::Binary::PrimitiveType::String),
  Awsm::Component::Binary::RecordField.new("age", Awsm::Component::Binary::PrimitiveType::U32),
])

puts "Fields: #{person_type.fields.map(&.name)}"
```

## Development & Testing

```bash
crystal spec
crystal tool format --check
```

## License

MIT — see [LICENSE](LICENSE).
