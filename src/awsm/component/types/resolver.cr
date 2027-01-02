module Awsm::Component::Types
  # Resolves type references of the syntax tree against a type index space.
  #
  # Includers provide `#value_type_at` and `#resource_type_at`, which must raise
  # an `Awsm::Error::Base` for an index that is out of range or of another kind.
  module Resolver
    # Returns the resolved `ValueType` at *index* in the type index space.
    # Raises `Awsm::Error::Base` if *index* is out of range or not a value type.
    abstract def value_type_at(index : UInt32) : ValueType

    # Returns the resolved `ResourceType` at *index* in the type index space.
    # Raises `Awsm::Error::Base` if *index* is out of range or not a resource type.
    abstract def resource_type_at(index : UInt32) : ResourceType

    # Resolves a value type reference.
    def resolve(type : AST::ValType) : ValueType
      type.is_a?(AST::Primitive) ? Types.primitive(type) : value_type_at(type)
    end

    # :ditto:
    def resolve(type : Nil) : Nil
    end

    # Resolves the definition of a value type.
    def resolve(definition : AST::DefinedValType) : ValueType
      case definition
      in AST::Primitive  then Types.primitive(definition)
      in AST::RecordDef  then RecordType.new(resolve(definition.fields))
      in AST::VariantDef then VariantType.new(definition.cases.map { |item| Case.new(item.name, resolve(item.type)) })
      in AST::ListDef    then ListType.new(resolve(definition.element), definition.length)
      in AST::TupleDef   then TupleType.new(definition.types.map { |type| resolve(type).as(ValueType) })
      in AST::FlagsDef   then FlagsType.new(definition.labels)
      in AST::EnumDef    then EnumType.new(definition.labels)
      in AST::OptionDef  then OptionType.new(resolve(definition.type))
      in AST::ResultDef  then ResultType.new(resolve(definition.ok), resolve(definition.error))
      in AST::OwnDef     then OwnType.new(resource_type_at(definition.resource))
      in AST::BorrowDef  then BorrowType.new(resource_type_at(definition.resource))
      in AST::StreamDef  then StreamType.new(resolve(definition.element))
      in AST::FutureDef  then FutureType.new(resolve(definition.element))
      in AST::MapDef     then MapType.new(resolve(definition.key), resolve(definition.value))
      in AST::UnionDef   then UnionType.new(resolve(definition.cases))
      end
    end

    # Resolves a function type.
    def resolve(definition : AST::FuncTypeDef) : FuncType
      FuncType.new(resolve(definition.params), resolve(definition.result), definition.async)
    end

    # Resolves an array of AST *fields* into resolved `Field` values.
    private def resolve(fields : Array(AST::Field)) : Array(Field)
      fields.map { |field| Field.new(field.name, resolve(field.type)) }
    end
  end
end
