require "./spec_helper"

describe "awsm-component-ast" do
  it "constructs Component AST and component type nodes" do
    comp = Awsm::Component::ComponentAST::Component.new
    comp.core_modules.should be_empty

    rec = Awsm::Component::Binary::RecordType.new([
      Awsm::Component::Binary::RecordField.new("name", Awsm::Component::Binary::PrimitiveType::String),
      Awsm::Component::Binary::RecordField.new("age", Awsm::Component::Binary::PrimitiveType::U32),
    ])
    rec.fields.size.should eq(2)
    rec.fields[0].name.should eq("name")
  end
end
