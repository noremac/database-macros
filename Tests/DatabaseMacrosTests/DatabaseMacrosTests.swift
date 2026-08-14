import MacroTesting
import Testing

#if canImport(DatabaseMacrosMacros)
import DatabaseMacrosMacros

@Suite(.macros([TableMacro.self]), .snapshots(record: .failed))
struct DatabaseMacrosTests {
  @Test
  func basic() {
    assertMacro {
      """
      @Table
      struct MyType {
        var x: Int
      }
      """
    } expansion: {
      """
      struct MyType {
        var x: Int
      }

      extension MyType {
        enum Columns {
          static let x = Column("x")
        }

        nonisolated(unsafe) static let databaseSelection: [any SQLSelectable] = [Columns.x]

        init(row: Row) throws {
          assert(row.columnNames.elementsEqual(["x"]) {
            $0.lowercased() == $1.lowercased()
          }, "Row does not match MyType.databaseSelection, so positional decoding would assign the wrong values.")
          self.x = try row.decode(atIndex: 0)
        }

        func encode(to container: inout PersistenceContainer) throws {
          container["x"] = x
        }
      }
      """
    }
  }

  @Test
  func `column name override`() {
    assertMacro {
      """
      @Table
      struct MyType {
        @Column("other")
        var x: Int
      }
      """
    } expansion: {
      """
      struct MyType {
        @Column("other")
        var x: Int
      }

      extension MyType {
        enum Columns {
          static let x = Column("other")
        }

        nonisolated(unsafe) static let databaseSelection: [any SQLSelectable] = [Columns.x]

        init(row: Row) throws {
          assert(row.columnNames.elementsEqual(["other"]) {
            $0.lowercased() == $1.lowercased()
          }, "Row does not match MyType.databaseSelection, so positional decoding would assign the wrong values.")
          self.x = try row.decode(atIndex: 0)
        }

        func encode(to container: inout PersistenceContainer) throws {
          container["other"] = x
        }
      }
      """
    }
  }

  @Test
  func `table name`() {
    assertMacro {
      """
      @Table("my_table")
      struct MyType {
        var x: Int
        var y: String
      }
      """
    } expansion: {
      """
      struct MyType {
        var x: Int
        var y: String
      }

      extension MyType {
        static let databaseTableName = "my_table"

        enum Columns {
          static let x = Column("x")
          static let y = Column("y")
        }

        nonisolated(unsafe) static let databaseSelection: [any SQLSelectable] = [Columns.x, Columns.y]

        init(row: Row) throws {
          assert(row.columnNames.elementsEqual(["x", "y"]) {
            $0.lowercased() == $1.lowercased()
          }, "Row does not match MyType.databaseSelection, so positional decoding would assign the wrong values.")
          self.x = try row.decode(atIndex: 0)
          self.y = try row.decode(atIndex: 1)
        }

        func encode(to container: inout PersistenceContainer) throws {
          container["x"] = x
          container["y"] = y
        }
      }
      """
    }
  }

  @Test
  func `computed and static members are not columns`() {
    assertMacro {
      """
      @Table
      struct MyType {
        var x: Int
        static let shared = MyType(x: 0)
        var doubled: Int { x * 2 }
        var described: String {
          get { "\\(x)" }
          set { x = Int(newValue) ?? 0 }
        }
      }
      """
    } expansion: {
      """
      struct MyType {
        var x: Int
        static let shared = MyType(x: 0)
        var doubled: Int { x * 2 }
        var described: String {
          get { "\\(x)" }
          set { x = Int(newValue) ?? 0 }
        }
      }

      extension MyType {
        enum Columns {
          static let x = Column("x")
        }

        nonisolated(unsafe) static let databaseSelection: [any SQLSelectable] = [Columns.x]

        init(row: Row) throws {
          assert(row.columnNames.elementsEqual(["x"]) {
            $0.lowercased() == $1.lowercased()
          }, "Row does not match MyType.databaseSelection, so positional decoding would assign the wrong values.")
          self.x = try row.decode(atIndex: 0)
        }

        func encode(to container: inout PersistenceContainer) throws {
          container["x"] = x
        }
      }
      """
    }
  }
}
#endif
