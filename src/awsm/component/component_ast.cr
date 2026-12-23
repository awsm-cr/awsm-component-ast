# WebAssembly Component Model namespace containing the binary `ComponentAST` definitions.
#
# ## Example
#
# ```
# component = Awsm::Component::ComponentAST::Component.new
# ```
module Awsm::Component
  # Abstract Syntax Tree structures for the WebAssembly Component Model binary format.
  #
  # This module defines data structures that represent the parsed binary component format.
  # This is separate from `WIT::AST` which represents the textual WIT format.
  #
  # ## Binary Component Structure
  #
  # A component binary consists of multiple sections:
  # - **Core Modules**: Embedded WebAssembly core modules
  # - **Core Instances**: Instantiated core modules
  # - **Core Types**: Type definitions for core modules
  # - **Components**: Nested components
  # - **Instances**: Instantiated components
  # - **Aliases**: References to outer scopes or instance exports
  # - **Types**: Component type definitions (functions, records, resources, etc.)
  # - **Canonicals**: Canonical ABI adapters (lift/lower functions)
  # - **Start**: Start function to execute on instantiation
  # - **Imports**: Component imports
  # - **Exports**: Component exports
  # - **Values**: Constant data values (gated feature)
  #
  # ## Index Spaces
  #
  # Components maintain separate index spaces for each kind of item.
  # For example, type index 0 refers to the first type definition, regardless
  # of whether there are functions or instances before it.
  #
  # ## Example
  #
  # ```
  # component = Awsm::Component::ComponentAST::Component.new
  # component.exports << Awsm::Component::ComponentAST::Export.new(
  #   "run",
  #   Awsm::Component::ComponentAST::ExportFunc.new(0_u32)
  # )
  # ```
  module ComponentAST
    # Top-level component structure representing a complete WebAssembly component.
    #
    # A component is composed of multiple sections, each containing different kinds
    # of definitions. The order of sections in the binary format matters, as later
    # sections can reference items defined in earlier sections.
    #
    # ## Example
    #
    # ```
    # component = Awsm::Component::ComponentAST::Component.new
    # component.imports << Awsm::Component::ComponentAST::Import.new(
    #   "logger",
    #   Awsm::Component::ComponentAST::ImportFunc.new(0_u32)
    # )
    # component.exports << Awsm::Component::ComponentAST::Export.new(
    #   "run",
    #   Awsm::Component::ComponentAST::ExportFunc.new(0_u32)
    # )
    # ```
    class Component
      property core_modules : Array(Bytes)
      property core_instances : Array(CoreInstance)
      property core_types : Array(CoreType)
      property components : Array(Component)
      property instances : Array(Instance)
      property aliases : Array(Alias)
      property types : Array(Type)
      property canonicals : Array(Canonical)
      property start : Start?
      property imports : Array(Import)
      property exports : Array(Export)
      property values : Array(Value)

      # Creates a new empty `Component` with all section collections initialized to empty arrays
      # and `start` set to `nil`.
      #
      # Returns a new `Component` instance.
      #
      # ```
      # component = Awsm::Component::ComponentAST::Component.new
      # component.imports.empty? # => true
      # ```
      def initialize
        @core_modules = [] of Bytes
        @core_instances = [] of CoreInstance
        @core_types = [] of CoreType
        @components = [] of Component
        @instances = [] of Instance
        @aliases = [] of Alias
        @types = [] of Type
        @canonicals = [] of Canonical
        @start = nil
        @imports = [] of Import
        @exports = [] of Export
        @values = [] of Value
      end
    end

    # Core instance representing an instantiated WebAssembly core module.
    #
    # A core instance is created by instantiating a core module with specific arguments
    # that satisfy the module's imports. The arguments map import names to indices in
    # the component's index spaces.
    #
    # ## Example
    #
    # ```
    # arg = Awsm::Component::ComponentAST::InstantiationArg.new("env", 0x12_u8, 0_u32)
    # core_inst = Awsm::Component::ComponentAST::CoreInstance.new(0_u32, [arg])
    # ```
    class CoreInstance
      property module_index : UInt32
      property args : Array(InstantiationArg)

      # Creates a new `CoreInstance` referencing a core module and its instantiation arguments.
      #
      # - `module_index`: Index of the core module in the component's core module index space.
      # - `args`: Instantiation arguments satisfying the core module's imports (defaults to empty).
      #
      # Returns a new `CoreInstance` instance.
      def initialize(@module_index : UInt32, @args : Array(InstantiationArg) = [] of InstantiationArg)
      end
    end

    # Argument used when instantiating a core module or component.
    #
    # Maps an import name to a specific item (function, memory, table, instance, etc.)
    # identified by its binary kind tag and index.
    #
    # ## Example
    #
    # ```
    # arg = Awsm::Component::ComponentAST::InstantiationArg.new("memory", 0x02_u8, 0_u32)
    # ```
    class InstantiationArg
      property name : String
      property kind : UInt8
      property index : UInt32

      # Creates a new `InstantiationArg`.
      #
      # - `name`: Import name expected by the module or component being instantiated.
      # - `kind`: Binary sort/kind byte identifying the index space of the argument.
      # - `index`: Index of the supplied item within its index space.
      #
      # Returns a new `InstantiationArg` instance.
      def initialize(@name : String, @kind : UInt8, @index : UInt32)
      end
    end

    # Represents a core WebAssembly type definition embedded in a component's core type section.
    #
    # Currently stores the raw binary bytes of the core type definition.
    #
    # ## Example
    #
    # ```
    # core_type = Awsm::Component::ComponentAST::CoreType.new(Bytes[0x60, 0x00, 0x00])
    # ```
    class CoreType
      # Placeholder for core module types
      property data : Bytes

      # Creates a new `CoreType` wrapping raw core type bytes.
      #
      # - `data`: Raw encoded bytes of the core type definition.
      #
      # Returns a new `CoreType` instance.
      def initialize(@data : Bytes)
      end
    end

    # Component instance representing an instantiated component.
    #
    # Instances can be created in two ways:
    # - **Component Instantiation**: Instantiating a component with arguments (`ComponentInstantiation`)
    # - **Export Instantiation**: Creating an inline instance from specific exports (`ExportInstantiation`)
    #
    # ## Example
    #
    # ```
    # inst = Awsm::Component::ComponentAST::Instance.new(
    #   Awsm::Component::ComponentAST::ComponentInstantiation.new(0_u32)
    # )
    # ```
    class Instance
      property instantiation : InstanceInstantiation

      # Creates a new `Instance` with the given instantiation strategy.
      #
      # - `instantiation`: Either a `ComponentInstantiation` or an `ExportInstantiation`.
      #
      # Returns a new `Instance` instance.
      def initialize(@instantiation : InstanceInstantiation)
      end
    end

    # Union of supported component instance instantiation forms.
    alias InstanceInstantiation = ComponentInstantiation | ExportInstantiation

    # Instantiates a referenced component with a list of import arguments.
    #
    # ## Example
    #
    # ```
    # arg = Awsm::Component::ComponentAST::InstantiationArg.new("log", 0x01_u8, 0_u32)
    # instantiation = Awsm::Component::ComponentAST::ComponentInstantiation.new(0_u32, [arg])
    # ```
    class ComponentInstantiation
      property component_index : UInt32
      property args : Array(InstantiationArg)

      # Creates a new `ComponentInstantiation`.
      #
      # - `component_index`: Index of the component to instantiate in the component index space.
      # - `args`: Arguments providing values for the component's imports (defaults to empty).
      #
      # Returns a new `ComponentInstantiation` instance.
      def initialize(@component_index : UInt32, @args : Array(InstantiationArg) = [] of InstantiationArg)
      end
    end

    # Creates an inline component instance directly from a list of named exports.
    #
    # ## Example
    #
    # ```
    # inline = Awsm::Component::ComponentAST::InlineExport.new("greet", 0x01_u8, 0_u32)
    # export_inst = Awsm::Component::ComponentAST::ExportInstantiation.new([inline])
    # ```
    class ExportInstantiation
      property exports : Array(InlineExport)

      # Creates a new `ExportInstantiation` from inline exports.
      #
      # - `exports`: Array of `InlineExport` entries forming the inline instance.
      #
      # Returns a new `ExportInstantiation` instance.
      def initialize(@exports : Array(InlineExport))
      end
    end

    # Represents a single named export entry inside an `ExportInstantiation`.
    #
    # ## Example
    #
    # ```
    # inline_export = Awsm::Component::ComponentAST::InlineExport.new("add", 0x01_u8, 0_u32)
    # ```
    class InlineExport
      property name : String
      property kind : UInt8
      property index : UInt32

      # Creates a new `InlineExport`.
      #
      # - `name`: Exported item name on the inline instance.
      # - `kind`: Binary sort/kind byte identifying the item's index space.
      # - `index`: Index of the exported item within its index space.
      #
      # Returns a new `InlineExport` instance.
      def initialize(@name : String, @kind : UInt8, @index : UInt32)
      end
    end

    # Alias to an item from an outer scope or an instance export.
    #
    # Aliases allow referencing items from:
    # - **Outer scopes**: Parent components in nested component hierarchies (`OuterAlias`)
    # - **Instance exports**: Exported items from component instances (`InstanceExportAlias`)
    #
    # This enables sharing types and functions across component boundaries.
    #
    # ## Example
    #
    # ```
    # target = Awsm::Component::ComponentAST::InstanceExportAlias.new(
    #   0_u32,
    #   Awsm::Component::ComponentAST::AliasKind::Func,
    #   "greet"
    # )
    # alias_def = Awsm::Component::ComponentAST::Alias.new(target)
    # ```
    class Alias
      property target : AliasTarget

      # Creates a new `Alias` pointing to the given target.
      #
      # - `target`: Either an `OuterAlias` or an `InstanceExportAlias`.
      #
      # Returns a new `Alias` instance.
      def initialize(@target : AliasTarget)
      end
    end

    # Union of valid alias targets (`OuterAlias` or `InstanceExportAlias`).
    alias AliasTarget = OuterAlias | InstanceExportAlias

    # Alias target referencing an item defined in an enclosing (outer) component scope.
    #
    # ## Example
    #
    # ```
    # outer = Awsm::Component::ComponentAST::OuterAlias.new(
    #   1_u32,
    #   Awsm::Component::ComponentAST::AliasKind::Type,
    #   0_u32
    # )
    # ```
    class OuterAlias
      property outer_count : UInt32
      property kind : AliasKind
      property index : UInt32

      # Creates a new `OuterAlias`.
      #
      # - `outer_count`: Number of enclosing component scopes to traverse outward.
      # - `kind`: The `AliasKind` specifying which index space is referenced.
      # - `index`: Index of the item in the target outer scope's index space.
      #
      # Returns a new `OuterAlias` instance.
      def initialize(@outer_count : UInt32, @kind : AliasKind, @index : UInt32)
      end
    end

    # Alias target referencing a named export from a component instance.
    #
    # ## Example
    #
    # ```
    # export_alias = Awsm::Component::ComponentAST::InstanceExportAlias.new(
    #   0_u32,
    #   Awsm::Component::ComponentAST::AliasKind::Func,
    #   "run"
    # )
    # ```
    class InstanceExportAlias
      property instance_index : UInt32
      property kind : AliasKind
      property name : String

      # Creates a new `InstanceExportAlias`.
      #
      # - `instance_index`: Index of the instance from which the export is taken.
      # - `kind`: The `AliasKind` specifying the sort of the exported item.
      # - `name`: Export name within the referenced instance.
      #
      # Returns a new `InstanceExportAlias` instance.
      def initialize(@instance_index : UInt32, @kind : AliasKind, @name : String)
      end
    end

    # Specifies the kind of item being aliased.
    #
    # Each kind corresponds to a different index space in the component model.
    #
    # ## Example
    #
    # ```
    # kind = Awsm::Component::ComponentAST::AliasKind::Func
    # ```
    enum AliasKind
      CoreModule
      CoreType
      Type
      Func
      Value
      Component
      Instance
    end

    # Entry in a component's type section wrapping a specific `TypeDefinition`.
    #
    # ## Example
    #
    # ```
    # defined = Awsm::Component::ComponentAST::DefinedType.new(Awsm::Component::Binary::PrimitiveType::String)
    # type_entry = Awsm::Component::ComponentAST::Type.new(defined)
    # ```
    class Type
      property definition : TypeDefinition

      # Creates a new `Type` entry wrapping the given `TypeDefinition`.
      #
      # - `definition`: Concrete type definition (defined value type, function, component, instance, or resource).
      #
      # Returns a new `Type` instance.
      def initialize(@definition : TypeDefinition)
      end
    end

    # Union of all component-level type definition variants.
    alias TypeDefinition = DefinedType | FunctionType | ComponentType | InstanceType | ResourceType

    # Component type definition that wraps a `Binary::ComponentType` value type.
    #
    # ## Example
    #
    # ```
    # list = Awsm::Component::Binary::ListType.new(Awsm::Component::Binary::PrimitiveType::U8)
    # defined = Awsm::Component::ComponentAST::DefinedType.new(list)
    # ```
    class DefinedType
      property value_type : Binary::ComponentType

      # Creates a new `DefinedType` wrapping a component value type.
      #
      # - `value_type`: Underlying `Binary::ComponentType` definition.
      #
      # Returns a new `DefinedType` instance.
      def initialize(@value_type : Binary::ComponentType)
      end
    end

    # Component function type definition.
    #
    # Defines the signature of a component function with named parameters
    # and result types. Unlike core WebAssembly functions, component functions
    # support rich types (strings, records, etc.) and named parameters.
    #
    # ## Example
    #
    # ```
    # # Represents: func(name: string, age: u32) -> string
    # func_type = Awsm::Component::ComponentAST::FunctionType.new(
    #   params: [
    #     Awsm::Component::ComponentAST::FunctionParam.new("name", Awsm::Component::Binary::PrimitiveType::String),
    #     Awsm::Component::ComponentAST::FunctionParam.new("age", Awsm::Component::Binary::PrimitiveType::U32),
    #   ],
    #   results: [Awsm::Component::Binary::PrimitiveType::String] of Awsm::Component::Binary::ComponentType
    # )
    # ```
    class FunctionType
      property params : Array(FunctionParam)
      property results : Array(Binary::ComponentType)

      # Creates a new `FunctionType` with the specified parameters and result types.
      #
      # - `params`: Ordered array of named `FunctionParam` definitions.
      # - `results`: Ordered array of result `Binary::ComponentType` values.
      #
      # Returns a new `FunctionType` instance.
      #
      # ```
      # fn = Awsm::Component::ComponentAST::FunctionType.new(
      #   [Awsm::Component::ComponentAST::FunctionParam.new("x", Awsm::Component::Binary::PrimitiveType::S32)],
      #   [Awsm::Component::Binary::PrimitiveType::S32] of Awsm::Component::Binary::ComponentType
      # )
      # ```
      def initialize(@params : Array(FunctionParam), @results : Array(Binary::ComponentType))
      end
    end

    # Named parameter of a component `FunctionType`.
    #
    # ## Example
    #
    # ```
    # param = Awsm::Component::ComponentAST::FunctionParam.new(
    #   "count",
    #   Awsm::Component::Binary::PrimitiveType::U32
    # )
    # ```
    class FunctionParam
      property name : String
      property type : Binary::ComponentType

      # Creates a new `FunctionParam` with a parameter name and component value type.
      #
      # - `name`: Parameter identifier name.
      # - `type`: Component value type of the parameter.
      #
      # Returns a new `FunctionParam` instance.
      def initialize(@name : String, @type : Binary::ComponentType)
      end
    end

    # Placeholder type definition representing a component-level type signature.
    #
    # ## Example
    #
    # ```
    # comp_type = Awsm::Component::ComponentAST::ComponentType.new
    # ```
    class ComponentType
      # Placeholder for now
    end

    # Placeholder type definition representing a component instance type signature.
    #
    # ## Example
    #
    # ```
    # inst_type = Awsm::Component::ComponentAST::InstanceType.new
    # ```
    class InstanceType
      # Placeholder for now
    end

    # Resource type definition.
    #
    # Resources represent opaque handles to external state. They enable components
    # to manage stateful objects across the component boundary.
    #
    # A resource can optionally specify:
    # - **rep**: The internal representation type (how it's stored in linear memory)
    # - **dtor**: A destructor function index to call when the resource is dropped
    #
    # ## Example
    #
    # ```
    # resource = Awsm::Component::ComponentAST::ResourceType.new(
    #   rep: Awsm::Component::Binary::ComponentValType::U32,
    #   dtor: 1_u32
    # )
    # ```
    class ResourceType
      property rep : Binary::ComponentValType?
      property dtor : UInt32?

      # Creates a new `ResourceType` with an optional representation type and destructor index.
      #
      # - `rep`: Optional `Binary::ComponentValType` representing the internal handle representation.
      # - `dtor`: Optional core function index invoked when the resource is dropped.
      #
      # Returns a new `ResourceType` instance.
      def initialize(@rep : Binary::ComponentValType? = nil, @dtor : UInt32? = nil)
      end
    end

    # Canonical ABI adapter for converting between component and core representations.
    #
    # Canonical functions enable the Canonical ABI by providing adapters that:
    # - **Lift**: Convert core function calls to component function calls
    # - **Lower**: Convert component function calls to core function calls
    # - **Resource operations**: Create, drop, or get representation of resources
    #
    # These adapters handle the translation between flat core values (i32, i64, f32, f64)
    # and rich component values (strings, lists, records, etc.).
    #
    # ## Example
    #
    # ```
    # lift = Awsm::Component::ComponentAST::CanonicalLift.new(
    #   0_u32,
    #   [Awsm::Component::ComponentAST::CanonicalOption::UTF8],
    #   0_u32
    # )
    # canonical = Awsm::Component::ComponentAST::Canonical.new(lift)
    # ```
    class Canonical
      property definition : CanonicalDefinition

      # Creates a new `Canonical` adapter wrapping a specific `CanonicalDefinition`.
      #
      # - `definition`: The concrete canonical operation (`CanonicalLift`, `CanonicalLower`, or a resource intrinsic).
      #
      # Returns a new `Canonical` instance.
      def initialize(@definition : CanonicalDefinition)
      end
    end

    # Union of all Canonical ABI function definitions.
    alias CanonicalDefinition = CanonicalLift | CanonicalLower | CanonicalResourceNew | CanonicalResourceDrop | CanonicalResourceRep

    # Lifts a core function to a component function.
    #
    # Lifting creates a component function from a core function, handling the conversion
    # of flat core values to rich component values according to the Canonical ABI.
    #
    # The options specify memory, encoding, and callback functions for the conversion.
    #
    # ## Example
    #
    # ```
    # lift = Awsm::Component::ComponentAST::CanonicalLift.new(
    #   core_func_index: 0_u32,
    #   options: [Awsm::Component::ComponentAST::CanonicalOption::UTF8],
    #   type_index: 1_u32
    # )
    # ```
    class CanonicalLift
      property core_func_index : UInt32
      property options : Array(CanonicalOption)
      property type_index : UInt32

      # Creates a new `CanonicalLift` definition.
      #
      # - `core_func_index`: Index of the core function to lift.
      # - `options`: Array of `CanonicalOption` values configuring memory, encoding, and callbacks.
      # - `type_index`: Index of the component `FunctionType` describing the lifted signature.
      #
      # Returns a new `CanonicalLift` instance.
      def initialize(@core_func_index : UInt32, @options : Array(CanonicalOption), @type_index : UInt32)
      end
    end

    # Lowers a component function to a core function.
    #
    # Lowering creates a core function from a component function, handling the conversion
    # of rich component values to flat core values according to the Canonical ABI.
    #
    # The options specify memory, encoding, and callback functions for the conversion.
    #
    # ## Example
    #
    # ```
    # lower = Awsm::Component::ComponentAST::CanonicalLower.new(
    #   func_index: 0_u32,
    #   options: [Awsm::Component::ComponentAST::CanonicalOption::UTF8]
    # )
    # ```
    class CanonicalLower
      property func_index : UInt32
      property options : Array(CanonicalOption)

      # Creates a new `CanonicalLower` definition.
      #
      # - `func_index`: Index of the component function to lower.
      # - `options`: Array of `CanonicalOption` values configuring memory, encoding, and callbacks.
      #
      # Returns a new `CanonicalLower` instance.
      def initialize(@func_index : UInt32, @options : Array(CanonicalOption))
      end
    end

    # Canonical `resource.new` intrinsic that constructs a new owned handle for a resource type.
    #
    # ## Example
    #
    # ```
    # res_new = Awsm::Component::ComponentAST::CanonicalResourceNew.new(0_u32)
    # ```
    class CanonicalResourceNew
      property resource_index : UInt32

      # Creates a new `CanonicalResourceNew` intrinsic for the specified resource type.
      #
      # - `resource_index`: Index of the resource type in the type index space.
      #
      # Returns a new `CanonicalResourceNew` instance.
      def initialize(@resource_index : UInt32)
      end
    end

    # Canonical `resource.drop` intrinsic that drops a handle for a resource type.
    #
    # ## Example
    #
    # ```
    # res_drop = Awsm::Component::ComponentAST::CanonicalResourceDrop.new(0_u32)
    # ```
    class CanonicalResourceDrop
      property resource_index : UInt32

      # Creates a new `CanonicalResourceDrop` intrinsic for the specified resource type.
      #
      # - `resource_index`: Index of the resource type in the type index space.
      #
      # Returns a new `CanonicalResourceDrop` instance.
      def initialize(@resource_index : UInt32)
      end
    end

    # Canonical `resource.rep` intrinsic that retrieves the underlying representation of a resource handle.
    #
    # ## Example
    #
    # ```
    # res_rep = Awsm::Component::ComponentAST::CanonicalResourceRep.new(0_u32)
    # ```
    class CanonicalResourceRep
      property resource_index : UInt32

      # Creates a new `CanonicalResourceRep` intrinsic for the specified resource type.
      #
      # - `resource_index`: Index of the resource type in the type index space.
      #
      # Returns a new `CanonicalResourceRep` instance.
      def initialize(@resource_index : UInt32)
      end
    end

    # Configuration options applied to `CanonicalLift` and `CanonicalLower` adapters.
    #
    # Specifies string encoding (`UTF8`, `UTF16`, `CompactUTF16`) and auxiliary
    # core indices (`Memory`, `Realloc`, `PostReturn`).
    #
    # ## Example
    #
    # ```
    # opt = Awsm::Component::ComponentAST::CanonicalOption::UTF8
    # ```
    enum CanonicalOption
      UTF8
      UTF16
      CompactUTF16
      Memory     # Followed by memory index
      Realloc    # Followed by function index
      PostReturn # Followed by function index
    end

    # Start function section entry executed automatically when a component is instantiated.
    #
    # ## Example
    #
    # ```
    # start = Awsm::Component::ComponentAST::Start.new(0_u32, [1_u32, 2_u32])
    # ```
    class Start
      property func_index : UInt32
      property args : Array(UInt32)

      # Creates a new `Start` section entry.
      #
      # - `func_index`: Index of the component function to invoke on instantiation.
      # - `args`: Array of value indices passed as arguments to the start function (defaults to empty).
      #
      # Returns a new `Start` instance.
      def initialize(@func_index : UInt32, @args : Array(UInt32) = [] of UInt32)
      end
    end

    # Component import declaration.
    #
    # Imports specify external dependencies that must be satisfied when
    # instantiating a component. Each import has a name and describes
    # the type of item being imported.
    #
    # ## Example
    #
    # ```
    # # Import a function named "log"
    # import = Awsm::Component::ComponentAST::Import.new(
    #   "log",
    #   Awsm::Component::ComponentAST::ImportFunc.new(type_index: 0_u32)
    # )
    # ```
    class Import
      property name : String
      property descriptor : ImportDescriptor

      # Creates a new `Import` declaration.
      #
      # - `name`: External name of the imported item.
      # - `descriptor`: An `ImportDescriptor` specifying the kind and type of the import.
      #
      # Returns a new `Import` instance.
      #
      # ```
      # imp = Awsm::Component::ComponentAST::Import.new(
      #   "logger",
      #   Awsm::Component::ComponentAST::ImportFunc.new(0_u32)
      # )
      # ```
      def initialize(@name : String, @descriptor : ImportDescriptor)
      end
    end

    # Import descriptor specifying what kind of item is being imported.
    #
    # Components can import:
    # - Functions (with specific type signatures)
    # - Values (constant data)
    # - Types (for type equality checks)
    # - Core modules
    # - Components
    # - Instances
    alias ImportDescriptor = ImportFunc | ImportValue | ImportType | ImportComponent | ImportInstance | ImportCoreModule

    # Import descriptor for an imported component function.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportFunc.new(0_u32)
    # ```
    class ImportFunc
      property type_index : UInt32

      # Creates a new `ImportFunc` descriptor.
      #
      # - `type_index`: Index of the function's type definition in the type index space.
      #
      # Returns a new `ImportFunc` instance.
      def initialize(@type_index : UInt32)
      end
    end

    # Import descriptor for an imported component value.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportValue.new(0_u32)
    # ```
    class ImportValue
      property type_index : UInt32

      # Creates a new `ImportValue` descriptor.
      #
      # - `type_index`: Index of the value's type definition in the type index space.
      #
      # Returns a new `ImportValue` instance.
      def initialize(@type_index : UInt32)
      end
    end

    # Import descriptor for an imported component type with associated `TypeBounds`.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportType.new(Awsm::Component::ComponentAST::TypeBounds::Eq)
    # ```
    class ImportType
      property bounds : TypeBounds

      # Creates a new `ImportType` descriptor.
      #
      # - `bounds`: Constraint (`TypeBounds`) placed on the imported type.
      #
      # Returns a new `ImportType` instance.
      def initialize(@bounds : TypeBounds)
      end
    end

    # Import descriptor for an imported nested component.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportComponent.new(0_u32)
    # ```
    class ImportComponent
      property type_index : UInt32

      # Creates a new `ImportComponent` descriptor.
      #
      # - `type_index`: Index of the component's type definition in the type index space.
      #
      # Returns a new `ImportComponent` instance.
      def initialize(@type_index : UInt32)
      end
    end

    # Import descriptor for an imported component instance.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportInstance.new(0_u32)
    # ```
    class ImportInstance
      property type_index : UInt32

      # Creates a new `ImportInstance` descriptor.
      #
      # - `type_index`: Index of the instance's type definition in the type index space.
      #
      # Returns a new `ImportInstance` instance.
      def initialize(@type_index : UInt32)
      end
    end

    # Import descriptor for an imported core WebAssembly module.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ImportCoreModule.new(0_u32)
    # ```
    class ImportCoreModule
      property type_index : UInt32

      # Creates a new `ImportCoreModule` descriptor.
      #
      # - `type_index`: Index of the core module's type definition in the core type index space.
      #
      # Returns a new `ImportCoreModule` instance.
      def initialize(@type_index : UInt32)
      end
    end

    # Bounds constraints applied to imported component types (`ImportType`).
    #
    # ## Example
    #
    # ```
    # bounds = Awsm::Component::ComponentAST::TypeBounds::Eq
    # ```
    enum TypeBounds
      Eq # Must be exactly equal to the type
    end

    # Component export declaration.
    #
    # Exports specify items that are made available to users of the component.
    # Each export has a name and describes the type of item being exported.
    #
    # ## Example
    #
    # ```
    # # Export a function named "run"
    # export = Awsm::Component::ComponentAST::Export.new(
    #   "run",
    #   Awsm::Component::ComponentAST::ExportFunc.new(index: 0_u32)
    # )
    # ```
    class Export
      property name : String
      property descriptor : ExportDescriptor

      # Creates a new `Export` declaration.
      #
      # - `name`: Public name under which the item is exported.
      # - `descriptor`: An `ExportDescriptor` identifying the exported item kind and index.
      #
      # Returns a new `Export` instance.
      #
      # ```
      # exp = Awsm::Component::ComponentAST::Export.new(
      #   "run",
      #   Awsm::Component::ComponentAST::ExportFunc.new(0_u32)
      # )
      # ```
      def initialize(@name : String, @descriptor : ExportDescriptor)
      end
    end

    # Export descriptor specifying what kind of item is being exported.
    #
    # Components can export:
    # - Functions
    # - Values (constant data)
    # - Types
    # - Core modules
    # - Components
    # - Instances
    alias ExportDescriptor = ExportFunc | ExportValue | ExportType | ExportComponent | ExportInstance | ExportCoreModule

    # Export descriptor for an exported component function.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportFunc.new(0_u32)
    # ```
    class ExportFunc
      property index : UInt32

      # Creates a new `ExportFunc` descriptor.
      #
      # - `index`: Index of the exported function in the component function index space.
      #
      # Returns a new `ExportFunc` instance.
      def initialize(@index : UInt32)
      end
    end

    # Export descriptor for an exported component value.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportValue.new(0_u32)
    # ```
    class ExportValue
      property index : UInt32

      # Creates a new `ExportValue` descriptor.
      #
      # - `index`: Index of the exported value in the component value index space.
      #
      # Returns a new `ExportValue` instance.
      def initialize(@index : UInt32)
      end
    end

    # Export descriptor for an exported component type.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportType.new(0_u32)
    # ```
    class ExportType
      property index : UInt32

      # Creates a new `ExportType` descriptor.
      #
      # - `index`: Index of the exported type in the component type index space.
      #
      # Returns a new `ExportType` instance.
      def initialize(@index : UInt32)
      end
    end

    # Export descriptor for an exported nested component.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportComponent.new(0_u32)
    # ```
    class ExportComponent
      property index : UInt32

      # Creates a new `ExportComponent` descriptor.
      #
      # - `index`: Index of the exported component in the component index space.
      #
      # Returns a new `ExportComponent` instance.
      def initialize(@index : UInt32)
      end
    end

    # Export descriptor for an exported component instance.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportInstance.new(0_u32)
    # ```
    class ExportInstance
      property index : UInt32

      # Creates a new `ExportInstance` descriptor.
      #
      # - `index`: Index of the exported instance in the component instance index space.
      #
      # Returns a new `ExportInstance` instance.
      def initialize(@index : UInt32)
      end
    end

    # Export descriptor for an exported core WebAssembly module.
    #
    # ## Example
    #
    # ```
    # desc = Awsm::Component::ComponentAST::ExportCoreModule.new(0_u32)
    # ```
    class ExportCoreModule
      property index : UInt32

      # Creates a new `ExportCoreModule` descriptor.
      #
      # - `index`: Index of the exported core module in the core module index space.
      #
      # Returns a new `ExportCoreModule` instance.
      def initialize(@index : UInt32)
      end
    end

    # Constant component value section entry (gated Component Model feature).
    #
    # Pairs a type index with raw binary-encoded value bytes.
    #
    # ## Example
    #
    # ```
    # val = Awsm::Component::ComponentAST::Value.new(0_u32, Bytes[42_u8])
    # ```
    class Value
      property type_index : UInt32
      property data : Bytes

      # Creates a new `Value` entry.
      #
      # - `type_index`: Index of the value's type in the component type index space.
      # - `data`: Raw encoded bytes representing the constant value.
      #
      # Returns a new `Value` instance.
      def initialize(@type_index : UInt32, @data : Bytes)
      end
    end
  end
end
