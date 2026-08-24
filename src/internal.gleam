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

const allowed_after_parse = ["", ",", "]", "}"]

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

      scan_string_for_escape_char(rest_2, acc <> "\\" <> escaped_char)
    }
    _ -> scan_string_for_escape_char(rest, acc <> char)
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
      return: Error("Unexpected character after \""),
    )

    #(val |> pair.first() |> JsonString(), rem) |> Ok()
  })
}

pub fn from_string(text: String) -> Result(JsonValue, String) {
  let text = text |> string.trim()

  case text |> string.pop_grapheme() {
    Ok(#("\"", _rest)) -> text |> parse_string() |> result.map(pair.first)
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
  |> list.map(string.trim)
  |> list.drop_while(fn(s) { string.length(s) == 0 })
  |> list.map(from_string)
  |> result.all()
  |> result.map(JsonArray)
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
  |> list.map(string.trim)
  |> list.drop_while(fn(s) { string.length(s) == 0 })
  |> list.map(fn(s) {
    case
      s
      |> string.split(":")
      |> list.map(string.trim)
    {
      [k_str, v_str] -> {
        use k <- result.try(
          k_str
          |> parse_string()
          |> result.map(fn(j_str) {
            let assert JsonString(str) = j_str |> pair.first()
            str
          }),
        )

        use v <- result.try(from_string(v_str))

        Ok(#(k, v))
      }

      _ -> Error("Could not split object attribute")
    }
  })
  |> result.all()
  |> result.map(JsonObject)
}
