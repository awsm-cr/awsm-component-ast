module Awsm::Component::Types
  class CoreEntity
    # The type of a function or the payload type of a tag, or nil.
    def func_type : ::Awsm::Types::FuncType?
      case type = @type
      when ::Awsm::AST::Import::FunctionImport then @types.section.func_type(type.type_idx)
      when ::Awsm::AST::Import::TagImport      then @types.section.func_type(type.tag_type.type_idx)
      end
    end

    # The kind of item, named as in the text format.
    def label : String
      case @type
      in ::Awsm::AST::Import::FunctionImport then "func"
      in ::Awsm::AST::Import::TagImport      then "tag"
      in ::Awsm::AST::Import::GlobalImport   then "global"
      in ::Awsm::AST::Import::TableImport    then "table"
      in ::Awsm::AST::Import::MemoryImport   then "memory"
      end
    end

    # Whether threads can use something of this type at the same time.
    def shared? : Bool
      case type = @type
      in ::Awsm::AST::Import::FunctionImport then @types[type.type_idx].shared?
      in ::Awsm::AST::Import::TagImport      then @types[type.tag_type.type_idx].shared?
      in ::Awsm::AST::Import::GlobalImport   then type.global_type.shared?
      in ::Awsm::AST::Import::TableImport    then type.table_type.shared?
      in ::Awsm::AST::Import::MemoryImport   then type.mem_type.shared?
      end
    end

    # Whether something of this type can be used where `other` is expected. The
    # types of both must have been resolved by the same registry.
    def matches?(other : CoreEntity) : Bool
      expected = other.type
      case type = @type
      in ::Awsm::AST::Import::FunctionImport
        expected.is_a?(::Awsm::AST::Import::FunctionImport) && @types[type.type_idx].subtype_of?(other.types[expected.type_idx])
      in ::Awsm::AST::Import::TagImport
        expected.is_a?(::Awsm::AST::Import::TagImport) && @types.matches?(type.tag_type, expected.tag_type, other.types)
      in ::Awsm::AST::Import::GlobalImport
        expected.is_a?(::Awsm::AST::Import::GlobalImport) && @types.matches?(type.global_type, expected.global_type, other.types)
      in ::Awsm::AST::Import::TableImport
        expected.is_a?(::Awsm::AST::Import::TableImport) && @types.matches?(type.table_type, expected.table_type, other.types)
      in ::Awsm::AST::Import::MemoryImport
        expected.is_a?(::Awsm::AST::Import::MemoryImport) && @types.matches?(type.mem_type, expected.mem_type, other.types)
      end
    end

    # The same type, resolved again by another registry.
    def with_types(types : ::Awsm::Types::ResolvedTypes) : CoreEntity
      CoreEntity.new(@type, types)
    end
  end
end
