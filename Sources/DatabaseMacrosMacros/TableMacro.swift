import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct TableMacro: ExtensionMacro {
  public static func expansion(
    of node: AttributeSyntax,
    attachedTo declaration: some DeclGroupSyntax,
    providingExtensionsOf type: some TypeSyntaxProtocol,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [ExtensionDeclSyntax] {
    guard let declaration = declaration.as(StructDeclSyntax.self) else {
      return []
    }

    let columnVars = declaration.memberBlock.members.compactMap { member in
      if let variable = member.decl.as(VariableDeclSyntax.self),
         variable.isValidColumnVar
      {
        variable
      } else {
        nil
      }
    }

    var columns = [String]()
    var selections = [String]()
    var columnNameLiterals = [String]()
    var decodes = [String]()
    var encodes = [String]()

    for (idx, variable) in columnVars.enumerated() {
      guard let pattern = variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self) else {
        return []
      }

      let varName = pattern.identifier.trimmedDescription
      let columnName = variable.columnNameOverride() ?? varName

      columns.append(#"static let \#(varName) = Column("\#(columnName)")"#)
      selections.append(#"Columns.\#(varName)"#)
      columnNameLiterals.append(#""\#(columnName)""#)
      // `row[idx]` is `try!` inside GRDB, so decoding failures would trap rather
      // than surface as a `RowDecodingError`. `decode(atIndex:)` is the same code
      // path, and still resolves to the fast `StatementColumnConvertible` overload.
      decodes.append(#"self.\#(varName) = try row.decode(atIndex: \#(idx))"#)
      // Subscripting by name skips the lazy-global access and `String` retain that
      // `container[Columns.x]` pays per column, per record.
      encodes.append(#"container["\#(columnName)"] = \#(varName)"#)
    }

    // Positional decoding is only correct when the row is the record's own
    // selection, in order. Compiled out of release builds.
    var initBody = [String]()
    if !columnNameLiterals.isEmpty {
      let message = """
      Row does not match \(type.trimmedDescription).databaseSelection, \
      so positional decoding would assign the wrong values.
      """
      initBody.append(
        #"""
        assert(row.columnNames.elementsEqual([\#(columnNameLiterals.joined(separator: ", "))]) {
              $0.lowercased() == $1.lowercased()
            }, "\#(message)")
        """#
      )
    }
    initBody.append(contentsOf: decodes)

    var members = [String]()

    if let tableName = node.firstStringLiteralArgument {
      members.append(#"static let databaseTableName = "\#(tableName)""#)
    }

    members.append(
      """
      enum Columns {
          \(columns.joined(separator: "\n    "))
        }
      """
    )

    // `static let` instead of a computed `static var`: GRDB re-evaluates
    // `databaseSelection` on every request build, and each evaluation allocates the
    // array plus one existential box per column. `SQLSelectable` is not `Sendable`,
    // hence `nonisolated(unsafe)` — the contents are immutable value types.
    members.append(
      """
      nonisolated(unsafe) static let databaseSelection: [any SQLSelectable] = [\(selections.joined(separator: ", "))]
      """
    )

    members.append(
      """
      init(row: Row) throws {
          \(initBody.joined(separator: "\n    "))
        }
      """
    )

    members.append(
      """
      func encode(to container: inout PersistenceContainer) throws {
          \(encodes.joined(separator: "\n    "))
        }
      """
    )

    let decl: DeclSyntax = """
    extension \(type) {
      \(raw: members.joined(separator: "\n\n  "))
    }
    """

    let ext = decl.cast(ExtensionDeclSyntax.self)
    return [ext]
  }
}
