require "awsm-ast"
require "./awsm/component/ast"
require "./awsm/component/types"
require "./awsm/component/abi/layout"
require "./awsm/component/abi/signature"
require "./awsm/component/semver"
require "./awsm/component/names"

# WebAssembly in pure Crystal, made of the shards at https://github.com/awsm-cr.
module Awsm
end

# The WebAssembly Component Model.
#
# This shard holds what the others build on:
#
# - `AST`, the definitions of a component as written in its binary, which refer
#   to each other by index;
# - `Types`, the resolved types that these definitions describe;
# - `Abi`, how values of these types are laid out in linear memory and passed as
#   core values;
# - `Names` and `Semver`, the rules for names of imports and exports.
module Awsm::Component
end
