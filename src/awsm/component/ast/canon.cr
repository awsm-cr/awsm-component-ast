module Awsm::Component::AST
  # How strings are encoded in linear memory.
  enum StringEncoding : UInt8
    UTF8        = 0
    UTF16       = 1
    Latin1UTF16 = 2
  end

  # The `canonopt`s of a canonical definition.
  record CanonOptions,
    string_encoding : StringEncoding? = nil,
    memory : UInt32? = nil,
    realloc : UInt32? = nil,
    post_return : UInt32? = nil,
    async : Bool = false,
    callback : UInt32? = nil

  # `(canon lift ...)`, defining a component function.
  record CanonLift, core_func : UInt32, options : CanonOptions, type_index : UInt32

  # `(canon lower ...)`, defining a core function.
  record CanonLower, func : UInt32, options : CanonOptions

  # `(canon task.return ...)`.
  record CanonTaskReturn, result : ValType?, options : CanonOptions

  # Built-ins with no immediates, numbered by opcode.
  enum SimpleBuiltin : UInt8
    TaskCancel        = 0x05
    SubtaskDrop       = 0x0d
    ErrorContextDrop  = 0x1e
    WaitableSetNew    = 0x1f
    WaitableSetDrop   = 0x22
    WaitableJoin      = 0x23
    BackpressureInc   = 0x24
    BackpressureDec   = 0x25
    ThreadIndex       = 0x26
    ThreadResumeLater = 0x28
  end

  # Built-ins whose only immediate is a vestigial zero byte.
  enum ThreadBuiltin : UInt8
    Yield              = 0x0c
    Suspend            = 0x29
    SuspendThenResume  = 0x2a
    YieldThenResume    = 0x2b
    SuspendThenPromote = 0x2c
    YieldThenPromote   = 0x2d
  end

  # Built-ins taking one component type index.
  enum TypedBuiltin : UInt8
    ResourceNew        = 0x02
    ResourceDrop       = 0x03
    ResourceRep        = 0x04
    StreamNew          = 0x0e
    StreamDropReadable = 0x13
    StreamDropWritable = 0x14
    FutureNew          = 0x15
    FutureDropReadable = 0x1a
    FutureDropWritable = 0x1b
    StreamForward      = 0x2e
    FutureForward      = 0x2f
  end

  # Built-ins taking a stream or future type and options.
  enum CopyBuiltin : UInt8
    StreamRead  = 0x0f
    StreamWrite = 0x10
    FutureRead  = 0x16
    FutureWrite = 0x17
  end

  # Built-ins taking a stream or future type and an `async?` flag.
  enum CancelBuiltin : UInt8
    StreamCancelRead  = 0x11
    StreamCancelWrite = 0x12
    FutureCancelRead  = 0x18
    FutureCancelWrite = 0x19
  end

  # What a `CanonErrorContext` does.
  enum ErrorContextBuiltin : UInt8
    New          = 0x1c
    DebugMessage = 0x1d
  end

  # What a `CanonWaitableSet` does.
  enum WaitableSetBuiltin : UInt8
    Wait = 0x20
    Poll = 0x21
  end

  # A built-in without immediates.
  record CanonSimple, builtin : SimpleBuiltin
  # A built-in that switches between, suspends or resumes threads.
  record CanonThread, builtin : ThreadBuiltin
  # A built-in for a resource, stream or future type.
  record CanonTyped, builtin : TypedBuiltin, type_index : UInt32
  # Reads or writes a stream or future.
  record CanonCopy, builtin : CopyBuiltin, type_index : UInt32, options : CanonOptions
  # Cancels a read or write of a stream or future.
  record CanonCancel, builtin : CancelBuiltin, type_index : UInt32, async : Bool
  # Creates or inspects an error context.
  record CanonErrorContext, builtin : ErrorContextBuiltin, options : CanonOptions
  # Waits for or polls a set of waitables.
  record CanonWaitableSet, builtin : WaitableSetBuiltin, memory : UInt32
  # `(canon subtask.cancel)`.
  record CanonSubtaskCancel, async : Bool

  # `context.get` or `context.set`.
  record CanonContext, set : Bool, type : ::Awsm::Types::ValueType, slot : UInt32

  # `(canon thread.new-indirect)`: a thread that runs a function in a table.
  record CanonThreadNewIndirect, type_index : UInt32, table : UInt32
  # `(canon thread.spawn-ref)`.
  record CanonThreadSpawnRef, shared : Bool, type_index : UInt32
  # `(canon thread.spawn-indirect)`.
  record CanonThreadSpawnIndirect, shared : Bool, type_index : UInt32, table : UInt32
  # `(canon thread.available-parallelism)`.
  record CanonThreadParallelism, shared : Bool

  # Canonical definitions that define a core function.
  alias CoreFuncCanon = CanonLower | CanonTaskReturn | CanonSimple | CanonThread | CanonTyped | CanonCopy |
                        CanonCancel | CanonErrorContext | CanonWaitableSet | CanonSubtaskCancel | CanonContext |
                        CanonThreadNewIndirect | CanonThreadSpawnRef | CanonThreadSpawnIndirect |
                        CanonThreadParallelism
end
