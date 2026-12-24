require "awsm-ast"
require "./awsm/component/types"
require "./awsm/component/component_ast"
require "./awsm/component/ast"
require "./awsm/component/type_system"
require "./awsm/component/semver"
require "./awsm/component/names"

# WebAssembly Component Model implementation for Crystal.
#
# This module implements the [WebAssembly Component Model](https://github.com/WebAssembly/component-model),
# which provides a higher-level abstraction over core WebAssembly modules. The Component Model enables:
#
# - **Interface Types**: Rich type system including records, variants, resources, and more
# - **Composition**: Combining multiple WebAssembly modules and components
# - **Virtualization**: Creating component instances with imports satisfied by other components
# - **Canonical ABI**: Standardized data representation for passing values between components
#
# ## Key Concepts
#
# ### Components vs Modules
#
# A **component** is a higher-level construct that wraps core WebAssembly modules and provides
# a richer interface. Components can:
# - Import and export typed interfaces (not just functions)
# - Contain nested components
# - Define custom types (records, variants, enums, flags, resources)
# - Use the Canonical ABI for value passing
#
# ### WIT (WebAssembly Interface Types)
#
# WIT is a textual format for defining component interfaces. Example:
#
# ```wit
# interface example {
#   record person {
#     name: string,
#     age: u32,
#   }
#
#   greet: func(p: person) -> string;
# }
# ```
#
# See `Awsm::Component::WIT` (`awsm-wit`) for parsing and printing WIT files.
#
# ### Binary Format
#
# Components are encoded in a binary format similar to core WebAssembly but with additional
# sections for component-specific features. See `Awsm::Component::Binary` (`awsm-component-wasm`)
# for parsing and encoding.
#
# ### Canonical ABI
#
# The Canonical ABI defines how component values are represented in linear memory and passed
# between components. It handles:
# - **Lifting**: Converting flat core values to rich component values
# - **Lowering**: Converting component values to flat core values
# - String encoding (UTF-8, UTF-16, Compact UTF-16)
# - Memory management (allocation via realloc)
#
# See `Awsm::Component::CanonicalABI` (`awsm-component-runtime`) for the implementation.
#
# ## Example
#
# ```
# require "awsm-component-ast"
#
# component = Awsm::Component::ComponentAST::Component.new
# component.imports << Awsm::Component::ComponentAST::Import.new(
#   "logger",
#   Awsm::Component::ComponentAST::ImportFunc.new(0_u32)
# )
# ```
module Awsm::Component
end
