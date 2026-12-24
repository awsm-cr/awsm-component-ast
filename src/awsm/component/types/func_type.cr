module Awsm::Component::Types
  # A resolved component function type.
  class FuncType
    getter params : Array(Field)
    getter result : ValueType?
    getter? async : Bool

    def initialize(@params : Array(Field) = [] of Field, @result : ValueType? = nil, @async : Bool = false)
    end

    # Builds a function type from named parameters, for host definitions:
    # `FuncType.build({"when" => U64}, result: BOOL)`.
    def self.build(params : Hash(String, _) = {} of String => ValueType, result : ValueType? = nil, async : Bool = false) : self
      new(params.map { |name, type| Field.new(name, type.as(ValueType)) }, result, async)
    end

    def param_types : Array(ValueType)
      @params.map(&.type)
    end

    # Everything reachable from the parameters and the result.
    def traits : Traits
      result = @result.try(&.traits) || Traits::None
      @params.reduce(result) { |traits, param| traits | param.type.traits }
    end

    # Replaces every resource type for which the block returns another one.
    def substitute(&block : ResourceType -> ResourceType) : FuncType
      return self unless traits.own? || traits.borrow?
      FuncType.new(@params.map { |param| Field.new(param.name, param.type.substitute(block)) }, @result.try(&.substitute(block)), @async)
    end

    def ==(other : FuncType) : Bool
      same?(other) || (@async == other.async? && @params == other.params && @result == other.result)
    end

    def to_s(io : IO) : Nil
      io << "async " if @async
      io << "func("
      @params.join(io, ", ") { |param| io << param.name << ": " << param.type }
      io << ')'
      @result.try { |type| io << " -> " << type }
    end

    def inspect(io : IO) : Nil
      to_s(io)
    end
  end
end
