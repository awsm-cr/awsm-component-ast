# How component values are laid out in linear memory and passed as core values.
module Awsm::Component::Abi
  # Maximum number of core values used to pass parameters flat for synchronous calls.
  MAX_FLAT_PARAMS = 16

  # Maximum number of core values used to pass parameters flat for async lowered calls.
  MAX_FLAT_ASYNC_PARAMS = 4

  # Maximum number of core values used to return a result flat.
  MAX_FLAT_RESULTS = 1

  # :nodoc:
  # Rounds *value* up to a multiple of *align*, which must be a power of two.
  def self.align_to(value : UInt64, align : UInt32) : UInt64
    (value + align - 1) & ~(align.to_u64 - 1)
  end

  # :nodoc:
  # Returns whether elements of *type* may be bulk-copied within one instance.
  def self.none_or_number?(type : Types::ValueType?) : Bool
    return true unless type
    kind = type.as?(Types::PrimitiveType).try(&.kind)
    !(kind.nil? || kind.bool? || kind.char? || kind.string? || kind.error_context?)
  end

  # :nodoc:
  # How values of a type are laid out in memory and as core values.
  #
  # Layouts form the same graph as the types they describe, with specialized
  # types reduced to records and variants.
  class Layout
    # Element sizes at or above this are rejected by validation.
    MAX_SIZE = 1_u64 << 28

    # The canonical ABI representation category of a component value type.
    enum Form
      Scalar
      String
      List
      FixedList
      Record
      Variant
      Flags
      Own
      Borrow
      # A borrow passed to the component implementing the resource.
      Representation
      Stream
      Future
      ErrorContext
    end

    # The component value type described by this layout.
    getter type : Types::ValueType

    # The canonical ABI representation form of `#type`.
    getter form : Form

    # Byte size of a value of this type in linear memory.
    getter size : UInt32

    # Required byte alignment of a value of this type in linear memory.
    getter align : UInt32

    # Number of core values, which may be too large to enumerate.
    getter flat_count : Int64

    # The core types, or nil when there are more than `MAX_FLAT_PARAMS`.
    getter flat : Array(::Awsm::Types::ValueType)?

    # Record fields, variant payloads (nil without payload) or list elements.
    getter children : Array(Layout?)

    # Offset of each record field.
    getter offsets : Array(UInt32)

    # Byte size of a variant's discriminant.
    getter discriminant_size : UInt32

    # Byte offset of a variant's payload from the start of the variant.
    getter payload_offset : UInt32

    # Creates a layout for *type* with the given *form*, byte *size*, *align*,
    # flat representation (*flat_count* and *flat*), and structural metadata.
    #
    # Raises `Awsm::Error::ValidationError` if *size* exceeds `UInt32::MAX`.
    def initialize(@type, @form, size : UInt64, @align, @flat_count, @flat, @children = [] of Layout?, @offsets = [] of UInt32, @discriminant_size = 0_u32, @payload_offset = 0_u32)
      raise ::Awsm::Error::ValidationError.new("values exceed the size of a 32-bit memory") if size > UInt32::MAX
      @size = size.to_u32
    end

    # Returns the non-nil child layout at *index*.
    def child(index : Int) : Layout
      @children[index].not_nil!
    end

    # Computes layouts for one pointer width and one side of a call.
    #
    # *implementer*, when given, answers whether borrows of a resource are passed
    # as representations, which happens when lowering into its implementer.
    class Compiler
      # Shorthand for a core WebAssembly value type.
      alias Core = ::Awsm::Types::ValueType

      @pointer : Core

      # Creates a layout compiler for 64-bit pointers when *wide* is true, or
      # 32-bit pointers otherwise. When *implementer* is provided, borrows of
      # resources for which it returns true use `Form::Representation`.
      def initialize(wide : Bool, @implementer : (Types::ResourceType -> Bool)? = nil)
        @pointer = wide ? Core::I64 : Core::I32
        @pointer_size = wide ? 8_u32 : 4_u32
        @layouts = {} of Types::ValueType => Layout
        @layouts.compare_by_identity
      end

      # Returns the cached or newly computed layout of *type*.
      #
      # Raises `Awsm::Error::ValidationError` if its values are too large to be
      # allowed.
      def compile(type : Types::ValueType) : Layout
        @layouts[type] ||= begin
          layout = build(type)
          raise ::Awsm::Error::ValidationError.new("type exceeds maximum byte size of #{MAX_SIZE - 1}") if layout.size >= MAX_SIZE
          layout
        end
      end

      # Returns the layout of *types* packed as a parameter tuple in linear
      # memory or as map entries, which as a whole can be larger than any one
      # type.
      def compile_params(types : Array(Types::ValueType)) : Layout
        record(Types::TupleType.new(types), types)
      end

      # Builds a layout for *type* without caching or checking `MAX_SIZE`.
      private def build(type : Types::ValueType) : Layout
        case type
        when Types::PrimitiveType then primitive(type)
        when Types::RecordType    then record(type, type.fields.map(&.type))
        when Types::TupleType     then record(type, type.types)
        when Types::VariantType   then variant(type, type.cases.map(&.type))
        when Types::UnionType     then variant(type, type.cases.map(&.type.as(Types::ValueType?)))
        when Types::EnumType      then variant(type, Array(Types::ValueType?).new(type.labels.size, nil))
        when Types::OptionType    then variant(type, [nil, type.type] of Types::ValueType?)
        when Types::ResultType    then variant(type, [type.ok, type.error] of Types::ValueType?)
        when Types::FlagsType     then flags(type)
        when Types::MapType       then pointer_pair(type, :list, [compile_params([type.key, type.value])] of Layout?)
        when Types::ListType      then list(type, type.element, type.length)
        when Types::OwnType       then handle(type, :own)
        when Types::BorrowType    then borrow(type)
        when Types::StreamType    then handle(type, :stream)
        when Types::FutureType    then handle(type, :future)
        else                           raise ::Awsm::Error::ValidationError.new("type #{type} has no layout")
        end
      end

      # Builds a single-core-value layout of equal *size* and alignment.
      private def simple(type, form : Form, size : UInt32, core : Core) : Layout
        Layout.new(type, form, size.to_u64, size, 1_i64, [core])
      end

      # Builds a 4-byte `i32` handle layout for *type*.
      private def handle(type, form : Form) : Layout
        simple(type, form, 4_u32, Core::I32)
      end

      # Builds a two-pointer layout (pointer and length) for strings, lists, or maps.
      private def pointer_pair(type, form : Form, children = [] of Layout?) : Layout
        Layout.new(type, form, 2_u64 * @pointer_size, @pointer_size, 2_i64, [@pointer, @pointer], children)
      end

      # Builds the layout for a primitive value *type*.
      private def primitive(type : Types::PrimitiveType) : Layout
        case type.kind
        in .bool?, .s8?, .u8?   then simple(type, :scalar, 1_u32, Core::I32)
        in .s16?, .u16?         then simple(type, :scalar, 2_u32, Core::I32)
        in .s32?, .u32?, .char? then simple(type, :scalar, 4_u32, Core::I32)
        in .s64?, .u64?         then simple(type, :scalar, 8_u32, Core::I64)
        in .f32?                then simple(type, :scalar, 4_u32, Core::F32)
        in .f64?                then simple(type, :scalar, 8_u32, Core::F64)
        in .error_context?      then simple(type, :error_context, 4_u32, Core::I32)
        in .string?             then pointer_pair(type, :string)
        end
      end

      # Builds the layout for a borrowed resource handle, using its representation
      # when lowering into the resource's implementer.
      private def borrow(type : Types::BorrowType) : Layout
        return handle(type, :borrow) unless @implementer.try(&.call(type.resource))
        rep = type.resource.rep
        simple(type, :representation, rep.i64? ? 8_u32 : 4_u32, rep)
      end

      # Builds the packed bitfield layout for a `Types::FlagsType`.
      private def flags(type : Types::FlagsType) : Layout
        count = type.labels.size
        size = count <= 8 ? 1_u32 : count <= 16 ? 2_u32 : 4_u32
        simple(type, :flags, size, Core::I32)
      end

      # Builds the layout for a dynamic or fixed-length list of *element*.
      private def list(type, element : Types::ValueType, length : UInt32?) : Layout
        child = compile(element)
        return pointer_pair(type, :list, [child] of Layout?) unless length
        flat_count = child.flat_count &* length
        flat_count = Int64::MAX // 4 if flat_count < 0 || (child.flat_count > 0 && flat_count // length != child.flat_count)
        flat = nil
        if flat_count <= MAX_FLAT_PARAMS && (types = child.flat)
          flat = Array(Core).new(flat_count) { |i| types[i % types.size] }
        end
        Layout.new(type, :fixed_list, child.size.to_u64 * length, child.align, flat_count, flat, [child] of Layout?)
      end

      # Builds a record-like layout for *fields*, computing aligned offsets and
      # total size.
      private def record(type, fields : Array(Types::ValueType)) : Layout
        size = 0_u64
        align = 1_u32
        flat_count = 0_i64
        flat = [] of Core
        children = [] of Layout?
        offsets = [] of UInt32
        fields.each do |field|
          child = compile(field)
          size = Abi.align_to(size, child.align)
          raise ::Awsm::Error::ValidationError.new("values exceed the size of a 32-bit memory") if size > UInt32::MAX
          offsets << size.to_u32
          size += child.size
          align = Math.max(align, child.align)
          flat_count = Math.min(flat_count + child.flat_count, Int64::MAX // 4)
          child.flat.try { |types| flat.concat(types) } if flat_count <= MAX_FLAT_PARAMS
          children << child
        end
        Layout.new(type, :record, Abi.align_to(size, align), align, flat_count, flat_count <= MAX_FLAT_PARAMS ? flat : nil, children, offsets)
      end

      # Builds a variant-like layout for *payloads*, computing discriminant size,
      # payload offset, and joined flat types.
      private def variant(type, payloads : Array(Types::ValueType?)) : Layout
        discriminant = payloads.size <= 0x100 ? 1_u32 : payloads.size <= 0x1_0000 ? 2_u32 : 4_u32
        children = payloads.map { |payload| payload.try { |t| compile(t) } }
        payload_align = children.max_of { |child| child.try(&.align) || 1_u32 }
        payload_size = children.max_of { |child| child.try(&.size) || 0_u32 }
        align = Math.max(discriminant, payload_align)
        offset = Abi.align_to(discriminant.to_u64, payload_align)
        flat_count = 1_i64 + children.max_of { |child| child.try(&.flat_count) || 0_i64 }
        Layout.new(type, :variant, Abi.align_to(offset + payload_size, align), align, flat_count,
          flat_count <= MAX_FLAT_PARAMS ? join(children) : nil, children, [] of UInt32, discriminant, offset.to_u32)
      end

      # Joins the flat core types of variant *children* into a single sequence
      # preceded by an `i32` discriminant.
      private def join(children : Array(Layout?)) : Array(Core)
        flat = [Core::I32]
        children.each do |child|
          child.try(&.flat).try &.each_with_index(1) do |core, i|
            if have = flat[i]?
              flat[i] = have == core ? core : {have, core}.all? { |t| t.i32? || t.f32? } ? Core::I32 : Core::I64
            else
              flat << core
            end
          end
        end
        flat
      end
    end
  end
end
