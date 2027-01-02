module Awsm::Component::AST
  # A sort of component-level definition.
  enum Sort : UInt8
    Func      = 0x01
    Value     = 0x02
    Type      = 0x03
    Component = 0x04
    Instance  = 0x05

    # The name used by the text format.
    def label : ::String
      to_s.downcase
    end
  end

  # Reference to a component-level or core definition.
  record SortIndex, sort : Sort | CoreSort, index : UInt32

  # `(with "name" ...)`.
  record InstantiateArg, name : String, target : SortIndex
  # A named export of an inline instance.
  record InlineExport, name : ExternName, target : SortIndex

  # `(instance (instantiate component args))`.
  record Instantiate, component : UInt32, args : Array(InstantiateArg)

  # `(instance (export ...)*)`.
  record InlineInstance, exports : Array(InlineExport)

  # `(alias export instance name)`.
  record ExportAlias, sort : Sort | CoreSort, instance : UInt32, name : String

  # `(alias core export instance name)`.
  record CoreExportAlias, sort : CoreSort, instance : UInt32, name : String

  # `(alias outer count index)`.
  record OuterAlias, sort : Sort | CoreSort, count : UInt32, index : UInt32

  # Any component-level or core alias definition.
  alias Alias = ExportAlias | CoreExportAlias | OuterAlias

  # `(import "name" ...)`.
  record Import, name : ExternName, type : ExternType
  # `(export "name" ...)`, with the type it is given if that is stated.
  record Export, name : ExternName, target : SortIndex, type : ExternType?

  # `(start func args (result (value))*)`.
  record Start, func : UInt32, args : Array(UInt32), results : UInt32

  # A value definition. `encoded` is the binary encoding of the value, whose
  # shape is only known once `type` is resolved.
  record ValueDef, type : ValType, encoded : Bytes

  # A section with data for tools, without meaning for the component.
  record CustomSection, name : String, data : Bytes

  # A component: its definitions, in the order that defines its index spaces.
  #
  # ```
  # component = Awsm::Component::AST::Component.new
  # component << Awsm::Component::AST::CustomSection.new("name", Bytes.empty)
  # component.definitions.size # => 1
  # ```
  class Component
    # Definitions belonging to this component, in binary order.
    getter definitions : Array(Definition)

    # Creates a component with the given *definitions*.
    def initialize(@definitions = [] of Definition)
    end

    # Appends *definition* to `#definitions` and returns `self`.
    def <<(definition : Definition) : self
      @definitions << definition
      self
    end

    # The component's imports, in order.
    def imports : Array(Import)
      @definitions.compact_map(&.as?(Import))
    end

    # The component's exports, in order.
    def exports : Array(Export)
      @definitions.compact_map(&.as?(Export))
    end
  end

  # Any top-level definition that may appear in a `Component`.
  alias Definition = CustomSection | CoreModule | CoreInstantiate | CoreInlineInstance | CoreTypeDef | Component |
                     Instantiate | InlineInstance | Alias | TypeDef | CanonLift | CoreFuncCanon | Start | Import |
                     Export | ValueDef
end
