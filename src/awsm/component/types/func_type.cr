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

    # Replaces resource types throughout.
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
