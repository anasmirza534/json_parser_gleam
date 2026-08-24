import gleam/list
import gleam/result
import gleeunit
import internal.{
  FloatNumber, IntNumber, JsonArray, JsonBool, JsonNull, JsonNumber, JsonObject,
  JsonString, parse_array, parse_boolean, parse_null, parse_number, parse_object,
  parse_string,
}

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn parse_null_test() {
  let assert Ok(#(JsonNull, "")) = parse_null("null")

  assert parse_null("hello, world!") |> result.is_error()

  assert parse_null("nullify") |> result.is_error()

  let assert Ok(#(JsonNull, ",")) = parse_null("null,")

  let assert Ok(#(JsonNull, "]")) = parse_null("null]")

  let assert Ok(#(JsonNull, "}")) = parse_null("null}")

  let assert Ok(#(JsonNull, ", true")) = parse_null("null, true")
}

pub fn parse_boolean_test() {
  let assert Ok(#(JsonBool(True), "")) = parse_boolean("true")

  let assert Ok(#(JsonBool(False), "")) = parse_boolean("false")

  assert parse_boolean("falsee") |> result.is_error()

  let assert Ok(#(JsonBool(False), ",")) = parse_boolean("false, ")

  let assert Ok(#(JsonBool(False), "]")) = parse_boolean("false ] ")
}

pub fn parse_number_test() {
  let assert Ok(#(JsonNumber(IntNumber(3)), "")) = parse_number("3")

  let assert Ok(#(JsonNumber(IntNumber(45)), "")) = parse_number("45")

  assert parse_number("45Val") |> result.is_error()

  let assert Ok(#(JsonNumber(FloatNumber(3.5)), "")) = parse_number("3.5")

  let assert Ok(#(JsonNumber(FloatNumber(45.0)), "")) = parse_number("45.0")

  let assert Ok(#(JsonNumber(FloatNumber(45.0)), ",")) = parse_number("45.0 , ")

  let assert Ok(#(JsonNumber(FloatNumber(45.0)), ", ]")) =
    parse_number("45.0 , ]  ")

  assert parse_number("45.0  [  ") |> result.is_error()

  let assert Ok(#(JsonNumber(FloatNumber(45.0)), "] ,")) =
    parse_number("45.0 ] , ")
}

pub fn parse_string_test() {
  let assert Ok(#(JsonString("hello world"), "")) =
    parse_string("\"hello world\"")

  assert parse_string("\"hello world") |> result.is_error()

  assert parse_string("false") |> result.is_error()

  assert parse_string("\"hello\"invalid") |> result.is_error()

  let assert Ok(#(JsonString("say \\\"hi\\\""), "")) =
    parse_string("\"say \\\"hi\\\"\"")
}

pub fn parse_array_test() {
  let assert Ok(JsonArray(values)) = parse_array("[1, 2,3]")
  assert values
    == [1, 2, 3]
    |> list.map(fn(n) { n |> IntNumber |> JsonNumber })

  let assert Ok(JsonArray(values)) = parse_array("[]")
  assert values == []

  let assert Ok(JsonArray(values)) = parse_array("[ ]")
  assert values == []
}

pub fn parse_object_test() {
  let assert Ok(JsonObject(values)) =
    parse_object("{\"a\": 1, \"b\":2,\"c\":3}")
  assert values
    == [#("a", 1), #("b", 2), #("c", 3)]
    |> list.map(fn(m) {
      let #(k, v) = m
      #(k, v |> IntNumber |> JsonNumber)
    })

  let assert Ok(JsonObject(values)) = parse_object("{}")
  assert values == []

  let assert Ok(JsonObject(values)) = parse_object("{   }")
  assert values == []
}
