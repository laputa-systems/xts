##! Validate the noLib interface environment before using primitive relations.
use src.core.model

const required = ["Array", "Boolean", "Function", "IArguments", "Number", "Object", "RegExp", "String"]

pure array_members(members: model.TypeMembers, parameter: Str) -> Bool {
  var indexed = false
  var names = []
  let number = model.TypeRef(name: "number", argument: "")
  for member in members {
    if let .RequiredProperty(property) = member {
      return false when property.name in names or property.target != number
      names += [property.name]
    } else if let .IndexMember(index) = member {
      return false when indexed or index.key != number
      return false unless index.targets == [model.TypeRef(name: parameter, argument: "")]
      indexed = true
    } else {
      return false
    }
  }
  true
}

## Only empty global interfaces, single inheritance and numeric array members
## can be admitted without general declaration merging or member lookup.
export pure supported(roots: List[model.Parsed], entry: model.Parsed) -> Bool {
  var parents: Map[Str] = {}
  for root in roots {
    for stmt in root.statements {
      return false when stmt.name in parents
      var base = ""
      if let .AmbientInterface(shape) = stmt.kind {
        return false when stmt.name == "Array" or shape.exported or ! shape.members.is_empty() or shape.bases.len() > 1
        if ! shape.bases.is_empty() {
          let parent = shape.bases[0]
          return false when parent.argument != "" or parent.name == "Array"
          base = parent.name
        }
      } else if let .GenericInterface(shape) = stmt.kind {
        return false when stmt.name != "Array" or shape.exported or shape.variance != .Unspecified or shape.base != null
        return false unless array_members(shape.properties, stmt.annotation)
      } else {
        return false
      }
      parents[stmt.name] = base
    }
  }
  for name in required {
    return false unless name in parents
  }
  for name in parents.keys() {
    var current = name
    var depth = 0
    while current != "" {
      return false when depth >= parents.len()
      guard let next = parents.get(current) else { return false }
      current = next
      depth += 1
    }
  }
  for stmt in entry.statements {
    return false when stmt.name in parents
  }
  true
}
