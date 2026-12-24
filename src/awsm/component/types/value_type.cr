module Awsm::Component::Types
  # Nominal identity of a resource. Two resource types are equal only when they
  # are the same object.
  class ResourceType
    # Name used in error messages.
    getter name : String

    # Core type of the representation, `i32` unless the resource says otherwise.
    getter rep : ::Awsm::Types::ValueType

    def initialize(@name : String = "resource", @rep : ::Awsm::Types::ValueType = ::Awsm::Types::ValueType::I32)
    end

    def to_s(io : IO) : Nil
      io << @name
    end
  end

  # Facts about everything reachable from a value type.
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
    # Contains a string, or a list or map of unbounded length.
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
    MAX_WEIGHT = 1_000_000
    MAX_DEPTH  =       100

    # Number of nodes in the expanded type.
    getter weight : Int32 = 1

    # Nesting depth of the expanded type.
    getter depth : Int32 = 1

    getter traits : Traits = Traits::None

    # Calls the block for each directly nested type.
    abstract def each_child(& : ValueType ->) : Nil

    # Rebuilds this type with each directly nested type replaced.
    protected abstract def map_children(resources : ResourceType -> ResourceType) : ValueType

    # Structural equality, except that resources compare by identity.
    abstract def ==(other : ValueType) : Bool

    private macro compare_with(other, type)
      return true if same?({{ other }})
      return false unless {{ other }}.is_a?({{ type }}) && weight == {{ other }}.weight
    end

    private def summarize(own : Traits = Traits::None) : Nil
      weight = 1_i64
      depth = 0
      traits = own
      each_child do |child|
        weight += child.weight
        depth = Math.max(depth, child.depth)
        traits |= child.traits
      end
      raise ::Awsm::Error::ValidationError.new("effective type size exceeds the limit of #{MAX_WEIGHT}") if weight > MAX_WEIGHT
      raise ::Awsm::Error::ValidationError.new("type nesting is too deep") if depth >= MAX_DEPTH
      @weight = weight.to_i32
      @depth = depth + 1
      @traits = traits
    end

    # Replaces every resource type for which the block returns another one.
    def substitute(resources : ResourceType -> ResourceType) : ValueType
      return self unless traits.own? || traits.borrow?
      map_children(resources)
    end

    # :ditto:
    def substitute(&block : ResourceType -> ResourceType) : ValueType
      substitute(block)
    end

    # Calls the block for each resource type reachable from this type.
    def each_resource(&block : ResourceType ->) : Nil
      return unless traits.own? || traits.borrow?
      each_child(&.each_resource(&block))
    end

    def inspect(io : IO) : Nil
      to_s(io)
    end
  end

  # A type without nested types.
  class PrimitiveType < ValueType
    getter kind : AST::Primitive

    def initialize(@kind : AST::Primitive)
      @traits = Traits::ErrorContext if @kind.error_context?
      @traits = Traits::Pointer if @kind.string?
    end

    def each_child(& : ValueType ->) : Nil
    end

    protected def map_children(resources) : ValueType
      self
    end

    def ==(other : ValueType) : Bool
      other.is_a?(PrimitiveType) && other.kind == @kind
    end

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
