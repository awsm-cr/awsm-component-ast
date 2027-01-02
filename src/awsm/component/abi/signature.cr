module Awsm::Component::Abi
  # :nodoc:
  # The layouts of a function's parameters and result on one side of a call, and
  # the resulting core signature.
  class Signature
    # Layouts of the function's parameters, in order.
    getter params : Array(Layout)

    # Layout of the function's result, or `nil` when there is no result.
    getter result : Layout?

    # All parameters as one tuple, for when they are passed in linear memory.
    getter param_tuple : Layout?

    # Whether parameters are spilled into linear memory behind a single pointer.
    getter? spill_params : Bool

    # Whether the result is passed through linear memory via a pointer.
    getter? spill_result : Bool

    # The lowered core WebAssembly function type for this side of the call.
    getter core_type : ::Awsm::Types::FuncType

    # Which side of a canonical ABI boundary a `Signature` describes.
    enum Side
      Lift
      Lower
    end

    # Computes the canonical ABI signature for *type* on *side* with the given
    # *async*, *callback*, and *wide* (64-bit pointer) options.
    #
    # *param_compiler* and *result_compiler* differ because parameters and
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
