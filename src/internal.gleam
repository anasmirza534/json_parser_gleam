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
    when: !list.contains(["", ",", "]", "}"], first),
    return: Error("Unexpected character after " <> literal),
  )

  Ok(#(value, extra))
}

pub fn parse_null(text: String) -> Result(#(JsonValue, String), String) {
  parse_literal(text, "null", JsonNull)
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
      int.compare(string.length(a.0), string.length(b.0))
    })
    |> list.first()
    |> result.map(fn(match) { #(string.trim(match.0), string.trim(match.1)) })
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

pub fn parse_string(text: String) -> Result(JsonValue, String) {
  use <- bool.guard(
    when: !string.starts_with(text, "\"") || !string.ends_with(text, "\""),
    return: Error("Could not parse string"),
  )

  text
  |> string.remove_prefix("\"")
  |> string.remove_suffix("\"")
  |> JsonString()
  |> Ok()
}

pub fn from_string(text: String) -> Result(JsonValue, String) {
  let text = text |> string.trim()

  case text |> string.pop_grapheme() {
    Ok(#("\"", _rest)) -> parse_string(text)
    Ok(#("t", _rest)) | Ok(#("f", _rest)) ->
      text |> parse_boolean() |> result.map(pair.first)
    Ok(#("n", _rest)) -> text |> parse_null() |> result.map(pair.first)
    Ok(#("[", _rest)) -> parse_array(text)
    Ok(#("{", _rest)) -> parse_object(text)
    Ok(#(_, _)) -> text |> parse_number() |> result.map(pair.first)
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

pub fn parse_array(text: String) -> Result(JsonValue, String) {
  use <- bool.guard(
    when: !string.starts_with(text, "[") || !string.ends_with(text, "]"),
    return: Error("Could not parse array"),
  )

  text
  |> string.remove_prefix("[")
  |> string.remove_suffix("]")
  |> string.split(",")
  |> list.map(fn(s) { s |> string.trim() })
  |> list.drop_while(fn(s) { s |> string.length() == 0 })
  |> list.map(fn(s) { s |> from_string() })
  |> result.all()
  |> result.map(fn(r) { r |> JsonArray() })
}

pub fn parse_object(text: String) -> Result(JsonValue, String) {
  use <- bool.guard(
    when: !string.starts_with(text, "{") || !string.ends_with(text, "}"),
    return: Error("Could not parse object"),
  )

  text
  |> string.remove_prefix("{")
  |> string.remove_suffix("}")
  |> string.split(",")
  |> list.map(fn(s) { s |> string.trim() })
  |> list.drop_while(fn(s) { s |> string.length() == 0 })
  |> list.map(fn(s) {
    case s |> string.split(":") |> list.map(fn(kv) { kv |> string.trim() }) {
      [k_str, v_str] -> {
        use k <- result.try(
          k_str
          |> parse_string()
          |> result.map(fn(j_str) {
            let assert JsonString(str) = j_str
            str
          }),
        )

        use v <- result.try(v_str |> from_string())

        Ok(#(k, v))
      }

      _ -> Error("Could not split object attribute")
    }
  })
  |> result.all()
  |> result.map(fn(r) { r |> JsonObject() })
}
