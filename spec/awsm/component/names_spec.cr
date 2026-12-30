require "../../spec_helper"

private alias Names = Awsm::Component::Names

private def canonical(text)
  Names.parse(text).not_nil!.canonical
end

describe Awsm::Component::Names do
  it "accepts labels" do
    %w(a a-b-c a1-2-3 A A-B-C A1-2-3 a11-w0rds A11-4CR0NYMS m1x3d-4CR0NYMS get-JSON).each { |label| Names.label?(label).should be_true, label }
    ["", "-", "1-2", "a--b", "a-", "-a", "aB", "a_b", "é", "a b"].each { |label| Names.label?(label).should be_false, label }
  end

  it "parses plain names" do
    %w([constructor]blob [method]blob.read [static]blob.merge [get]a [method][get]blob.position [static][set]blob.max-size).each do |name|
      Names.parse(name).should be_a(Names::PlainName), name
    end
    %w([constructor][method]blob [method]blob [constructor]blob.with-bytes [get][method]blob.position [foo]a a.b).each do |name|
      Names.parse(name).should be_nil, name
    end
    name = Names.parse("[method][get]blob.position").as(Names::PlainName)
    {name.kind.method?, name.accessor.get?, name.resource, name.label}.should eq({true, true, "blob", "position"})
  end

  it "parses interface names" do
    %w(a:b/c wasi:http/types@0.2.1 wasi:http/types@0.2 a:b/c@1 a:b/c@1.0.0-rc.1).each { |name| Names.parse(name).should be_a(Names::InterfaceName), name }
    %w(a:b a:b/ :b/c a:/c a:B/c a:b/c@ a:b/c@01.0.0 a:b/c@1.2 a:b/c/d a:b:c/d).each { |name| Names.parse(name).should be_nil, name }
  end

  it "canonicalizes for strong uniqueness" do
    canonical("[method]FOO.bar-baz").should eq("foo.barbaz")
    canonical("[constructor]R").should eq("[constructor]r")
    canonical("[method]foo.foo").should eq(canonical("foo"))
    canonical("[static]foo.bar").should eq(canonical("[method]foo.BAR"))
    canonical("[set]foo").should_not eq(canonical("foo"))
    canonical("[get]foo").should eq(canonical("foo"))
  end

  it "maps compatible interface versions to one key" do
    key = ->(name : String) { Names.parse(name).as(Names::InterfaceName).key }
    key.call("a:b/c@0.2.1").should eq(key.call("a:b/c@0.2.9"))
    key.call("a:b/c@0.2").should eq(key.call("a:b/c@0.2.9"))
    key.call("a:b/c@1.4.0").should eq("a:b/c@1")
    key.call("a:b/c@0.0.1").should_not eq(key.call("a:b/c@0.0.2"))
    key.call("a:b/c@0.3.0-rc.1").should eq("a:b/c@0.3.0-rc.1")
    key.call("a:b/c").should eq("a:b/c")
  end

  it "finds the newest compatible version" do
    names = %w(a:b/c@0.2.1 a:b/c@0.2.9 a:b/c@0.2.3 a:b/c@0.3.0 a:b/cd@0.2.10 a:b/c a:b/c@x x:b/c@0.2.11 plain a)
    definitions = names.to_h { |name| {name, name} }
    find = ->(name : String) { Names.find_compatible(definitions, name) }
    find.call("a:b/c@0.2.0").should eq("a:b/c@0.2.9")
    find.call("a:b/c@0.2.12").should eq("a:b/c@0.2.9")
    find.call("a:b/c@0.2").should eq("a:b/c@0.2.9")
    find.call("a:b/c@0.3.4").should eq("a:b/c@0.3.0")
    find.call("a:b/cd@0.2.0").should eq("a:b/cd@0.2.10")
    find.call("a:b/c@0.4.0").should be_nil
    find.call("a:b/c").should be_nil
    find.call("plain").should be_nil
  end
end

describe Awsm::Component::Semver do
  it "splits versions" do
    { {"1.2.3", "1", ".2.3"}, {"0.2.6+sha.1", "0.2", ".6+sha.1"}, {"0.0.1+s", "0.0.1", "+s"}, {"0.0.1-alpha+s", "0.0.1-alpha", "+s"} }.each do |text, track, rest|
      Awsm::Component::Semver.split(text).should eq({track, rest})
    end
  end

  it "orders versions by precedence" do
    ordered = %w(1.0.0-alpha 1.0.0-alpha.1 1.0.0-beta.2 1.0.0-beta.11 1.0.0-rc.1 1.0.0 1.0.1 1.10.0)
    parsed = ordered.map { |text| Awsm::Component::Semver.parse(text).not_nil! }
    parsed.reverse.sort.should eq(parsed)
  end

  it "rejects malformed versions" do
    ["", "1", "1.2", "1.2.3.4", "01.2.3", "1.2.3-", "1.2.3-01", "1.2.3+", "1.2.x"].each { |text| Awsm::Component::Semver.valid?(text).should be_false, text }
  end
end
