module Awsm::Component::Types
  # Nominal identity of a resource. Two resource types are equal only when one is
  # the other, possibly under a new name.
  #
  # ```
  # file = Awsm::Component::Types::ResourceType.new("file")
  # exported = file.renamed("open-file")
  # file == exported # => true
  # ```
  class ResourceType
    # Name used in error messages.
    getter name : String

    # Core type of the representation, `i32` unless the resource says otherwise.
    getter rep : ::Awsm::Types::ValueType

    # The resource type that this type became another name for when it was
    # imported or exported, if any.
    getter alias_of : ResourceType?

    @original : ResourceType?

    # Creates a new distinct resource type with *name* and core representation *rep*.
    def initialize(@name : String = "resource", @rep : ::Awsm::Types::ValueType = ::Awsm::Types::ValueType::I32)
    end

    # The same resource under a new *name*, as introduced by exporting it.
    def renamed(name : String) : ResourceType
      copy = ResourceType.new(name, @rep)
      copy.original = original
      copy.alias_of = self
      copy
    end

    # Sets the underlying original resource type or direct alias target.
    protected setter original, alias_of

    # The resource type that this one is a name for.
    protected def original : ResourceType
      @original || self
    end

    # Returns whether this resource type and *other* refer to the same underlying
    # resource identity.
    def ==(other : ResourceType) : Bool
      original.same?(other.original)
    end

    # Hashes this resource type by its underlying `#original` object identity.
    def hash(hasher)
      original.object_id.hash(hasher)
    end

    # Appends `#name` to *io*.
    def to_s(io : IO) : Nil
      io << @name
    end
  end

  # Facts about everything reachable from a value type (`None` when none apply).
  @[Flags]
  enum Traits : UInt8
    # Contains a `borrow`.
    Borrow
    # Contains an `own`.
    Own
    # Contains a `stream` or `future`.
    Async
    # Contains an `error-context`.
    ErrorContext
    # Contains a string, or a list or map of unbounded length, other than as
    # elements of a `stream` or `future`.
    Pointer
    # Contains a handle to a resource whose representation is not `i32`.
    WideRep
  end

  # A resolved component value type.
  #
  # Types are immutable and may be shared, so a small binary can describe a type
  # whose expansion is enormous. `MAX_WEIGHT` and `MAX_DEPTH` bound that
  # expansion, which keeps every traversal of a type bounded.
  abstract class ValueType
    # Maximum permitted expanded node count (`#weight`) for a value type.
    MAX_WEIGHT = 1_000_000

    # Maximum permitted nesting depth (`#depth`) for a value type.
    MAX_DEPTH = 100

    # Number of nodes in the expanded type.
    getter weight : Int32 = 1

    # Nesting depth of the expanded type.
    getter depth : Int32 = 1

    # Summary of traits reachable from this type.
    getter traits : Traits = Traits::None

    # The type that this type became another name for when it was imported or
    # exported, if any.
    getter alias_of : ValueType?

    # An equal type that is told apart by identity, for use under a new name.
    def renamed : ValueType
      copy = dup
      copy.alias_of = self
      copy
    end

    # Records the type that this renamed copy aliases.
    protected setter alias_of

    # Calls the block for each directly nested type.
    abstract def each_child(& : ValueType ->) : Nil

    # Rebuilds this type with each directly nested type replaced using *resources*.
    protected abstract def map_children(resources : Substitution) : ValueType

    # Structural equality, except that resources compare by identity.
    abstract def ==(other : ValueType) : Bool

    # Short-circuits `#==` by checking object identity, runtime *type*, and `#weight`.
    private macro compare_with(other, type)
      return true if same?({{ other }})
      return false unless {{ other }}.is_a?({{ type }}) && weight == {{ other }}.weight
    end

    # Derives the summary from the nested types, whose *hidden* traits do not
    # apply to this type.
    private def summarize(own : Traits = Traits::None, hidden : Traits = Traits::None) : Nil
      weight = 1_i64
      depth = 0
      traits = own
      each_child do |child|
        weight += child.weight
        depth = Math.max(depth, child.depth)
        traits |= child.traits & ~hidden
      end
      raise ::Awsm::Error::ValidationError.new("effective type size exceeds the limit of #{MAX_WEIGHT}") if weight > MAX_WEIGHT
      raise ::Awsm::Error::ValidationError.new("type nesting is too deep") if depth >= MAX_DEPTH
      @weight = weight.to_i32
      @depth = depth + 1
      @traits = traits
    end

    # Replaces resource types throughout.
    def substitute(resources : Substitution) : ValueType
      return self unless resources.affects?(traits)
      # A type can have any number of names, the first of which has to be replaced
      # first.
      names = [] of ValueType
      type = self.as(ValueType?)
      while type && !resources.replaced?(type)
        names << type
        type = type.alias_of
      end
      names.reverse_each(&.replace(resources))
      replace(resources)
    end

    # Replaces resource types in this type, after it was done in `alias_of`.
    protected def replace(resources : Substitution) : ValueType
      resources.value_type(self) do
        rebuilt = map_children(resources)
        next rebuilt unless original = @alias_of
        rebuilt = rebuilt.dup if rebuilt.same?(self)
        rebuilt.alias_of = resources.value_type(original) { original }
        rebuilt
      end
    end

    # Calls the block for each resource type reachable from this type.
    def each_resource(&block : ResourceType ->) : Nil
      return unless traits.own? || traits.borrow?
      each_child(&.each_resource(&block))
    end

    # Appends the same human-readable representation as `#to_s` to *io*.
    def inspect(io : IO) : Nil
      to_s(io)
    end
  end

  # A type without nested types.
  class PrimitiveType < ValueType
    # The primitive kind represented by this type.
    getter kind : AST::Primitive

    # Creates a primitive value type for *kind*.
    def initialize(@kind : AST::Primitive)
      @traits = Traits::ErrorContext if @kind.error_context?
      @traits = Traits::Pointer if @kind.string?
    end

    # Yields nothing, since primitive types have no nested types.
    def each_child(& : ValueType ->) : Nil
    end

    # Returns `self`, since primitive types contain no resources.
    protected def map_children(resources) : ValueType
      self
    end

    # Returns whether *other* is a `PrimitiveType` with the same `#kind`.
    def ==(other : ValueType) : Bool
      other.is_a?(PrimitiveType) && other.kind == @kind
    end

    # Appends the WIT label of `#kind` to *io*.
    def to_s(io : IO) : Nil
      io << @kind.label
    end
  end

  {% for kind in AST::Primitive.constants %}
    # The `{{ kind }}` type.
    {{ kind.stringify.underscore.upcase.id }} = PrimitiveType.new(AST::Primitive::{{ kind }})
  {% end %}

  # The shared type for a primitive kind.
  def self.primitive(kind : AST::Primitive) : PrimitiveType
    {% begin %}
      case kind
      {% for kind in AST::Primitive.constants %}
      in AST::Primitive::{{ kind }} then {{ kind.stringify.underscore.upcase.id }}
      {% end %}
      end
    {% end %}
  end
end
