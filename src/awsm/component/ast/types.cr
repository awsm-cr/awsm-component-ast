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

  record Field, name : String, type : ValType
  record Case, name : String, type : ValType?

  record RecordDef, fields : Array(Field)
  record VariantDef, cases : Array(Case)
  record ListDef, element : ValType, length : UInt32? = nil
  record TupleDef, types : Array(ValType)
  record FlagsDef, labels : Array(String)
  record EnumDef, labels : Array(String)
  record OptionDef, type : ValType
  record ResultDef, ok : ValType?, error : ValType?
  record OwnDef, resource : UInt32
  record BorrowDef, resource : UInt32
  record StreamDef, element : ValType?
  record FutureDef, element : ValType?
  record MapDef, key : ValType, value : ValType
  record UnionDef, cases : Array(Field)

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

  record CoreModuleExtern, type_index : UInt32
  record FuncExtern, type_index : UInt32
  record ValueExtern, bound : ValueBound
  record TypeExtern, bound : TypeBound
  record ComponentExtern, type_index : UInt32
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

  record ImportDecl, name : ExternName, type : ExternType
  record ExportDecl, name : ExternName, type : ExternType

  # A `(component ...)` or `(instance ...)` type. Only component types may hold
  # `ImportDecl`s.
  class ScopeTypeDef
    enum Kind
      Component
      Instance
    end

    getter kind : Kind
    getter declarations : Array(Declaration)

    def initialize(@kind : Kind, @declarations : Array(Declaration))
    end
  end

  alias TypeDefinition = DefinedValType | FuncTypeDef | ResourceTypeDef | ScopeTypeDef

  # `(type ...)`.
  record TypeDef, type : TypeDefinition

  alias Declaration = CoreTypeDef | TypeDef | Alias | ImportDecl | ExportDecl
end
