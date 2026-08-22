import gleam/float
import gleam/int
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
  JsonObject(#(String, JsonValue))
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
      case text |> float.parse() {
        Ok(value) -> Ok(JsonNumber(FloatNumber(value)))
        Error(_) -> Error("Could not parse float number")
      }
    False ->
      case text |> int.parse() {
        Ok(value) -> Ok(JsonNumber(IntNumber(value)))
        Error(_) -> Error("Could not parse int number")
      }
  }
}

pub fn parse_string(text: String) -> Result(JsonValue, String) {
  case text |> string.starts_with("\"") && text |> string.ends_with("\"") {
    True ->
      Ok(JsonString(
        text |> string.remove_prefix("\"") |> string.remove_suffix("\""),
      ))
    False -> Error("Could not parse string")
  }
}
