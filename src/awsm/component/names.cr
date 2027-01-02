module Awsm::Component
  # Names of component imports and exports.
  #
  # ```
  # name = Awsm::Component::Names.parse("wasi:http/types@0.2.1").as(Awsm::Component::Names::InterfaceName)
  # name.version # => "0.2.1"
  # name.key     # => "wasi:http/types@0.2"
  # ```
  module Names
    # Returns whether *name* is a valid kebab-case `label`.
    def self.label?(name : String) : Bool
      return false unless name.ascii_only? && !name.empty? && name.byte_at(0).unsafe_chr.ascii_letter?
      name.split('-').all? { |fragment| fragment?(fragment) }
    end

    # Returns whether *text* is a valid single-case alphanumeric kebab-case fragment.
    private def self.fragment?(text : String) : Bool
      return false if text.empty?
      lower = upper = false
      text.each_char do |char|
        case char
        when 'a'..'z' then lower = true
        when 'A'..'Z' then upper = true
        when '0'..'9'
        else return false
        end
      end
      !(lower && upper)
    end

    # Lowercase kebab-case, as used by namespaces and packages.
    private def self.words?(text : String) : Bool
      label?(text) && text.each_char.none?(&.ascii_uppercase?)
    end

    # A plain name: `label`, `[constructor]r`, `[method]r.f`, `[static]r.f` and
    # their `[get]`/`[set]` forms.
    record PlainName, text : String, kind : Kind, accessor : Accessor, resource : String?, label : String? do
      # What kind of function a name declares.
      enum Kind
        Function
        Constructor
        Method
        Static
      end

      # Whether the function gets or sets a property.
      enum Accessor
        None
        Get
        Set
      end

      # Whether the name says anything about what it names.
      def annotated? : Bool
        !(kind.function? && accessor.none?)
      end

      # Form under which names must be unique within their scope.
      def canonical : String
        resource = @resource.try(&.delete('-').downcase)
        label = @label.try(&.delete('-').downcase)
        case
        when kind.constructor? then "[constructor]#{resource}"
        when resource == label then resource || ""
        else
          name = resource ? "#{resource}.#{label}" : label || ""
          accessor.set? ? "[set]#{name}" : name
        end
      end
    end

    # An interface name: `namespace:package/interface@version`.
    record InterfaceName, text : String, path : String, version : String? do
      # Form under which names must be unique within their scope.
      def canonical : String
        text.delete('-').downcase
      end

      # The name with its version reduced to its compatibility track, equal for
      # all semver-compatible versions of an interface.
      def key : String
        version = @version
        return path unless version
        return text if Semver.canonical?(version)
        "#{path}@#{Semver.split(version)[0]}"
      end
    end

    # A parsed component import or export name.
    alias Name = PlainName | InterfaceName

    # Parses an import or export name from *text*, returning `nil` when it is malformed.
    #
    # ```
    # Awsm::Component::Names.parse("[method]file.read").as(Awsm::Component::Names::PlainName).resource     # => "file"
    # Awsm::Component::Names.parse("wasi:io/streams@0.2.0").as(Awsm::Component::Names::InterfaceName).path # => "wasi:io/streams"
    # ```
    def self.parse(text : String) : Name?
      return nil unless text.ascii_only?
      return parse_interface(text) if text.includes?(':')
      parse_plain(text)
    end

    # Parses a non-interface name (plain label or `[constructor]`/`[method]`/`[static]`
    # with optional `[get]`/`[set]` accessor) from *text*.
    private def self.parse_plain(text : String) : PlainName?
      rest = text
      kind = PlainName::Kind::Function
      { {"[constructor]", PlainName::Kind::Constructor}, {"[method]", PlainName::Kind::Method}, {"[static]", PlainName::Kind::Static} }.each do |prefix, value|
        next unless rest.starts_with?(prefix)
        kind = value
        rest = rest.lchop(prefix)
        break
      end
      if kind.constructor?
        return label?(rest) ? PlainName.new(text, kind, :none, rest, nil) : nil
      end
      accessor = PlainName::Accessor::None
      { {"[get]", PlainName::Accessor::Get}, {"[set]", PlainName::Accessor::Set} }.each do |prefix, value|
        next unless rest.starts_with?(prefix)
        accessor = value
        rest = rest.lchop(prefix)
        break
      end
      return label?(rest) ? PlainName.new(text, kind, accessor, nil, rest) : nil if kind.function?
      resource, dot, label = rest.partition('.')
      return nil if dot.empty? || !label?(resource) || !label?(label)
      PlainName.new(text, kind, accessor, resource, label)
    end

    # Parses a `namespace:package/interface(@version)?` name from *text*.
    private def self.parse_interface(text : String) : InterfaceName?
      path, at, version = text.partition('@')
      return nil if !at.empty? && !(Semver.valid?(version) || Semver.canonical?(version))
      package, slash, projection = path.partition('/')
      return nil if slash.empty?
      namespaces = package.split(':')
      return nil if namespaces.size != 2 || !namespaces.all? { |part| words?(part) }
      return nil unless label?(projection)
      InterfaceName.new(text, path, at.empty? ? nil : version)
    end

    # Finds the value in *definitions* for the newest semver-compatible version
    # of the interface *name*, or returns `nil` if none matches.
    #
    # ```
    # defs = {"wasi:io/poll@0.2.0" => :old, "wasi:io/poll@0.2.3" => :new}
    # Awsm::Component::Names.find_compatible(defs, "wasi:io/poll@0.2.1") # => :new
    # ```
    def self.find_compatible(definitions : Hash(String, T), name : String) : T? forall T
      wanted = parse(name).as?(InterfaceName)
      return nil unless wanted && wanted.version
      best = nil
      best_version = nil
      path = wanted.path
      definitions.each do |candidate_name, definition|
        # Most names are of something else. Parsing them all would take much longer.
        next unless candidate_name.byte_at?(path.bytesize) == '@'.ord && candidate_name.starts_with?(path)
        candidate = parse(candidate_name).as?(InterfaceName)
        next unless candidate && candidate.version && candidate.key == wanted.key
        version = candidate.version.try { |text| Semver.parse(text) }
        next if best && version && (current = best_version) && version <= current
        best = definition
        best_version = version
      end
      best
    end
  end
end
