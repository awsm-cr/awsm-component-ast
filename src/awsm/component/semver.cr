module Awsm::Component
  # Semantic versions as they occur in interface names.
  module Semver
    # A version split into its precedence-relevant parts.
    record Version, major : UInt64, minor : UInt64, patch : UInt64, pre : Array(String) do
      include Comparable(Version)

      # Semantic version precedence; build metadata does not take part.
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

    # Parses a full `major.minor.patch(-pre)?(+build)?` version.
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

    def self.valid?(text : String) : Bool
      !parse(text).nil?
    end

    # Splits a valid version into its compatibility track and the remainder:
    # `0.2.6` becomes `{"0.2", ".6"}`.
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

    # Whether the text is a compatibility track such as `1`, `0.2` or `0.0.1`.
    def self.canonical?(text : String) : Bool
      return true if text.matches?(/\A([1-9][0-9]*|0\.[1-9][0-9]*|0\.0\.(0|[1-9][0-9]*))\z/)
      return false if text.includes?('+')
      version = parse(text)
      !version.nil? && !version.pre.empty?
    end

    private def self.number(text : String) : UInt64?
      return nil unless numeric?(text) && !(text.size > 1 && text.starts_with?('0'))
      text.to_u64?
    end

    private def self.numeric?(text : String) : Bool
      !text.empty? && text.each_char.all?(&.ascii_number?)
    end

    private def self.identifier?(text : String) : Bool
      !text.empty? && text.each_char.all? { |char| char.ascii_alphanumeric? || char == '-' }
    end
  end
end
