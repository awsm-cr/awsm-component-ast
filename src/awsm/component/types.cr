# Binary format types, opcodes, and error definitions for the WebAssembly Component Model.
#
# This module provides the low-level value type opcodes (`ComponentValType`),
# the `ComponentType` AST hierarchy for representing component-level value types,
# and `ComponentError` for reporting binary format errors.
#
# ## Example
#
# ```
# record_type = Awsm::Component::Binary::RecordType.new([
#   Awsm::Component::Binary::RecordField.new("name", Awsm::Component::Binary::PrimitiveType::String),
#   Awsm::Component::Binary::RecordField.new("age", Awsm::Component::Binary::PrimitiveType::U32),
# ])
# ```
module Awsm::Component::Binary
  # Component value type opcodes for the binary type encoding.
  #
  # These opcodes identify different component value types in the binary format.
  # Each type is encoded as a single byte followed by any type-specific data.
  #
  # ## Type Categories
  #
  # - **Primitives** (0x73-0x7f): Basic scalar types
  # - **Containers** (0x6a-0x72): Compound types (record, variant, list, etc.)
  # - **Resources** (0x68-0x69): Owned and borrowed resource handles
  # - **Concurrency** (0x65-0x66): Stream and future types (gated feature)
  #
  # The opcodes are designed to not conflict with core WebAssembly type codes.
  #
  # ## Example
  #
  # ```
  # opcode = Awsm::Component::Binary::ComponentValType::String
  # opcode.value # => 0x73_u8
  # ```
  enum ComponentValType : UInt8
    # Primitive types
    Bool         = 0x7f
    S8           = 0x7e
    U8           = 0x7d
    S16          = 0x7c
    U16          = 0x7b
    S32          = 0x7a
    U32          = 0x79
    S64          = 0x78
    U64          = 0x77
    F32          = 0x76
    F64          = 0x75
    Char         = 0x74
    String       = 0x73
    ErrorContext = 0x64 # Gated feature

    # Constructed types
    Record    = 0x72
    Variant   = 0x71
    List      = 0x70
    ListFixed = 0x67 # Gated feature
    Tuple     = 0x6f
    Flags     = 0x6e
    Enum      = 0x6d
    Option    = 0x6b
    Result    = 0x6a
    Own       = 0x69 # Resource ownership
    Borrow    = 0x68 # Resource borrow
    Stream    = 0x66 # Gated concurrency feature
    Future    = 0x65 # Gated concurrency feature
  end

  # Raised when component binary parsing or encoding encounters an error.
  #
  # This includes invalid magic numbers, unsupported versions,
  # malformed sections, or other binary format violations.
  #
  # ## Example
  #
  # ```
  # raise Awsm::Component::Binary::ComponentError.new("Invalid component magic header")
  # ```
  class ComponentError < Exception
  end

  # Union of all component value types supported in the binary type hierarchy.
  alias ComponentType = PrimitiveType | RecordType | VariantType | ListType | TupleType | FlagsType | EnumType | OptionType | ResultType | OwnType | BorrowType

  # Primitive scalar value types in the WebAssembly Component Model.
  #
  # Represents built-in non-compound types such as booleans, signed and unsigned
  # integers, IEEE 754 floating-point numbers, Unicode scalar values (`Char`),
  # and UTF strings (`String`).
  #
  # ## Example
  #
  # ```
  # type = Awsm::Component::Binary::PrimitiveType::U32
  # ```
  enum PrimitiveType
    Bool
    S8
    U8
    S16
    U16
    S32
    U32
    S64
    U64
    F32
    F64
    Char
    String
  end

  # Represents a component `record` type composed of named, typed fields.
  #
  # Records are product types analogous to structs, where each field has a
  # unique name and a `ComponentType`.
  #
  # ## Example
  #
  # ```
  # fields = [
  #   Awsm::Component::Binary::RecordField.new("x", Awsm::Component::Binary::PrimitiveType::F32),
  #   Awsm::Component::Binary::RecordField.new("y", Awsm::Component::Binary::PrimitiveType::F32),
  # ]
  # point = Awsm::Component::Binary::RecordType.new(fields)
  # ```
  class RecordType
    property fields : Array(RecordField)

    # Creates a new `RecordType` with the given list of fields.
    #
    # - `fields`: Ordered array of `RecordField` definitions belonging to the record.
    #
    # Returns a new `RecordType` instance.
    #
    # ```
    # record_type = Awsm::Component::Binary::RecordType.new([
    #   Awsm::Component::Binary::RecordField.new("id", Awsm::Component::Binary::PrimitiveType::U64),
    # ])
    # ```
    def initialize(@fields : Array(RecordField))
    end
  end

  # Represents a single named field within a `RecordType`.
  #
  # ## Example
  #
  # ```
  # field = Awsm::Component::Binary::RecordField.new(
  #   "username",
  #   Awsm::Component::Binary::PrimitiveType::String
  # )
  # ```
  class RecordField
    property name : String
    property type : ComponentType

    # Creates a new `RecordField` with the given name and value type.
    #
    # - `name`: Field identifier name.
    # - `type`: Component value type of the field.
    #
    # Returns a new `RecordField` instance.
    def initialize(@name : String, @type : ComponentType)
    end
  end

  # Represents a component `variant` (tagged union) type.
  #
  # A variant defines a set of named cases, each of which may optionally carry
  # an associated payload `ComponentType`.
  #
  # ## Example
  #
  # ```
  # variant = Awsm::Component::Binary::VariantType.new([
  #   Awsm::Component::Binary::VariantCase.new("none"),
  #   Awsm::Component::Binary::VariantCase.new("some", Awsm::Component::Binary::PrimitiveType::S32),
  # ])
  # ```
  class VariantType
    property cases : Array(VariantCase)

    # Creates a new `VariantType` with the specified cases.
    #
    # - `cases`: Ordered array of `VariantCase` definitions for this variant.
    #
    # Returns a new `VariantType` instance.
    #
    # ```
    # variant = Awsm::Component::Binary::VariantType.new([
    #   Awsm::Component::Binary::VariantCase.new("ok", Awsm::Component::Binary::PrimitiveType::String),
    #   Awsm::Component::Binary::VariantCase.new("err"),
    # ])
    # ```
    def initialize(@cases : Array(VariantCase))
    end
  end

  # Represents a single case within a `VariantType`.
  #
  # A case always has a `name` and may optionally carry a payload `type`.
  #
  # ## Example
  #
  # ```
  # empty_case = Awsm::Component::Binary::VariantCase.new("idle")
  # typed_case = Awsm::Component::Binary::VariantCase.new("active", Awsm::Component::Binary::PrimitiveType::U32)
  # ```
  class VariantCase
    property name : String
    property type : ComponentType?

    # Creates a new `VariantCase` with a name and an optional payload type.
    #
    # - `name`: Identifier name of the variant case.
    # - `type`: Optional payload `ComponentType` carried by this case (defaults to `nil`).
    #
    # Returns a new `VariantCase` instance.
    def initialize(@name : String, @type : ComponentType? = nil)
    end
  end

  # Represents a variable-length homogeneous `list<T>` component type.
  #
  # ## Example
  #
  # ```
  # byte_list = Awsm::Component::Binary::ListType.new(Awsm::Component::Binary::PrimitiveType::U8)
  # ```
  class ListType
    property element_type : ComponentType

    # Creates a new `ListType` for elements of the given type.
    #
    # - `element_type`: The `ComponentType` of each element in the list.
    #
    # Returns a new `ListType` instance.
    #
    # ```
    # string_list = Awsm::Component::Binary::ListType.new(Awsm::Component::Binary::PrimitiveType::String)
    # ```
    def initialize(@element_type : ComponentType)
    end
  end

  # Represents a fixed-length heterogeneous `tuple<T0, T1, ...>` component type.
  #
  # ## Example
  #
  # ```
  # pair = Awsm::Component::Binary::TupleType.new([
  #   Awsm::Component::Binary::PrimitiveType::String,
  #   Awsm::Component::Binary::PrimitiveType::U32,
  # ] of Awsm::Component::Binary::ComponentType)
  # ```
  class TupleType
    property types : Array(ComponentType)

    # Creates a new `TupleType` with the given ordered element types.
    #
    # - `types`: Array of `ComponentType` values representing each tuple element position.
    #
    # Returns a new `TupleType` instance.
    def initialize(@types : Array(ComponentType))
    end
  end

  # Represents a component `flags` bitset type with named boolean flags.
  #
  # Each label corresponds to a single bit in the flags representation.
  #
  # ## Example
  #
  # ```
  # perms = Awsm::Component::Binary::FlagsType.new(["read", "write", "execute"])
  # ```
  class FlagsType
    property labels : Array(String)

    # Creates a new `FlagsType` with the given flag labels.
    #
    # - `labels`: Ordered array of flag names.
    #
    # Returns a new `FlagsType` instance.
    def initialize(@labels : Array(String))
    end
  end

  # Represents a component `enum` type with named unit cases (no payloads).
  #
  # ## Example
  #
  # ```
  # color = Awsm::Component::Binary::EnumType.new(["red", "green", "blue"])
  # ```
  class EnumType
    property cases : Array(String)

    # Creates a new `EnumType` with the given case names.
    #
    # - `cases`: Ordered array of enum case identifiers.
    #
    # Returns a new `EnumType` instance.
    def initialize(@cases : Array(String))
    end
  end

  # Represents a component `option<T>` type for optional values.
  #
  # Equivalent to a variant with `none` and `some(T)` cases.
  #
  # ## Example
  #
  # ```
  # opt_str = Awsm::Component::Binary::OptionType.new(Awsm::Component::Binary::PrimitiveType::String)
  # ```
  class OptionType
    property some_type : ComponentType

    # Creates a new `OptionType` wrapping the given inner type.
    #
    # - `some_type`: The `ComponentType` present when the option has a value.
    #
    # Returns a new `OptionType` instance.
    def initialize(@some_type : ComponentType)
    end
  end

  # Represents a component `result<T, E>` type for fallible operations.
  #
  # Holds both the success (`ok_type`) and failure (`err_type`) payload types.
  #
  # ## Example
  #
  # ```
  # res = Awsm::Component::Binary::ResultType.new(
  #   Awsm::Component::Binary::PrimitiveType::U32,
  #   Awsm::Component::Binary::PrimitiveType::String
  # )
  # ```
  class ResultType
    property ok_type : ComponentType
    property err_type : ComponentType

    # Creates a new `ResultType` with the given `ok` and `err` types.
    #
    # - `ok_type`: The `ComponentType` returned on success.
    # - `err_type`: The `ComponentType` returned on error.
    #
    # Returns a new `ResultType` instance.
    def initialize(@ok_type : ComponentType, @err_type : ComponentType)
    end
  end

  # Represents an owned resource handle type (`own<R>`).
  #
  # Ownership grants the holder the responsibility to eventually drop the
  # referenced resource.
  #
  # ## Example
  #
  # ```
  # owned_handle = Awsm::Component::Binary::OwnType.new(0_u32)
  # ```
  class OwnType
    property resource_idx : UInt32

    # Creates a new `OwnType` referencing a resource type by index.
    #
    # - `resource_idx`: Index of the resource type in the component's type index space.
    #
    # Returns a new `OwnType` instance.
    def initialize(@resource_idx : UInt32)
    end
  end

  # Represents a borrowed resource handle type (`borrow<R>`).
  #
  # Borrowing provides temporary, non-owning access to a resource for the
  # duration of a function call.
  #
  # ## Example
  #
  # ```
  # borrowed_handle = Awsm::Component::Binary::BorrowType.new(0_u32)
  # ```
  class BorrowType
    property resource_idx : UInt32

    # Creates a new `BorrowType` referencing a resource type by index.
    #
    # - `resource_idx`: Index of the resource type in the component's type index space.
    #
    # Returns a new `BorrowType` instance.
    def initialize(@resource_idx : UInt32)
    end
  end
end
