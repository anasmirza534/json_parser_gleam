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
  let assert Ok(#(parse_value, rem_str)) = parse_null("null")
  assert parse_value == JsonNull
  assert rem_str == ""

  assert parse_null("hello, world!") |> result.is_error()

  let assert Error(_res) = parse_null("nullify")

  let assert Ok(#(parsed_value, rem_str)) = parse_null("null,")
  assert parsed_value == JsonNull
  assert rem_str == ","

  let assert Ok(#(parsed_value, rem_str)) = parse_null("null]")
  assert parsed_value == JsonNull
  assert rem_str == "]"

  let assert Ok(#(parsed_value, rem_str)) = parse_null("null}")
  assert parsed_value == JsonNull
  assert rem_str == "}"

  let assert Ok(#(parsed_value, rem_str)) = parse_null("null, true")
  assert parsed_value == JsonNull
  assert rem_str == ", true"
}

pub fn parse_boolean_test() {
  let assert Ok(#(parsed_value, rem_str)) = parse_boolean("true")
  assert parsed_value == JsonBool(True)
  assert rem_str == ""

  let assert Ok(#(parsed_value, rem_str)) = parse_boolean("false")
  assert parsed_value == JsonBool(False)
  assert rem_str == ""

  let res = parse_boolean("falsee")
  assert res |> result.is_error()

  let assert Ok(#(parsed_value, rem_str)) = parse_boolean("false, ")
  assert parsed_value == JsonBool(False)
  assert rem_str == ","

  let assert Ok(#(parsed_value, rem_str)) = parse_boolean("false ] ")
  assert parsed_value == JsonBool(False)
  assert rem_str == "]"
}

pub fn parse_number_test() {
  let assert Ok(#(JsonNumber(parsed_value), rem_str)) = parse_number("3")
  assert parsed_value == IntNumber(3)
  assert rem_str == ""

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) = parse_number("45")
  assert parsed_value == IntNumber(45)
  assert rem_str == ""

  let parsed_value = parse_number("45Val")
  assert result.is_error(parsed_value)

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) = parse_number("3.5")
  assert parsed_value == FloatNumber(3.5)
  assert rem_str == ""

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) = parse_number("45.0")
  assert parsed_value == FloatNumber(45.0)
  assert rem_str == ""

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) = parse_number("45.0 , ")
  assert parsed_value == FloatNumber(45.0)
  assert rem_str == ","

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) =
    parse_number("45.0 , ]  ")
  assert parsed_value == FloatNumber(45.0)
  assert rem_str == ", ]"

  let ret = parse_number("45.0  [  ")
  assert ret |> result.is_error()

  let assert Ok(#(JsonNumber(parsed_value), rem_str)) =
    parse_number("45.0 ] , ")
  assert parsed_value == FloatNumber(45.0)
  assert rem_str == "] ,"
}

pub fn parse_string_test() {
  let assert Ok(JsonString(parsed_value)) = parse_string("\"hello world\"")
  assert parsed_value == "hello world"

  let res = parse_string("\"hello world")
  assert res |> result.is_error()

  let res = parse_string("false")
  assert res |> result.is_error()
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
