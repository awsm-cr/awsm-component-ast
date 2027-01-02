module Awsm::Component
  # Semantic versions as they occur in interface names.
  #
  # ```
  # v = Awsm::Component::Semver.parse("0.2.6").not_nil!
  # v.minor                                # => 2_u64
  # Awsm::Component::Semver.split("0.2.6") # => {"0.2", ".6"}
  # ```
  module Semver
    # A version split into its precedence-relevant parts.
    record Version, major : UInt64, minor : UInt64, patch : UInt64, pre : Array(String) do
      include Comparable(Version)

      # Compares this version with *other* using semantic version precedence;
      # build metadata does not take part.
      def <=>(other : Version) : Int32
        order = {major, minor, patch} <=> {other.major, other.minor, other.patch}
        return order unless order == 0
        return pre.empty? ? (other.pre.empty? ? 0 : 1) : -1 if pre.empty? || other.pre.empty?
        pre.zip?(other.pre) do |left, right|
          return 1 unless right
          order = compare_identifiers(left, right)
          return order unless order == 0
        end
        pre.size <=> other.pre.size
      end

      # Compares two pre-release identifiers *left* and *right* according to
      # SemVer precedence rules (numeric identifiers compare numerically and
      # sort before non-numeric identifiers).

      private def compare_identifiers(left : String, right : String) : Int32
        numeric = {left, right}.map(&.each_char.all?(&.ascii_number?))
        case numeric
        when {true, true}  then {left.size, left} <=> {right.size, right}
        when {true, false} then -1
        when {false, true} then 1
        else                    left <=> right
        end
      end
    end

    # Parses a full `major.minor.patch(-pre)?(+build)?` version from *text*,
    # returning `nil` if invalid.
    def self.parse(text : String) : Version?
      core, plus, build = text.partition('+')
      return nil if !plus.empty? && !build.split('.').all? { |part| identifier?(part) }
      core, dash, pre = core.partition('-')
      pre_parts = dash.empty? ? [] of String : pre.split('.')
      return nil unless pre_parts.all? { |part| identifier?(part) && !(numeric?(part) && part.size > 1 && part.starts_with?('0')) }
      numbers = core.split('.')
      return nil unless numbers.size == 3
      major, minor, patch = numbers.map { |part| number(part) }
      return nil unless major && minor && patch
      Version.new(major, minor, patch, pre_parts)
    end

    # Returns whether *text* is a valid semantic version string.
    def self.valid?(text : String) : Bool
      !parse(text).nil?
    end

    # Splits a valid version *text* into its compatibility track and the
    # remainder: `"0.2.6"` becomes `{"0.2", ".6"}`.
    def self.split(text : String) : {String, String}
      version = parse(text)
      return {text, ""} unless version
      core = text.partition('+')[0]
      track = case
              when !version.pre.empty? then core
              when version.major > 0   then version.major.to_s
              when version.minor > 0   then "0.#{version.minor}"
              else                          core
              end
      {track, text.lchop(track)}
    end

    # Returns whether *text* is a compatibility track such as `"1"`, `"0.2"`,
    # `"0.0.1"`, or a pre-release version without build metadata.
    def self.canonical?(text : String) : Bool
      return true if text.matches?(/\A([1-9][0-9]*|0\.[1-9][0-9]*|0\.0\.(0|[1-9][0-9]*))\z/)
      return false if text.includes?('+')
      version = parse(text)
      !version.nil? && !version.pre.empty?
    end

    # Parses a non-negative integer version component from *text* without
    # leading zeros, or returns `nil`.
    private def self.number(text : String) : UInt64?
      return nil unless numeric?(text) && !(text.size > 1 && text.starts_with?('0'))
      text.to_u64?
    end

    # Returns whether *text* is a non-empty sequence of ASCII digits.
    private def self.numeric?(text : String) : Bool
      !text.empty? && text.each_char.all?(&.ascii_number?)
    end

    # Returns whether *text* is a non-empty SemVer identifier (ASCII
    # alphanumerics and hyphens).
    private def self.identifier?(text : String) : Bool
      !text.empty? && text.each_char.all? { |char| char.ascii_alphanumeric? || char == '-' }
    end
  end
end
