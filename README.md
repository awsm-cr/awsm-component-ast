# awsm-component-ast

[![CI](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml/badge.svg)](https://github.com/awsm-cr/awsm-component-ast/actions/workflows/ci.yml)

WebAssembly Component Model AST (`ComponentAST`) and component type definitions (`ComponentValType`, `ComponentType`, records, variants, resources, streams, futures) for Crystal.

Part of the [`awsm-cr`](https://github.com/awsm-cr) ecosystem.

## Installation

```yaml
dependencies:
  awsm-component-ast:
    github: awsm-cr/awsm-component-ast
```

## Usage

```crystal
require "awsm-component-ast"

comp = Awsm::Component::ComponentAST::Component.new
rec = Awsm::Component::Binary::RecordType.new([
  Awsm::Component::Binary::RecordField.new("name", Awsm::Component::Binary::PrimitiveType::String),
  Awsm::Component::Binary::RecordField.new("age", Awsm::Component::Binary::PrimitiveType::U32),
])
```

## License

MIT — see [LICENSE](LICENSE).
