import gleam/bool
import gleam/float
import gleam/int
import gleam/list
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

pub fn parse_null(text: String) -> Result(JsonValue, String) {
  case text {
    "null" -> Ok(JsonNull)
    _ -> Error("Could not parse null")
  }
}

pub fn parse_boolean(text: String) -> Result(JsonValue, String) {
  case text {
    "true" -> Ok(JsonBool(True))
    "false" -> Ok(JsonBool(False))
    _ -> Error("Could not parse boolean")
  }
}

pub fn parse_number(text: String) -> Result(JsonValue, String) {
  case text |> string.contains(".") {
    True ->
      text
      |> float.parse()
      |> result.map(fn(value) { value |> FloatNumber() |> JsonNumber() })
      |> result.replace_error("Could not parse float number")

    False ->
      text
      |> int.parse()
      |> result.map(fn(value) { value |> IntNumber() |> JsonNumber() })
      |> result.replace_error("Could not parse int number")
  }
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
