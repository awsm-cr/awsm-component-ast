module Awsm::Component::Binary
  # Component value type opcodes for the binary type encoding.
  #
  # These opcodes identify different component value types in the binary format.
  # Each type is encoded as a single byte followed by any type-specific data.
  #
  # ## Type Categories
  #
  # - **Primitives** (0x74-0x7f): Basic scalar types
  # - **Containers** (0x6a-0x72): Compound types (record, variant, list, etc.)
  # - **Resources** (0x68-0x69): Owned and borrowed resource handles
  # - **Concurrency** (0x65-0x66): Stream and future types (gated feature)
  #
  # The opcodes are designed to not conflict with core WebAssembly type codes.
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

  # Raised when component binary parsing encounters an error.
  #
  # This includes invalid magic numbers, unsupported versions,
  # malformed sections, or other binary format violations.
  class ComponentError < Exception
  end

  # Component type hierarchy
  alias ComponentType = PrimitiveType | RecordType | VariantType | ListType | TupleType | FlagsType | EnumType | OptionType | ResultType | OwnType | BorrowType

  # Primitive types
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

  # Record type
  class RecordType
    property fields : Array(RecordField)

    def initialize(@fields : Array(RecordField))
    end
  end

  # Record field
  class RecordField
    property name : String
    property type : ComponentType

    def initialize(@name : String, @type : ComponentType)
    end
  end

  # Variant type
  class VariantType
    property cases : Array(VariantCase)

    def initialize(@cases : Array(VariantCase))
    end
  end

  # Variant case
  class VariantCase
    property name : String
    property type : ComponentType?

    def initialize(@name : String, @type : ComponentType? = nil)
    end
  end

  # List type
  class ListType
    property element_type : ComponentType

    def initialize(@element_type : ComponentType)
    end
  end

  # Tuple type
  class TupleType
    property types : Array(ComponentType)

    def initialize(@types : Array(ComponentType))
    end
  end

  # Flags type
  class FlagsType
    property labels : Array(String)

    def initialize(@labels : Array(String))
    end
  end

  # Enum type
  class EnumType
    property cases : Array(String)

    def initialize(@cases : Array(String))
    end
  end

  # Option type
  class OptionType
    property some_type : ComponentType

    def initialize(@some_type : ComponentType)
    end
  end

  # Result type
  class ResultType
    property ok_type : ComponentType
    property err_type : ComponentType

    def initialize(@ok_type : ComponentType, @err_type : ComponentType)
    end
  end

  # Owned resource type
  class OwnType
    property resource_idx : UInt32

    def initialize(@resource_idx : UInt32)
    end
  end

  # Borrowed resource type
  class BorrowType
    property resource_idx : UInt32

    def initialize(@resource_idx : UInt32)
    end
  end
end
