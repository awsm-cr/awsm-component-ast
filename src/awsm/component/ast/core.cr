module Awsm::Component::AST
  # A sort of core definition, as used by core exports, aliases and arguments.
  enum CoreSort : UInt8
    Func     = 0x00
    Table    = 0x01
    Memory   = 0x02
    Global   = 0x03
    Tag      = 0x04
    Type     = 0x10
    Module   = 0x11
    Instance = 0x12

    # The name used by the text format.
    def label : String
      to_s.downcase
    end
  end

  # Reference to a core definition by sort and index.
  record CoreSortIndex, sort : CoreSort, index : UInt32

  # A core module embedded in a component. `#bytes` is the exact original binary,
  # `#module` its decoded form.
  class CoreModule
    # Exact original binary encoding of the core module.
    getter bytes : Bytes

    # Decoded core WebAssembly module AST.
    getter module : ::Awsm::AST::Module

    # Creates a `CoreModule` wrapping its raw *bytes* and decoded *module*.
    def initialize(@bytes : Bytes, @module : ::Awsm::AST::Module)
    end
  end

  # `(with name (instance index))`.
  record CoreInstantiateArg, name : String, instance : UInt32

  # A named core export of an inline core instance.
  record CoreInlineExport, name : String, target : CoreSortIndex

  # `(core instance (instantiate module args))`.
  record CoreInstantiate, module_index : UInt32, args : Array(CoreInstantiateArg)

  # `(core instance (export ...)*)`.
  record CoreInlineInstance, exports : Array(CoreInlineExport)

  # Type of a core import or export inside a core module type.
  alias CoreExternType = ::Awsm::AST::Import::Descriptor

  # An import in a core module type.
  record CoreImportDecl, module_name : String, name : String, type : CoreExternType

  # An export in a core module type.
  record CoreExportDecl, name : String, type : CoreExternType

  # An outer alias to a core type, relative to the enclosing scopes.
  record CoreTypeAlias, count : UInt32, index : UInt32

  # A group of possibly mutually recursive core types.
  record CoreRecGroup, types : Array(::Awsm::Types::SubType)

  # A declaration inside a `CoreModuleType`.
  alias CoreModuleDecl = CoreImportDecl | CoreExportDecl | CoreTypeAlias | CoreRecGroup

  # `(core type (module ...))`.
  record CoreModuleType, declarations : Array(CoreModuleDecl)

  # `(core type ...)`.
  record CoreTypeDef, type : CoreRecGroup | CoreModuleType
end
