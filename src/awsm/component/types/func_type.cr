module Awsm::Component::Types
  # A resolved component function type.
  #
  # ```
  # fn = Awsm::Component::Types::FuncType.build(
  #   {"x" => Awsm::Component::Types::U32},
  #   result: Awsm::Component::Types::BOOL,
  # )
  # fn.to_s # => "func(x: u32) -> bool"
  # ```
  class FuncType
    # Named parameter types, in order.
    getter params : Array(Field)

    # Optional return value type.
    getter result : ValueType?

    # Whether this function uses the async calling convention.
    getter? async : Bool

    # Creates a function type with *params*, an optional *result*, and an
    # *async* flag.
    def initialize(@params : Array(Field) = [] of Field, @result : ValueType? = nil, @async : Bool = false)
    end

    # Builds a function type from named *params* with an optional *result* and
    # *async* flag, for host definitions.
    #
    # ```
    # Awsm::Component::Types::FuncType.build(
    #   {"when" => Awsm::Component::Types::U64},
    #   result: Awsm::Component::Types::BOOL,
    # )
    # ```
    def self.build(params : Hash(String, _) = {} of String => ValueType, result : ValueType? = nil, async : Bool = false) : self
      new(params.map { |name, type| Field.new(name, type.as(ValueType)) }, result, async)
    end

    # Returns the parameter value types in order, without their names.
    def param_types : Array(ValueType)
      @params.map(&.type)
    end

    # Everything reachable from the parameters and the result.
    def traits : Traits
      result = @result.try(&.traits) || Traits::None
      @params.reduce(result) { |traits, param| traits | param.type.traits }
    end

    # Replaces resource types throughout using *resources*.
    def substitute(resources : Substitution) : FuncType
      return self unless resources.affects?(traits)
      FuncType.new(@params.map { |param| Field.new(param.name, param.type.substitute(resources)) }, @result.try(&.substitute(resources)), @async)
    end

    # Number of nodes in the expanded type.
    def weight : Int32
      total = @params.sum(0_i64, &.type.weight) + (@result.try(&.weight) || 0)
      Types.check_weight(total)
      total.to_i32
    end

    # Returns whether this function type equals *other* structurally (including
    # parameter names, result type, and async flag).
    def ==(other : FuncType) : Bool
      same?(other) || (@async == other.async? && @params == other.params && @result == other.result)
    end

    # Appends the WIT-style signature representation to *io*.
    def to_s(io : IO) : Nil
      io << "async " if @async
      io << "func("
      @params.join(io, ", ") { |param| io << param.name << ": " << param.type }
      io << ')'
      @result.try { |type| io << " -> " << type }
    end

    # Appends the same human-readable representation as `#to_s` to *io*.
    def inspect(io : IO) : Nil
      to_s(io)
    end
  end
end
