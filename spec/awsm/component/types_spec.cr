require "../../spec_helper"

private alias T = Awsm::Component::Types

describe Awsm::Component::Types do
  it "compares structurally, except for resources" do
    T::ListType.new(T::U8).should eq(T::ListType.new(T::U8))
    T::ListType.new(T::U8).should_not eq(T::ListType.new(T::U8, 4_u32))
    a, b = T::ResourceType.new("a"), T::ResourceType.new("a")
    T::OwnType.new(a).should eq(T::OwnType.new(a))
    T::OwnType.new(a).should_not eq(T::OwnType.new(b))
    T::OwnType.new(a).should_not eq(T::BorrowType.new(a))
    T::StreamType.new(T::U8).should_not eq(T::FutureType.new(T::U8))
  end

  it "prints types in WIT syntax" do
    record = T::RecordType.new([T::Field.new("a", T::OptionType.new(T::U32)), T::Field.new("b", T::ResultType.new(nil, T::STRING))])
    record.to_s.should eq("record { a: option<u32>, b: result<_, string> }")
    T::VariantType.new([T::Case.new("x", nil), T::Case.new("y", T::BOOL)]).to_s.should eq("variant { x, y(bool) }")
    T::FuncType.build({"m" => T::MapType.new(T::STRING, T::U8)}, T::TupleType.new([T::F32, T::CHAR] of T::ValueType), async: true).to_s.should eq("async func(m: map<string, u8>) -> tuple<f32, char>")
    T::UnionType.new([T::Field.new("n", T::ERROR_CONTEXT)]).to_s.should eq("union { n(error-context) }")
    T::FlagsType.new(["a", "b"]).to_s.should eq("flags { a, b }")
    T::EnumType.new(["a", "b"]).to_s.should eq("enum { a, b }")
  end

  it "bounds the expansion of shared types" do
    expect_raises(Awsm::Error::ValidationError, "type size") do
      type = T::U8.as(T::ValueType)
      40.times { type = T::TupleType.new([type, type]) }
    end
    expect_raises(Awsm::Error::ValidationError, "nesting") do
      type = T::U8.as(T::ValueType)
      200.times { type = T::OptionType.new(type) }
    end
  end

  it "does not count pointers behind streams and futures" do
    T::StreamType.new(T::STRING).traits.should eq(T::Traits::Async)
    T::FutureType.new(T::ResultType.new(nil, T::STRING)).traits.should eq(T::Traits::Async)
    T::TupleType.new([T::StreamType.new(T::STRING), T::STRING]).traits.should eq(T::Traits::Async | T::Traits::Pointer)
  end

  it "substitutes resources and visits them" do
    from, to = T::ResourceType.new("from"), T::ResourceType.new("to")
    type = T::RecordType.new([T::Field.new("a", T::ListType.new(T::OwnType.new(from))), T::Field.new("b", T::StreamType.new(T::BorrowType.new(from)))])
    replaced = type.substitute(T::Substitution.new { |resource| resource == from ? to : resource })
    seen = [] of T::ResourceType
    replaced.each_resource { |resource| seen << resource }
    seen.should eq([to, to])
    replaced.traits.should eq(T::Traits::Own | T::Traits::Borrow | T::Traits::Async | T::Traits::Pointer)
    func = T::FuncType.new([T::Field.new("x", type)], type)
    func.substitute(T::Substitution.new { |resource| resource == from ? to : resource }).should eq(T::FuncType.new([T::Field.new("x", replaced)], replaced))
  end

  it "resolves syntax against an index space" do
    space = TypeSpace.new
    space.values << T::U8
    space.resolve(Awsm::Component::AST::ListDef.new(0_u32)).should eq(T::ListType.new(T::U8))
    space.resolve(Awsm::Component::AST::FuncTypeDef.new([Awsm::Component::AST::Field.new("a", 0_u32)], Awsm::Component::AST::Primitive::Bool)).should eq(T::FuncType.build({"a" => T::U8}, T::BOOL))
  end
end

private class TypeSpace
  include T::Resolver
  getter values = [] of T::ValueType

  def value_type_at(index : UInt32) : T::ValueType
    @values[index]
  end

  def resource_type_at(index : UInt32) : T::ResourceType
    raise Awsm::Error::InvalidTypeIndex.new(index)
  end

  it "keeps other names of a replaced resource apart" do
    file = T::ResourceType.new("file")
    other = file.renamed("other")
    other.alias_of.should be(file)
    type = T::InstanceType.new({
      "file"  => T::TypeEntity.new(file).as(T::Entity),
      "other" => T::TypeEntity.new(other).as(T::Entity),
    }, export_names: {"file" => Awsm::Component::AST::ExternName.new("file", external_id: "x")})
    replacement = T::ResourceType.new("new")
    result = type.substitute(T::Substitution.new(keep_aliases: true) { |resource| resource == file ? replacement : resource })
    result.exports["file"].as(T::TypeEntity).type.should be(replacement)
    renamed = result.exports["other"].as(T::TypeEntity).type.as(T::ResourceType)
    renamed.should eq(replacement)
    renamed.alias_of.should be(replacement)
    result.export_names["file"].external_id.should eq("x")
  end
end
