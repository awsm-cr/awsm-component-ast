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
  class RecordType < ValueType
    include Nominal

    getter fields : Array(Field)

    # The field names, in order.
    getter names : Array(String) { @fields.map(&.name) }

    def initialize(@fields : Array(Field))
      raise ::Awsm::Error::ValidationError.new("record type must have at least one field") if @fields.empty?
      summarize
    end

    def each_child(& : ValueType ->) : Nil
      @fields.each { |field| yield field.type }
    end

    protected def map_children(resources) : ValueType
      RecordType.new(@fields.map { |field| Field.new(field.name, field.type.substitute(resources)) })
    end

    def ==(other : ValueType) : Bool
      compare_with(other, RecordType)
      @fields == other.fields
    end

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

    getter cases : Array(Case)

    def initialize(@cases : Array(Case))
      raise ::Awsm::Error::ValidationError.new("variant type must have at least one case") if @cases.empty?
      summarize
      number_cases(@cases.size) { |i| @cases[i].name }
    end

    private def find_case(name : String) : Int32?
      @cases.index { |item| item.name == name }
    end

    def each_child(& : ValueType ->) : Nil
      @cases.each { |item| item.type.try { |type| yield type } }
    end

    protected def map_children(resources) : ValueType
      VariantType.new(@cases.map { |item| Case.new(item.name, item.type.try(&.substitute(resources))) })
    end

    def ==(other : ValueType) : Bool
      compare_with(other, VariantType)
      @cases == other.cases
    end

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

    getter cases : Array(Field)

    def initialize(@cases : Array(Field))
      raise ::Awsm::Error::ValidationError.new("union type must have at least one case") if @cases.empty?
      summarize
      number_cases(@cases.size) { |i| @cases[i].name }
    end

    private def find_case(name : String) : Int32?
      @cases.index { |item| item.name == name }
    end

    def each_child(& : ValueType ->) : Nil
      @cases.each { |item| yield item.type }
    end

    protected def map_children(resources) : ValueType
      UnionType.new(@cases.map { |item| Field.new(item.name, item.type.substitute(resources)) })
    end

    def ==(other : ValueType) : Bool
      compare_with(other, UnionType)
      @cases == other.cases
    end

    def to_s(io : IO) : Nil
      io << "union { "
      @cases.join(io, ", ") { |item| io << item.name << '(' << item.type << ')' }
      io << " }"
    end
  end

  # A list, of fixed length when `length` is set.
  class ListType < ValueType
    getter element : ValueType
    getter length : UInt32?

    def initialize(@element : ValueType, @length : UInt32? = nil)
      raise ::Awsm::Error::ValidationError.new("fixed-length list must have at least one element") if @length == 0
      summarize(@length ? Traits::None : Traits::Pointer)
    end

    def each_child(& : ValueType ->) : Nil
      yield @element
    end

    protected def map_children(resources) : ValueType
      ListType.new(@element.substitute(resources), @length)
    end

    def ==(other : ValueType) : Bool
      compare_with(other, ListType)
      @length == other.length && @element == other.element
    end

    def to_s(io : IO) : Nil
      io << "list<" << @element
      @length.try { |length| io << ", " << length }
      io << '>'
    end
  end

  # Values by key.
  class MapType < ValueType
    getter key : ValueType
    getter value : ValueType

    def initialize(@key : ValueType, @value : ValueType)
      summarize(Traits::Pointer)
    end

    def each_child(& : ValueType ->) : Nil
      yield @key
      yield @value
    end

    protected def map_children(resources) : ValueType
      MapType.new(@key.substitute(resources), @value.substitute(resources))
    end

    def ==(other : ValueType) : Bool
      compare_with(other, MapType)
      @key == other.key && @value == other.value
    end

    def to_s(io : IO) : Nil
      io << "map<" << @key << ", " << @value << '>'
    end
  end

  # Values by position.
  class TupleType < ValueType
    getter types : Array(ValueType)

    def initialize(@types : Array(ValueType))
      raise ::Awsm::Error::ValidationError.new("tuple type must have at least one type") if @types.empty?
      summarize
    end

    def each_child(& : ValueType ->) : Nil
      @types.each { |type| yield type }
    end

    protected def map_children(resources) : ValueType
      TupleType.new(@types.map(&.substitute(resources)))
    end

    def ==(other : ValueType) : Bool
      compare_with(other, TupleType)
      @types == other.types
    end

    def to_s(io : IO) : Nil
      io << "tuple<"
      @types.join(io, ", ")
      io << '>'
    end
  end

  # Any combination of labels.
  class FlagsType < ValueType
    include Nominal

    MAX_FLAGS = 32

    getter labels : Array(String)

    def initialize(@labels : Array(String))
      raise ::Awsm::Error::ValidationError.new("flags must have at least one entry") if @labels.empty?
      raise ::Awsm::Error::ValidationError.new("cannot have more than #{MAX_FLAGS} flags") if @labels.size > MAX_FLAGS
    end

    def each_child(& : ValueType ->) : Nil
    end

    protected def map_children(resources) : ValueType
      self
    end

    def ==(other : ValueType) : Bool
      compare_with(other, FlagsType)
      @labels == other.labels
    end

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

    getter labels : Array(String)

    def initialize(@labels : Array(String))
      raise ::Awsm::Error::ValidationError.new("enum type must have at least one variant") if @labels.empty?
      number_cases(@labels.size) { |i| @labels[i] }
    end

    private def find_case(name : String) : Int32?
      @labels.index(name)
    end

    def each_child(& : ValueType ->) : Nil
    end

    protected def map_children(resources) : ValueType
      self
    end

    def ==(other : ValueType) : Bool
      compare_with(other, EnumType)
      @labels == other.labels
    end

    def to_s(io : IO) : Nil
      io << "enum { "
      @labels.join(io, ", ")
      io << " }"
    end
  end

  # A value or nothing.
  class OptionType < ValueType
    getter type : ValueType

    def initialize(@type : ValueType)
      summarize
    end

    def each_child(& : ValueType ->) : Nil
      yield @type
    end

    protected def map_children(resources) : ValueType
      OptionType.new(@type.substitute(resources))
    end

    def ==(other : ValueType) : Bool
      compare_with(other, OptionType)
      @type == other.type
    end

    def to_s(io : IO) : Nil
      io << "option<" << @type << '>'
    end
  end

  # Success or an error, each with or without a value.
  class ResultType < ValueType
    getter ok : ValueType?
    getter error : ValueType?

    def initialize(@ok : ValueType? = nil, @error : ValueType? = nil)
      summarize
    end

    def each_child(& : ValueType ->) : Nil
      @ok.try { |type| yield type }
      @error.try { |type| yield type }
    end

    protected def map_children(resources) : ValueType
      ResultType.new(@ok.try(&.substitute(resources)), @error.try(&.substitute(resources)))
    end

    def ==(other : ValueType) : Bool
      compare_with(other, ResultType)
      @ok == other.ok && @error == other.error
    end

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
    getter resource : ResourceType

    def initialize(@resource : ResourceType)
      wide = @resource.rep.i32? ? Traits::None : Traits::WideRep
      @traits = trait | wide
    end

    private abstract def trait : Traits

    def each_resource(&block : ResourceType ->) : Nil
      block.call(@resource)
    end

    def each_child(& : ValueType ->) : Nil
    end

    protected def map_children(resources) : ValueType
      replacement = resources.resource(@resource)
      replacement.same?(@resource) ? self : self.class.new(replacement)
    end

    def ==(other : ValueType) : Bool
      other.is_a?(HandleType) && other.class == self.class && other.resource == @resource
    end
  end

  # A handle that is passed on.
  class OwnType < HandleType
    private def trait : Traits
      Traits::Own
    end

    def to_s(io : IO) : Nil
      io << "own<" << @resource << '>'
    end
  end

  # A handle that is only lent for a call.
  class BorrowType < HandleType
    private def trait : Traits
      Traits::Borrow
    end

    def to_s(io : IO) : Nil
      io << "borrow<" << @resource << '>'
    end
  end

  # Base of `stream` and `future`, whose element type is optional.
  abstract class AsyncType < ValueType
    getter element : ValueType?

    def initialize(@element : ValueType? = nil)
      # Such a value is an index, whatever the elements are.
      summarize(Traits::Async, hidden: Traits::Pointer)
    end

    def each_child(& : ValueType ->) : Nil
      @element.try { |type| yield type }
    end

    protected def map_children(resources) : ValueType
      self.class.new(@element.try(&.substitute(resources)))
    end

    def ==(other : ValueType) : Bool
      return true if same?(other)
      other.is_a?(AsyncType) && other.class == self.class && other.weight == weight && other.element == @element
    end

    private def describe(io : IO, name : String) : Nil
      io << name
      @element.try { |type| io << '<' << type << '>' }
    end
  end

  # The end of a stream of values.
  class StreamType < AsyncType
    def to_s(io : IO) : Nil
      describe(io, "stream")
    end
  end

  # The end of a future, which delivers at most one value.
  class FutureType < AsyncType
    def to_s(io : IO) : Nil
      describe(io, "future")
    end
  end
end
