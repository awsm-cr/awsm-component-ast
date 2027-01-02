module Awsm::Component::AST
  # A list, tuple, record or map literal. Map entries are pairs.
  record LiteralList, items : Array(Literal)

  # A variant, union, enum, option or result literal: the case index, and the
  # payload if that case has one.
  class LiteralCase
    # Zero-based index of the selected case.
    getter index : UInt32

    # Optional payload value carried by the case.
    getter payload : Literal?

    # Creates a case literal for *index* with an optional *payload*.
    def initialize(@index : UInt32, @payload : Literal? = nil)
    end

    def_equals_and_hash @index, @payload
  end

  # A flags literal: a bit for each label that is set.
  record LiteralFlags, bits : UInt32

  # A decoded component value constant.
  alias Literal = Bool | Int8 | UInt8 | Int16 | UInt16 | Int32 | UInt32 | Int64 | UInt64 | Float32 | Float64 | Char |
                  String | LiteralList | LiteralCase | LiteralFlags
end
