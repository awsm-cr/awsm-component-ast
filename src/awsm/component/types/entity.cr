module Awsm::Component::Types
  # Replaces types by others. One substitution maps the same input to the same
  # object, so types that were shared stay shared.
  #
  # ```
  # old_res = Awsm::Component::Types::ResourceType.new("r")
  # new_res = Awsm::Component::Types::ResourceType.new("r")
  # sub = Awsm::Component::Types::Substitution.new { |r| r == old_res ? new_res : r }
  # replaced = Awsm::Component::Types::OwnType.new(old_res).substitute(sub)
  # replaced == Awsm::Component::Types::OwnType.new(new_res) # => true
  # ```
  class Substitution
    # The block returns the replacement for a resource type, or the type itself.
    #
    # With `keep_aliases` it is only asked for original resource types, and what
    # was another name for one becomes another name for its replacement.
    def self.new(*, keep_aliases : Bool = false, &block : ResourceType -> ResourceType) : self
      new({} of ValueType => ValueType, block, keep_aliases: keep_aliases)
    end

    # `value_types`, which compares by identity, gives replacements for value
    # types; this is how named types keep their names. `names` does the same for
    # resource types that are other names for one, if aliases are kept.
    def initialize(value_types : Hash(ValueType, ValueType), @resources : ResourceType -> ResourceType, *,
                   @keep_aliases : Bool = false, names : Hash(ResourceType, ResourceType)? = nil)
      @everything = !value_types.empty?
      @value_types = value_types.dup.compare_by_identity
      @renamed = {} of ResourceType => ResourceType
      @renamed.compare_by_identity
      names.try { |names| @renamed.merge!(names) }
    end

    # What replaces *type*, or *type* itself.
    def resource(type : ResourceType) : ResourceType
      return @resources.call(type) unless @keep_aliases
      names = [] of ResourceType
      while (source = type.alias_of) && !@renamed.has_key?(type)
        names << type
        type = source
      end
      replacement = @renamed[type]? || @resources.call(type)
      names.reverse_each do |name|
        replacement = replacement.same?(type) ? name : replacement.renamed(name.name)
        @renamed[name] = replacement
        type = name
      end
      replacement
    end

    # :nodoc:
    # Whether anything within types with these traits can be replaced.
    def affects?(traits : Traits) : Bool
      @everything || traits.own? || traits.borrow?
    end

    # :nodoc:
    # Returns whether *type* already has a cached replacement in this substitution.
    def replaced?(type : ValueType) : Bool
      @value_types.has_key?(type)
    end

    # :nodoc:
    # Yields to rebuild *type* when it has not been replaced yet, reusing *type*
    # if all of its direct children are identical by object identity.
    def value_type(type : ValueType, & : -> ValueType) : ValueType
      @value_types[type]? || begin
        rebuilt = yield
        @value_types[type] = same_children?(type, rebuilt) ? type : rebuilt
      end
    end

    # Returns whether *rebuilt* has the exact same direct child objects and
    # `alias_of` identity as *type*.
    private def same_children?(type : ValueType, rebuilt : ValueType) : Bool
      return true if type.same?(rebuilt)
      return false if type.is_a?(HandleType) || !type.alias_of.same?(rebuilt.alias_of)
      children = [] of ValueType
      type.each_child { |child| children << child }
      index = 0
      rebuilt.each_child do |child|
        return false unless child.same?(children[index])
        index += 1
      end
      true
    end
  end

  # What something imported or exported under a name is.
  alias Entity = CoreModuleType | FuncType | ValueEntity | TypeEntity | ComponentType | InstanceType

  # Anything a type index can refer to.
  alias AnyType = ValueType | FuncType | ResourceType | ComponentType | InstanceType

  # A type exported or imported under a name.
  class TypeEntity
    # The underlying exported or imported type.
    getter type : AnyType

    # Creates a type entity wrapping *type*.
    def initialize(@type : AnyType)
    end
  end

  # A value import or export.
  class ValueEntity
    # The resolved value type of the imported or exported value.
    getter type : ValueType

    # Index of the value that it has to be equal to, if any, where it is declared.
    getter equal_to : UInt32?

    # Creates a value entity with *type* and an optional *equal_to* value index bound.
    def initialize(@type : ValueType, @equal_to : UInt32? = nil)
    end
  end

  # A core module, by the types of its imports and exports.
  class CoreModuleType
    # Imports in order; names may repeat.
    getter imports : Array({String, String, CoreEntity})

    # Named exports of the core module.
    getter exports : Hash(String, CoreEntity)

    # The type index space of the module.
    getter types : ::Awsm::Types::ResolvedTypes

    # Creates a core module type from its *imports*, *exports*, and resolved *types*.
    def initialize(@imports : Array({String, String, CoreEntity}), @exports : Hash(String, CoreEntity), @types : ::Awsm::Types::ResolvedTypes)
    end
  end

  # A core import or export type, together with the type index space that its
  # indices refer to.
  class CoreEntity
    # The core import or export descriptor.
    getter type : AST::CoreExternType

    # The resolved core type index space referenced by `#type`.
    getter types : ::Awsm::Types::ResolvedTypes

    # Creates a core entity pairing *type* with its resolved *types* space.
    def initialize(@type : AST::CoreExternType, @types : ::Awsm::Types::ResolvedTypes)
    end
  end

  # An instance, by its named exports.
  class InstanceType
    # Named exports of the instance.
    getter exports : Hash(String, Entity)

    # Resource types that are fresh in every instance of this type.
    getter defined_resources : Array(ResourceType)

    # The full names of the exports that have attributes.
    getter export_names : Hash(String, AST::ExternName)

    # Number of nodes in the expanded type.
    getter weight : Int32

    # Creates an instance type with *exports*, *defined_resources*, and
    # attributed *export_names*.
    def initialize(@exports = {} of String => Entity, @defined_resources = [] of ResourceType, @export_names = {} of String => AST::ExternName)
      @weight = Types.weigh(@exports.each_value)
    end

    # The resource types that this type refers to without defining them.
    getter free_resources : Set(ResourceType) do
      @exports.each_value.reduce(Set(ResourceType).new) { |set, entity| set.concat(Types.free_resources(entity)) } - @defined_resources
    end

    # Replaces resource types throughout using *resources*.
    def substitute(resources : Substitution) : InstanceType
      InstanceType.new(@exports.transform_values { |entity| Types.substitute(entity, resources) }, @defined_resources.map { |type| resources.resource(type) }, @export_names)
    end
  end

  # A component, by its named imports and exports.
  class ComponentType
    # Named imports expected by the component.
    getter imports : Hash(String, Entity)

    # Named exports provided by the component.
    getter exports : Hash(String, Entity)

    # Resource types that instantiation replaces by those supplied for imports.
    getter imported_resources : Array(ResourceType)

    # Resource types that are fresh for every instantiation.
    getter defined_resources : Array(ResourceType)

    # The full names of the imports that have attributes.
    getter import_names : Hash(String, AST::ExternName)

    # The full names of the exports that have attributes.
    getter export_names : Hash(String, AST::ExternName)

    # Number of nodes in the expanded type.
    getter weight : Int32

    # Creates a component type with *imports*, *exports*, *imported_resources*,
    # *defined_resources*, and attributed *import_names* and *export_names*.
    def initialize(@imports = {} of String => Entity, @exports = {} of String => Entity, @imported_resources = [] of ResourceType, @defined_resources = [] of ResourceType,
                   @import_names = {} of String => AST::ExternName, @export_names = {} of String => AST::ExternName)
      @weight = Types.weigh(@imports.each_value) + Types.weigh(@exports.each_value)
      Types.check_weight(@weight)
    end

    # The resource types that this type refers to without defining them.
    getter free_resources : Set(ResourceType) do
      found = Set(ResourceType).new
      {@imports, @exports}.each(&.each_value { |entity| found.concat(Types.free_resources(entity)) })
      found - @imported_resources - @defined_resources
    end

    # Replaces resource types throughout.
    def substitute(resources : Substitution) : ComponentType
      ComponentType.new(
        @imports.transform_values { |entity| Types.substitute(entity, resources) },
        @exports.transform_values { |entity| Types.substitute(entity, resources) },
        @imported_resources, @defined_resources, @import_names, @export_names)
    end
  end

  # The sort of definition that an entity describes.
  def self.sort(entity : Entity) : AST::Sort | AST::CoreSort
    case entity
    in CoreModuleType then AST::CoreSort::Module
    in FuncType       then AST::Sort::Func
    in ValueEntity    then AST::Sort::Value
    in TypeEntity     then AST::Sort::Type
    in ComponentType  then AST::Sort::Component
    in InstanceType   then AST::Sort::Instance
    end
  end

  # Replaces resource types throughout an entity.
  def self.substitute(entity : Entity, resources : Substitution) : Entity
    case entity
    in CoreModuleType              then entity
    in FuncType                    then entity.substitute(resources)
    in ValueEntity                 then ValueEntity.new(entity.type.substitute(resources), entity.equal_to)
    in InstanceType, ComponentType then entity.substitute(resources)
    in TypeEntity
      type = entity.type
      TypeEntity.new(type.is_a?(ResourceType) ? resources.resource(type) : type.substitute(resources))
    end
  end

  # The resource types that something refers to without defining them itself.
  def self.free_resources(type : AnyType | Entity) : Set(ResourceType)
    found = Set(ResourceType).new
    case type
    in ResourceType                then found << type
    in ValueType                   then type.each_resource { |resource| found << resource }
    in CoreModuleType              then nil
    in ValueEntity, TypeEntity     then return free_resources(type.type)
    in InstanceType, ComponentType then return type.free_resources
    in FuncType
      type.params.each { |param| param.type.each_resource { |resource| found << resource } }
      type.result.try(&.each_resource { |resource| found << resource })
    end
    found
  end

  # Expanded size of an entity.
  def self.weight(entity : Entity) : Int32
    case entity
    in CoreModuleType then 1 + entity.imports.size + entity.exports.size
    in FuncType       then 1 + entity.weight
    in ValueEntity    then 1 + entity.type.weight
    in InstanceType, ComponentType
      1 + entity.weight
    in TypeEntity
      type = entity.type
      type.is_a?(ResourceType) ? 1 : 1 + type.weight
    end
  end

  # :nodoc:
  # Sums the expanded weights of *entities* and validates that the total does
  # not exceed `ValueType::MAX_WEIGHT`.
  def self.weigh(entities : Iterator(Entity)) : Int32
    total = entities.sum(0_i64) { |entity| weight(entity) }
    check_weight(total)
    total.to_i32
  end

  # :nodoc:
  # Raises `Awsm::Error::ValidationError` if *total* exceeds `ValueType::MAX_WEIGHT`.
  def self.check_weight(total : Int) : Nil
    raise ::Awsm::Error::ValidationError.new("effective type size exceeds the limit of #{ValueType::MAX_WEIGHT}") if total > ValueType::MAX_WEIGHT
  end
end
