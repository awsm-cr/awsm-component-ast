# The syntax tree of component binaries. It mirrors the binary format's grammar
# one to one: types refer to other types by index, exactly as decoded. See
# `Awsm::Component::Types` for resolved types.
module Awsm::Component::AST
end

require "./ast/core"
require "./ast/component"
require "./ast/types"
require "./ast/canon"
