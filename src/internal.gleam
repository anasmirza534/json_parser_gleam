import gleam/bool
import gleam/float
import gleam/int
import gleam/list
import gleam/pair
import gleam/result
import gleam/string

pub type Number {
  IntNumber(Int)
  FloatNumber(Float)
}

pub type JsonValue {
  JsonNull
  JsonBool(Bool)
  JsonNumber(Number)
  JsonString(String)

  JsonArray(List(JsonValue))
  JsonObject(List(#(String, JsonValue)))
}

const allowed_after_parse = ["", ",", "]", "}", ":"]

pub fn parse_literal(
  text: String,
  literal: String,
  value: JsonValue,
) -> Result(#(JsonValue, String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: !string.starts_with(trimmed, literal),
    return: Error("Could not parse " <> literal),
  )

  let extra = trimmed |> string.remove_prefix(literal) |> string.trim()

  let first = case extra |> string.pop_grapheme() {
    Ok(#(char, _)) -> char
    Error(Nil) -> ""
  }

  use <- bool.guard(
    when: !list.contains(allowed_after_parse, first),
    return: Error("Unexpected character after " <> literal),
  )

  value
  |> pair.new(extra)
  |> Ok()
}

pub fn parse_null(text: String) -> Result(#(JsonValue, String), String) {
  text
  |> parse_literal("null", JsonNull)
}

pub fn parse_boolean(text: String) -> Result(#(JsonValue, String), String) {
  parse_literal(text, "true", JsonBool(True))
  |> result.or(parse_literal(text, "false", JsonBool(False)))
  |> result.replace_error("Could not parse boolean")
}

pub fn parse_number(text: String) -> Result(#(JsonValue, String), String) {
  let trimmed = text |> string.trim()

  let #(num_str, rem) =
    [",", "]", "}"]
    |> list.filter_map(fn(delim) {
      string.split_once(trimmed, delim)
      |> result.map(fn(val) {
        val |> pair.map_second(fn(after) { delim <> after })
      })
    })
    |> list.sort(fn(a, b) {
      let al = a |> pair.first() |> string.length()
      let bl = b |> pair.first() |> string.length()

      int.compare(al, bl)
    })
    |> list.first()
    |> result.map(fn(match) {
      #(
        match |> pair.first() |> string.trim(),
        match |> pair.second() |> string.trim(),
      )
    })
    |> result.unwrap(#(trimmed, ""))

  case num_str |> string.contains(".") {
    True ->
      num_str
      |> float.parse()
      |> result.map(fn(value) { value |> FloatNumber() |> JsonNumber() })
      |> result.replace_error("Could not parse float number")

    False ->
      num_str
      |> int.parse()
      |> result.map(fn(value) { value |> IntNumber() |> JsonNumber() })
      |> result.replace_error("Could not parse int number")
  }
  |> result.map(fn(parsed) { #(parsed, rem) })
}

fn scan_string_for_escape_char(
  text: String,
  acc: String,
) -> Result(#(String, String), Nil) {
  use #(char, rest) <- result.try(string.pop_grapheme(text))

  case char {
    "\"" -> Ok(#(acc, rest))

    "\\" -> {
      use #(escaped_char, rest_2) <- result.try(string.pop_grapheme(rest))

      rest_2
      |> scan_string_for_escape_char(acc <> "\\" <> escaped_char)
    }

    _ ->
      rest
      |> scan_string_for_escape_char(acc <> char)
  }
}

pub fn parse_string(text: String) -> Result(#(JsonValue, String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: !string.starts_with(trimmed, "\""),
    return: Error("Could not parse string"),
  )

  trimmed
  |> string.remove_prefix("\"")
  |> scan_string_for_escape_char("")
  |> result.replace_error("Could not parse string, missing string enclosure")
  |> result.try(fn(val) {
    let rem = val |> pair.second() |> string.trim()

    let first = case rem |> string.pop_grapheme() {
      Ok(#(char, _)) -> char
      Error(Nil) -> ""
    }

    use <- bool.guard(
      when: !list.contains(allowed_after_parse, first),
      return: Error("Unexpected character after \" `" <> first <> "`"),
    )

    val
    |> pair.first()
    |> JsonString()
    |> pair.new(rem)
    |> Ok()
  })
}

pub fn from_string(text: String) -> Result(JsonValue, String) {
  text
  |> parse_value()
  |> result.map(pair.first)
}

pub fn parse_value(text: String) -> Result(#(JsonValue, String), String) {
  let text = text |> string.trim()

  case text |> string.pop_grapheme() {
    Ok(#("\"", _rest)) -> text |> parse_string()
    Ok(#("t", _rest)) | Ok(#("f", _rest)) -> text |> parse_boolean()
    Ok(#("n", _rest)) -> text |> parse_null()
    Ok(#("[", _rest)) -> text |> parse_array()
    Ok(#("{", _rest)) -> text |> parse_object()
    Ok(#(_, _)) -> text |> parse_number()
    Error(Nil) -> Error("Unexpected end of input")
  }
}

pub fn to_string(value: JsonValue) -> String {
  case value {
    JsonNull -> "null"
    JsonBool(True) -> "true"
    JsonBool(False) -> "false"
    JsonNumber(IntNumber(num)) -> num |> int.to_string()
    JsonNumber(FloatNumber(num)) -> num |> float.to_string()
    JsonString(str) ->
      "\""
      |> string.append(str)
      |> string.append("\"")
    JsonArray(vals) ->
      "["
      |> string.append(
        vals
        |> list.map(fn(val) { val |> to_string })
        |> string.join(",")
        |> string.append("]"),
      )

    JsonObject(vals) ->
      "{"
      |> string.append(
        vals
        |> list.map(fn(m) {
          let #(key, val) = m

          key
          |> string.append(":")
          |> string.append(val |> to_string)
        })
        |> string.join(",")
        |> string.append("}"),
      )
  }
}

fn parse_array_items(
  text: String,
  allow_close: Bool,
  acc: List(JsonValue),
) -> Result(#(List(JsonValue), String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: allow_close && string.starts_with(trimmed, "]"),
    return: acc
      |> list.reverse()
      |> pair.new(string.remove_prefix(trimmed, "]"))
      |> Ok(),
  )

  use #(value, rest) <- result.try(parse_value(trimmed))
  let rest = rest |> string.trim()

  case string.pop_grapheme(rest) {
    Ok(#(",", after_comma)) ->
      after_comma
      |> parse_array_items(False, [value, ..acc])

    Ok(#("]", after_bracket)) ->
      [value, ..acc]
      |> list.reverse()
      |> pair.new(after_bracket)
      |> Ok()

    _ -> Error("Expected ',' or ']' in array")
  }
}

pub fn parse_array(text: String) -> Result(#(JsonValue, String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: !string.starts_with(trimmed, "["),
    return: Error("Could not parse array"),
  )

  use #(items, rem) <- result.try(
    trimmed
    |> string.remove_prefix("[")
    |> parse_array_items(True, []),
  )

  items
  |> JsonArray()
  |> pair.new(rem)
  |> Ok()
}

fn parse_object_items(
  text: String,
  allow_close: Bool,
  acc: List(#(String, JsonValue)),
) -> Result(#(List(#(String, JsonValue)), String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: allow_close && string.starts_with(trimmed, "}"),
    return: acc
      |> list.reverse()
      |> pair.new(trimmed |> string.remove_prefix("}"))
      |> Ok(),
  )

  use #(k, rest) <- result.try(
    trimmed
    |> parse_string()
    |> result.map(fn(j_str) {
      let assert JsonString(str) = j_str |> pair.first()

      str
      |> pair.new(
        j_str
        |> pair.second()
        |> string.trim(),
      )
    }),
  )

  use rest <- result.try(
    rest
    |> string.pop_grapheme()
    |> result.replace_error("There is no colon found for object")
    |> result.try(fn(val) {
      case val {
        #(":", rest) -> Ok(rest)
        _ -> Error("There is no colon found for object")
      }
    }),
  )

  use #(value, rest) <- result.try(parse_value(rest))
  let rest = string.trim(rest)

  case string.pop_grapheme(rest) {
    Ok(#(",", after_comma)) ->
      after_comma
      |> parse_object_items(False, [#(k, value), ..acc])

    Ok(#("}", after_bracket)) ->
      [k |> pair.new(value), ..acc]
      |> list.reverse()
      |> pair.new(after_bracket)
      |> Ok()

    _ -> Error("Expected ',' or '}' in object")
  }
}

pub fn parse_object(text: String) -> Result(#(JsonValue, String), String) {
  let trimmed = text |> string.trim()

  use <- bool.guard(
    when: !string.starts_with(trimmed, "{"),
    return: Error("Could not parse object"),
  )

  use #(items, rem) <- result.try(
    trimmed
    |> string.remove_prefix("{")
    |> parse_object_items(True, []),
  )

  items
  |> JsonObject()
  |> pair.new(rem)
  |> Ok()
}
