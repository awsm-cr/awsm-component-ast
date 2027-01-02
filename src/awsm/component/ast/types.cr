module Awsm::Component::AST
  # Primitive value types, numbered by their binary opcode.
  enum Primitive : UInt8
    ErrorContext = 0x64
    String       = 0x73
    Char         = 0x74
    F64          = 0x75
    F32          = 0x76
    U64          = 0x77
    S64          = 0x78
    U32          = 0x79
    S32          = 0x7a
    U16          = 0x7b
    S16          = 0x7c
    U8           = 0x7d
    S8           = 0x7e
    Bool         = 0x7f

    # The name used by WIT and the text format.
    def label : ::String
      error_context? ? "error-context" : to_s.downcase
    end
  end

  # A value type reference: a primitive, or an index into the type index space.
  alias ValType = Primitive | UInt32

  # A field of a record or union, or a parameter of a function.
  record Field, name : String, type : ValType
  # A case of a variant, which may carry a value.
  record Case, name : String, type : ValType?

  # `(record (field ...)...)`.
  record RecordDef, fields : Array(Field)
  # `(variant (case ...)...)`.
  record VariantDef, cases : Array(Case)
  # `(list type)`, with a length if that is fixed.
  record ListDef, element : ValType, length : UInt32? = nil
  # `(tuple type...)`.
  record TupleDef, types : Array(ValType)
  # `(flags "label"...)`.
  record FlagsDef, labels : Array(String)
  # `(enum "label"...)`.
  record EnumDef, labels : Array(String)
  # `(option type)`.
  record OptionDef, type : ValType
  # `(result type? (error type)?)`.
  record ResultDef, ok : ValType?, error : ValType?
  # `(own resource)`: a handle that is passed on.
  record OwnDef, resource : UInt32
  # `(borrow resource)`: a handle that is only lent for a call.
  record BorrowDef, resource : UInt32
  # `(stream type?)`.
  record StreamDef, element : ValType?
  # `(future type?)`.
  record FutureDef, element : ValType?
  # `(map key value)`.
  record MapDef, key : ValType, value : ValType
  # A union of record-like cases, by position.
  record UnionDef, cases : Array(Field)

  # Any component value type definition in the syntax tree.
  alias DefinedValType = Primitive | RecordDef | VariantDef | ListDef | TupleDef | FlagsDef | EnumDef |
                         OptionDef | ResultDef | OwnDef | BorrowDef | StreamDef | FutureDef | MapDef | UnionDef

  # `(func async? (param ...)* (result ...)?)`.
  record FuncTypeDef, params : Array(Field), result : ValType?, async : Bool = false

  # `(resource (rep ...) (dtor ...)?)`.
  record ResourceTypeDef, rep : ::Awsm::Types::ValueType, destructor : UInt32?

  # `(eq index)` or `(sub resource)` when `index` is nil.
  record TypeBound, index : UInt32?

  # `(eq index)` or an explicit type.
  record ValueBound, equal_to : UInt32?, type : ValType?

  # The type of an imported or exported core module.
  record CoreModuleExtern, type_index : UInt32
  # The type of an imported or exported function.
  record FuncExtern, type_index : UInt32
  # The type of an imported or exported value.
  record ValueExtern, bound : ValueBound
  # The bound of an imported or exported type.
  record TypeExtern, bound : TypeBound
  # The type of an imported or exported component.
  record ComponentExtern, type_index : UInt32
  # The type of an imported or exported instance.
  record InstanceExtern, type_index : UInt32

  # The type of an import or export.
  alias ExternType = CoreModuleExtern | FuncExtern | ValueExtern | TypeExtern | ComponentExtern | InstanceExtern

  # Name plus attributes of an import or export.
  record ExternName, name : String, implements : String? = nil, version_suffix : String? = nil, external_id : String? = nil do
    # Whether any attribute is present.
    def attributes? : Bool
      !!(implements || version_suffix || external_id)
    end
  end

  # An import in a component type.
  record ImportDecl, name : ExternName, type : ExternType
  # An export in a component or instance type.
  record ExportDecl, name : ExternName, type : ExternType

  # A `(component ...)` or `(instance ...)` type. Only component types may hold
  # `ImportDecl`s.
  class ScopeTypeDef
    # Whether a type is that of a component or of an instance.
    enum Kind
      Component
      Instance
    end

    # Whether this scope type describes a component or an instance.
    getter kind : Kind

    # Declarations contained in this scope type, in order.
    getter declarations : Array(Declaration)

    # Creates a scope type definition of *kind* with *declarations*.
    def initialize(@kind : Kind, @declarations : Array(Declaration))
    end
  end

  # Any type body that can appear inside a `TypeDef`.
  alias TypeDefinition = DefinedValType | FuncTypeDef | ResourceTypeDef | ScopeTypeDef

  # `(type ...)`.
  record TypeDef, type : TypeDefinition

  # A declaration inside a `ScopeTypeDef`.
  alias Declaration = CoreTypeDef | TypeDef | Alias | ImportDecl | ExportDecl
end
