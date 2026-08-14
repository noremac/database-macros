import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct DatabaseMacrosPlugin: CompilerPlugin {
  let providingMacros: [Macro.Type] = [
    ColumnMacro.self,
    TableMacro.self,
  ]
}
