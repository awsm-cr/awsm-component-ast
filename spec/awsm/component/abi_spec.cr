require "../../spec_helper"

private alias T = Awsm::Component::Types
private alias Abi = Awsm::Component::Abi
private alias Core = Awsm::Types::ValueType

private def layout(type, wide = false)
  Abi::Layout::Compiler.new(wide).compile(type)
end

private def sizes(type, wide = false)
  layout = layout(type, wide)
  {layout.size, layout.align, layout.flat_count}
end

private def signature(type, side, async = false)
  compiler = Abi::Layout::Compiler.new(false)
  Abi::Signature.new(type, side, async, false, false, compiler, compiler)
end

describe Awsm::Component::Abi do
  it "lays out values in memory" do
    sizes(T::BOOL).should eq({1, 1, 1})
    sizes(T::CHAR).should eq({4, 4, 1})
    sizes(T::STRING).should eq({8, 4, 2})
    sizes(T::STRING, wide: true).should eq({16, 8, 2})
    sizes(T::TupleType.new([T::U8, T::U64, T::U16] of T::ValueType)).should eq({24, 8, 3})
    sizes(T::OptionType.new(T::U64)).should eq({16, 8, 2})
    sizes(T::ListType.new(T::U16, 3_u32)).should eq({6, 2, 3})
    sizes(T::EnumType.new(["a"])).should eq({1, 1, 1})
    sizes(T::EnumType.new(Array.new(300) { |i| "a#{i}" })).should eq({2, 2, 1})
    {1 => {1, 1, 1}, 9 => {2, 2, 1}, 17 => {4, 4, 1}, 32 => {4, 4, 1}}.each do |count, expected|
      sizes(T::FlagsType.new(Array.new(count) { |i| "a#{i}" })).should eq expected
    end
    layout(T::RecordType.new([T::Field.new("a", T::U8), T::Field.new("b", T::U32)])).offsets.should eq [0, 4]
  end

  it "joins the core types of variant cases" do
    type = T::VariantType.new([T::Case.new("a", T::F32), T::Case.new("b", T::U64), T::Case.new("c", T::STRING)])
    layout(type).flat.should eq [Core::I32, Core::I64, Core::I32]
    layout(T::ResultType.new(T::F32, T::U32)).flat.should eq [Core::I32, Core::I32]
    layout(T::ResultType.new(T::F64, T::F64)).flat.should eq [Core::I32, Core::F64]
  end

  it "rejects types that are too large" do
    expect_raises(Awsm::Error::ValidationError) { layout(T::ListType.new(T::U64, 1_u32 << 27)) }
  end

  it "passes representations to the implementer of a resource" do
    resource = T::ResourceType.new
    compiler = Abi::Layout::Compiler.new(false, ->(type : T::ResourceType) { type == resource })
    compiler.compile(T::BorrowType.new(resource)).form.representation?.should be_true
    compiler.compile(T::BorrowType.new(T::ResourceType.new)).form.borrow?.should be_true
  end

  it "derives core signatures, passing much data in memory" do
    many = T::FuncType.new(Array.new(17) { |i| T::Field.new("a#{i}", T::U32) }, T::STRING)
    signature(many, Abi::Signature::Side::Lift).core_type.should eq Awsm::Types::FuncType.new([Core::I32], [Core::I32])
    signature(many, Abi::Signature::Side::Lower).core_type.should eq Awsm::Types::FuncType.new([Core::I32, Core::I32], [] of Core)
    five = T::FuncType.new(Array.new(5) { |i| T::Field.new("a#{i}", T::F32) }, nil, true)
    signature(five, Abi::Signature::Side::Lift, async: true).core_type.should eq Awsm::Types::FuncType.new([Core::F32] * 5, [] of Core)
    signature(five, Abi::Signature::Side::Lower, async: true).core_type.should eq Awsm::Types::FuncType.new([Core::I32], [Core::I32])
  end
end
