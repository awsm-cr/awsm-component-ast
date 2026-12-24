# Resolved component types: indices are gone, and resources are compared by
# identity. Shared by the validator, the runtime and host definitions.
module Awsm::Component::Types
end

require "./types/value_type"
require "./types/compound"
require "./types/func_type"
require "./types/entity"
require "./types/core_types"
require "./types/resolver"
