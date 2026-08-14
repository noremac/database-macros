@attached(
  extension,
  names:
  named(Columns),
  named(databaseTableName),
  named(databaseSelection),
  named(init(row:)),
  named(encode(to:))
)
public macro Table(_ tableName: String = "") = #externalMacro(
  module: "DatabaseMacrosMacros",
  type: "TableMacro"
)

@attached(peer)
public macro Column(_ name: String = "") = #externalMacro(
  module: "DatabaseMacrosMacros",
  type: "ColumnMacro"
)
