module Awsm::Component::Abi
  # The layouts of a function's parameters and result on one side of a call, and
  # the resulting core signature.
  #
  # :nodoc:
  class Signature
    getter params : Array(Layout)
    getter result : Layout?

    # All parameters or results as one tuple, for when they are passed in memory.
    getter param_tuple : Layout?

    getter? spill_params : Bool
    getter? spill_result : Bool
    getter core_type : ::Awsm::Types::FuncType

    enum Side
      Lift
      Lower
    end

    # `param_compiler` and `result_compiler` differ because parameters and
    # results cross the boundary in opposite directions.
    def initialize(type : Types::FuncType, side : Side, async : Bool, callback : Bool, wide : Bool, param_compiler : Layout::Compiler, result_compiler : Layout::Compiler)
      @params = type.params.map { |param| param_compiler.compile(param.type) }
      @result = type.result.try { |result| result_compiler.compile(result) }
      pointer = wide ? ::Awsm::Types::ValueType::I64 : ::Awsm::Types::ValueType::I32
      limit = async && side.lower? ? MAX_FLAT_ASYNC_PARAMS : MAX_FLAT_PARAMS
      @spill_params = @params.sum(0_i64) { |param| Math.min(param.flat_count, 1_i64 << 32) } > limit
      if @spill_params
        @param_tuple = param_compiler.compile_params(type.param_types)
        params = [pointer]
      else
        params = @params.flat_map(&.flat.not_nil!)
      end
      result_count = @result.try(&.flat_count) || 0_i64
      results = [] of ::Awsm::Types::ValueType
      if !async
        @spill_result = result_count > MAX_FLAT_RESULTS
        if !@spill_result
          @result.try(&.flat).try { |flat| results.concat(flat) }
        elsif side.lift?
          results << pointer
        else
          params << pointer
        end
      elsif side.lift?
        @spill_result = false
        results << ::Awsm::Types::ValueType::I32 if callback
      else
        @spill_result = result_count > 0
        params << pointer if @spill_result
        results << ::Awsm::Types::ValueType::I32
      end
      @core_type = ::Awsm::Types::FuncType.new(params, results)
    end
  end
end
