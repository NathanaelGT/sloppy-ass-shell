.pragma library

const cellChars = 200

function quoteName(name) {
  return "\"" + name.replace(/"/g, "\"\"") + "\""
}

function quoteText(text) {
  return "'" + text.replace(/'/g, "''") + "'"
}

function keyColumns(table) {
  if (table.type === "view") {
    return []
  }
  if (!table.withoutRowid) {
    return ["rowid"]
  }
  return table.columns.filter(column => column.pk > 0).sort((a, b) => a.pk - b.pk).map(column => quoteName(column.name))
}

function filterClause(table, filter) {
  if (filter.length === 0) {
    return ""
  }
  const pattern = quoteText("%" + filter.replace(/\\/g, "\\\\").replace(/%/g, "\\%").replace(/_/g, "\\_") + "%")
  const terms = table.columns.filter(column => !/BLOB/i.test(column.type || "")).map(column => "CAST(" + quoteName(column.name) + " AS TEXT) LIKE " + pattern + " ESCAPE '\\'")
  return terms.length > 0 ? "(" + terms.join(" OR ") + ")" : "0"
}

function tuple(items) {
  return "(" + items.join(", ") + ")"
}

function afterClause(sortExpr, keys, after, ascending) {
  const keyOp = ascending ? ">" : "<"
  const keyAfter = tuple(keys) + " " + keyOp + " " + tuple(after.keys)
  if (sortExpr.length === 0) {
    return keyAfter
  }
  if (after.sort === "NULL") {
    return ascending ? "((" + sortExpr + " IS NULL AND " + keyAfter + ") OR " + sortExpr + " IS NOT NULL)" : "(" + sortExpr + " IS NULL AND " + keyAfter + ")"
  }
  const past = sortExpr + " " + keyOp + " " + after.sort + " OR (" + sortExpr + " = " + after.sort + " AND " + keyAfter + ")"
  return ascending ? "(" + past + ")" : "(" + past + " OR " + sortExpr + " IS NULL)"
}

function build(query) {
  const table = query.table
  const keys = keyColumns(table)
  const sortExpr = query.sort >= 0 ? quoteName(table.columns[query.sort].name) : ""
  const ascending = !query.desc
  const direction = ascending ? " ASC" : " DESC"
  const select = []
  table.columns.forEach((column, i) => {
    const name = quoteName(column.name)
    select.push("CASE typeof(" + name + ") WHEN 'blob' THEN length(" + name + ") WHEN 'null' THEN NULL ELSE substr(CAST(" + name + " AS TEXT), 1, " + cellChars + ") END AS v" + i)
    select.push("typeof(" + name + ") AS t" + i)
  })
  if (query.cursor) {
    if (sortExpr.length > 0) {
      select.push("quote(" + sortExpr + ") AS s")
    }
    keys.forEach((key, i) => select.push("quote(" + key + ") AS k" + i))
  }
  if (query.withCount) {
    select.push("count(*) OVER () AS n")
  }
  const where = []
  const filter = filterClause(table, query.filter)
  if (filter.length > 0) {
    where.push(filter)
  }
  if (query.cursor && query.after) {
    where.push(afterClause(sortExpr, keys, query.after, ascending))
  }
  const order = (sortExpr.length > 0 ? [sortExpr] : []).concat(keys).map(term => term + direction)
  let sql = "SELECT " + select.join(", ") + " FROM " + quoteName(table.name)
  if (where.length > 0) {
    sql += " WHERE " + where.join(" AND ")
  }
  if (order.length > 0) {
    sql += " ORDER BY " + order.join(", ")
  }
  sql += " LIMIT " + (query.pageSize + 1)
  if (!query.cursor && query.offset > 0) {
    sql += " OFFSET " + query.offset
  }
  return sql
}
