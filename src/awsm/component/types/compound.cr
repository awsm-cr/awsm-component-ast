module Awsm::Component::Types
  # A named field, or a variant case with an optional payload.
  record Field, name : String, type : ValueType
  # A case of a variant, which may carry a value.
  record Case, name : String, type : ValueType?

  # A value type that needs a name to be used across component boundaries.
  module Nominal
  end

  # Types whose values are one of several named cases.
  module Cases
    # From how many cases on a table is worth it.
    private TABLE_SIZE = 16

    # Numbers of the cases if there are many: guests can pass lists with millions of
    # values that each have to be found.
    @case_numbers : Hash(String, Int32)?

    # The number of the case with that name, if there is one.
    #
    # ```
    # Awsm::Component::Types::EnumType.new(["red", "green"]).case_index("green") # => 1
    # ```
    def case_index(name : String) : Int32?
      if numbers = @case_numbers
        numbers[name]?
      else
        find_case(name)
      end
    end

    # Linearly searches for the index of the case named *name*, or returns `nil`.
    private abstract def find_case(name : String) : Int32?

    # Has to happen before threads share the type.
    private def number_cases(count : Int32, & : Int32 -> String) : Nil
      return if count < TABLE_SIZE
      numbers = Hash(String, Int32).new(initial_capacity: count)
      count.times { |i| numbers.put_if_absent(yield(i), i) }
      @case_numbers = numbers
    end
  end

  # Named fields.
  #
  # ```
  # point = Awsm::Component::Types::RecordType.new([
  #   Awsm::Component::Types::Field.new("x", Awsm::Component::Types::F32),
  #   Awsm::Component::Types::Field.new("y", Awsm::Component::Types::F32),
  # ])
  # point.to_s # => "record { x: f32, y: f32 }"
  # ```
  class RecordType < ValueType
    include Nominal

    # The record's named fields, in order.
    getter fields : Array(Field)

    # The field names, in order.
    getter names : Array(String) { @fields.map(&.name) }

    # Creates a record type with *fields*.
    # Raises `Awsm::Error::ValidationError` if *fields* is empty.
    def initialize(@fields : Array(Field))
      raise ::Awsm::Error::ValidationError.new("record type must have at least one field") if @fields.empty?
      summarize
    end

    # Yields the type of each field in order.
    def each_child(& : ValueType ->) : Nil
      @fields.each { |field| yield field.type }
    end

    # Rebuilds this record with *resources* substituted into each field type.
    protected def map_children(resources) : ValueType
      RecordType.new(@fields.map { |field| Field.new(field.name, field.type.substitute(resources)) })
    end

    # Returns whether *other* is a `RecordType` with equal `#fields`.
    def ==(other : ValueType) : Bool
      compare_with(other, RecordType)
      @fields == other.fields
    end

    # Appends the WIT-style record representation to *io*.
    def to_s(io : IO) : Nil
      io << "record { "
      @fields.join(io, ", ") { |field| io << field.name << ": " << field.type }
      io << " }"
    end
  end

  # One of several named cases.
  class VariantType < ValueType
    include Nominal
    include Cases

    # The variant's named cases, in order.
    getter cases : Array(Case)

    # Creates a variant type with *cases*.
    # Raises `Awsm::Error::ValidationError` if *cases* is empty.
    def initialize(@cases : Array(Case))
      raise ::Awsm::Error::ValidationError.new("variant type must have at least one case") if @cases.empty?
      summarize
      number_cases(@cases.size) { |i| @cases[i].name }
    end

    # Linearly searches `#cases` for the index of *name*.
    private def find_case(name : String) : Int32?
      @cases.index { |item| item.name == name }
    end

    # Yields the payload type of each case that carries one.
    def each_child(& : ValueType ->) : Nil
      @cases.each { |item| item.type.try { |type| yield type } }
    end

    # Rebuilds this variant with *resources* substituted into each case payload.
    protected def map_children(resources) : ValueType
      VariantType.new(@cases.map { |item| Case.new(item.name, item.type.try(&.substitute(resources))) })
    end

    # Returns whether *other* is a `VariantType` with equal `#cases`.
    def ==(other : ValueType) : Bool
      compare_with(other, VariantType)
      @cases == other.cases
    end

    # Appends the WIT-style variant representation to *io*.
    def to_s(io : IO) : Nil
      io << "variant { "
      @cases.join(io, ", ") do |item|
        io << item.name
        item.type.try { |type| io << '(' << type << ')' }
      end
      io << " }"
    end
  end

  # A variant whose cases are distinguishable by the type of their payload.
  class UnionType < ValueType
    include Nominal
    include Cases

    # The union's typed cases, in order.
    getter cases : Array(Field)

    # Creates a union type with *cases*.
    # Raises `Awsm::Error::ValidationError` if *cases* is empty.
    def initialize(@cases : Array(Field))
      raise ::Awsm::Error::ValidationError.new("union type must have at least one case") if @cases.empty?
      summarize
      number_cases(@cases.size) { |i| @cases[i].name }
    end

    # Linearly searches `#cases` for the index of *name*.
    private def find_case(name : String) : Int32?
      @cases.index { |item| item.name == name }
    end

    # Yields the payload type of each case in order.
    def each_child(& : ValueType ->) : Nil
      @cases.each { |item| yield item.type }
    end

    # Rebuilds this union with *resources* substituted into each case type.
    protected def map_children(resources) : ValueType
      UnionType.new(@cases.map { |item| Field.new(item.name, item.type.substitute(resources)) })
    end

    # Returns whether *other* is a `UnionType` with equal `#cases`.
    def ==(other : ValueType) : Bool
      compare_with(other, UnionType)
      @cases == other.cases
    end

    # Appends the WIT-style union representation to *io*.
    def to_s(io : IO) : Nil
      io << "union { "
      @cases.join(io, ", ") { |item| io << item.name << '(' << item.type << ')' }
      io << " }"
    end
  end

  # A list, of fixed length when `#length` is set.
  class ListType < ValueType
    # Type of each element in the list.
    getter element : ValueType

    # Fixed element count, or `nil` for a dynamically sized list.
    getter length : UInt32?

    # Creates a list type of *element* with an optional fixed *length*.
    # Raises `Awsm::Error::ValidationError` if *length* is `0`.
    def initialize(@element : ValueType, @length : UInt32? = nil)
      raise ::Awsm::Error::ValidationError.new("fixed-length list must have at least one element") if @length == 0
      summarize(@length ? Traits::None : Traits::Pointer)
    end

    # Yields `#element`.
    def each_child(& : ValueType ->) : Nil
      yield @element
    end

    # Rebuilds this list with *resources* substituted into `#element`.
    protected def map_children(resources) : ValueType
      ListType.new(@element.substitute(resources), @length)
    end

    # Returns whether *other* is a `ListType` with the same `#length` and `#element`.
    def ==(other : ValueType) : Bool
      compare_with(other, ListType)
      @length == other.length && @element == other.element
    end

    # Appends the WIT-style list representation to *io*.
    def to_s(io : IO) : Nil
      io << "list<" << @element
      @length.try { |length| io << ", " << length }
      io << '>'
    end
  end

  # Values by key.
  class MapType < ValueType
    # Type of map keys.
    getter key : ValueType

    # Type of map values.
    getter value : ValueType

    # Creates a map type from *key* to *value*.
    def initialize(@key : ValueType, @value : ValueType)
      summarize(Traits::Pointer)
    end

    # Yields `#key` and `#value`.
    def each_child(& : ValueType ->) : Nil
      yield @key
      yield @value
    end

    # Rebuilds this map with *resources* substituted into `#key` and `#value`.
    protected def map_children(resources) : ValueType
      MapType.new(@key.substitute(resources), @value.substitute(resources))
    end

    # Returns whether *other* is a `MapType` with equal `#key` and `#value`.
    def ==(other : ValueType) : Bool
      compare_with(other, MapType)
      @key == other.key && @value == other.value
    end

    # Appends the WIT-style map representation to *io*.
    def to_s(io : IO) : Nil
      io << "map<" << @key << ", " << @value << '>'
    end
  end

  # Values by position.
  class TupleType < ValueType
    # Element types of the tuple, in order.
    getter types : Array(ValueType)

    # Creates a tuple type with *types*.
    # Raises `Awsm::Error::ValidationError` if *types* is empty.
    def initialize(@types : Array(ValueType))
      raise ::Awsm::Error::ValidationError.new("tuple type must have at least one type") if @types.empty?
      summarize
    end

    # Yields each element type in `#types`.
    def each_child(& : ValueType ->) : Nil
      @types.each { |type| yield type }
    end

    # Rebuilds this tuple with *resources* substituted into each element type.
    protected def map_children(resources) : ValueType
      TupleType.new(@types.map(&.substitute(resources)))
    end

    # Returns whether *other* is a `TupleType` with equal `#types`.
    def ==(other : ValueType) : Bool
      compare_with(other, TupleType)
      @types == other.types
    end

    # Appends the WIT-style tuple representation to *io*.
    def to_s(io : IO) : Nil
      io << "tuple<"
      @types.join(io, ", ")
      io << '>'
    end
  end

  # Any combination of labels.
  class FlagsType < ValueType
    include Nominal

    # Maximum number of flag labels permitted in a single flags type.
    MAX_FLAGS = 32

    # Flag bit labels, in bit order.
    getter labels : Array(String)

    # Creates a flags type with *labels*.
    # Raises `Awsm::Error::ValidationError` if *labels* is empty or exceeds `MAX_FLAGS`.
    def initialize(@labels : Array(String))
      raise ::Awsm::Error::ValidationError.new("flags must have at least one entry") if @labels.empty?
      raise ::Awsm::Error::ValidationError.new("cannot have more than #{MAX_FLAGS} flags") if @labels.size > MAX_FLAGS
    end

    # Yields nothing, since flags types have no nested value types.
    def each_child(& : ValueType ->) : Nil
    end

    # Returns `self`, since flags types contain no resources.
    protected def map_children(resources) : ValueType
      self
    end

    # Returns whether *other* is a `FlagsType` with equal `#labels`.
    def ==(other : ValueType) : Bool
      compare_with(other, FlagsType)
      @labels == other.labels
    end

    # Appends the WIT-style flags representation to *io*.
    def to_s(io : IO) : Nil
      io << "flags { "
      @labels.join(io, ", ")
      io << " }"
    end
  end

  # One of several labels.
  class EnumType < ValueType
    include Nominal
    include Cases

    # Case labels of the enum, in discriminant order.
    getter labels : Array(String)

    # Creates an enum type with *labels*.
    # Raises `Awsm::Error::ValidationError` if *labels* is empty.
    def initialize(@labels : Array(String))
      raise ::Awsm::Error::ValidationError.new("enum type must have at least one variant") if @labels.empty?
      number_cases(@labels.size) { |i| @labels[i] }
    end

    # Linearly searches `#labels` for the index of *name*.
    private def find_case(name : String) : Int32?
      @labels.index(name)
    end

    # Yields nothing, since enum types have no nested value types.
    def each_child(& : ValueType ->) : Nil
    end

    # Returns `self`, since enum types contain no resources.
    protected def map_children(resources) : ValueType
      self
    end

    # Returns whether *other* is an `EnumType` with equal `#labels`.
    def ==(other : ValueType) : Bool
      compare_with(other, EnumType)
      @labels == other.labels
    end

    # Appends the WIT-style enum representation to *io*.
    def to_s(io : IO) : Nil
      io << "enum { "
      @labels.join(io, ", ")
      io << " }"
    end
  end

  # A value or nothing.
  class OptionType < ValueType
    # The wrapped payload type.
    getter type : ValueType

    # Creates an option type wrapping *type*.
    def initialize(@type : ValueType)
      summarize
    end

    # Yields `#type`.
    def each_child(& : ValueType ->) : Nil
      yield @type
    end

    # Rebuilds this option with *resources* substituted into `#type`.
    protected def map_children(resources) : ValueType
      OptionType.new(@type.substitute(resources))
    end

    # Returns whether *other* is an `OptionType` with an equal `#type`.
    def ==(other : ValueType) : Bool
      compare_with(other, OptionType)
      @type == other.type
    end

    # Appends the WIT-style option representation to *io*.
    def to_s(io : IO) : Nil
      io << "option<" << @type << '>'
    end
  end

  # Success or an error, each with or without a value.
  class ResultType < ValueType
    # Optional payload type for the `ok` case.
    getter ok : ValueType?

    # Optional payload type for the `error` case.
    getter error : ValueType?

    # Creates a result type with optional *ok* and *error* payload types.
    def initialize(@ok : ValueType? = nil, @error : ValueType? = nil)
      summarize
    end

    # Yields `#ok` and `#error` when present.
    def each_child(& : ValueType ->) : Nil
      @ok.try { |type| yield type }
      @error.try { |type| yield type }
    end

    # Rebuilds this result with *resources* substituted into `#ok` and `#error`.
    protected def map_children(resources) : ValueType
      ResultType.new(@ok.try(&.substitute(resources)), @error.try(&.substitute(resources)))
    end

    # Returns whether *other* is a `ResultType` with equal `#ok` and `#error` types.
    def ==(other : ValueType) : Bool
      compare_with(other, ResultType)
      @ok == other.ok && @error == other.error
    end

    # Appends the WIT-style result representation to *io*.
    def to_s(io : IO) : Nil
      io << "result"
      return unless @ok || @error
      io << '<'
      (ok = @ok) ? (io << ok) : (io << '_')
      @error.try { |type| io << ", " << type }
      io << '>'
    end
  end

  # Base of `own` and `borrow` handles.
  abstract class HandleType < ValueType
    # The resource type referenced by this handle.
    getter resource : ResourceType

    # Creates a handle type referencing *resource*.
    def initialize(@resource : ResourceType)
      wide = @resource.rep.i32? ? Traits::None : Traits::WideRep
      @traits = trait | wide
    end

    # Returns the `Traits` flag corresponding to this handle kind (`Own` or `Borrow`).
    private abstract def trait : Traits

    # Yields `#resource`.
    def each_resource(&block : ResourceType ->) : Nil
      block.call(@resource)
    end

    # Yields nothing, since handle types have no nested value types.
    def each_child(& : ValueType ->) : Nil
    end

    # Replaces `#resource` using *resources*, returning `self` if unchanged.
    protected def map_children(resources) : ValueType
      replacement = resources.resource(@resource)
      replacement.same?(@resource) ? self : self.class.new(replacement)
    end

    # Returns whether *other* is the same handle subclass referencing an equal `#resource`.
    def ==(other : ValueType) : Bool
      other.is_a?(HandleType) && other.class == self.class && other.resource == @resource
    end
  end

  # A handle that is passed on.
  class OwnType < HandleType
    # Returns `Traits::Own`.
    private def trait : Traits
      Traits::Own
    end

    # Appends `"own<...>"` to *io*.
    def to_s(io : IO) : Nil
      io << "own<" << @resource << '>'
    end
  end

  # A handle that is only lent for a call.
  class BorrowType < HandleType
    # Returns `Traits::Borrow`.
    private def trait : Traits
      Traits::Borrow
    end

    # Appends `"borrow<...>"` to *io*.
    def to_s(io : IO) : Nil
      io << "borrow<" << @resource << '>'
    end
  end

  # Base of `stream` and `future`, whose element type is optional.
  abstract class AsyncType < ValueType
    # Optional element type carried by the stream or future.
    getter element : ValueType?

    # Creates an async type with an optional *element* type.
    def initialize(@element : ValueType? = nil)
      # Such a value is an index, whatever the elements are.
      summarize(Traits::Async, hidden: Traits::Pointer)
    end

    # Yields `#element` if present.
    def each_child(& : ValueType ->) : Nil
      @element.try { |type| yield type }
    end

    # Rebuilds this async type with *resources* substituted into `#element`.
    protected def map_children(resources) : ValueType
      self.class.new(@element.try(&.substitute(resources)))
    end

    # Returns whether *other* is the same async subclass with an equal `#element`.
    def ==(other : ValueType) : Bool
      return true if same?(other)
      other.is_a?(AsyncType) && other.class == self.class && other.weight == weight && other.element == @element
    end

    # Appends *name* and, when `#element` is present, `"<element>"` to *io*.
    private def describe(io : IO, name : String) : Nil
      io << name
      @element.try { |type| io << '<' << type << '>' }
    end
  end

  # The end of a stream of values.
  class StreamType < AsyncType
    # Appends the WIT-style stream representation to *io*.
    def to_s(io : IO) : Nil
      describe(io, "stream")
    end
  end

  # The end of a future, which delivers at most one value.
  class FutureType < AsyncType
    # Appends the WIT-style future representation to *io*.
    def to_s(io : IO) : Nil
      describe(io, "future")
    end
  end
end
