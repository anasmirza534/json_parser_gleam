import gleam/result
import gleeunit
import internal.{
  FloatNumber, IntNumber, JsonBool, JsonNull, JsonNumber, JsonString,
  parse_boolean, parse_null, parse_number, parse_string,
}

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn parse_null_test() {
  let assert Ok(parse_value) = parse_null("null")
  assert parse_value == JsonNull

  assert parse_null("hello, world!") |> result.is_error()
}

pub fn parse_boolean_test() {
  let assert Ok(parsed_value) = parse_boolean("true")
  assert parsed_value == JsonBool(True)
}

pub fn parse_number_test() {
  let assert Ok(JsonNumber(parsed_value)) = parse_number("3")
  assert parsed_value == IntNumber(3)

  let assert Ok(JsonNumber(parsed_value)) = parse_number("45")
  assert parsed_value == IntNumber(45)

  let parsed_value = parse_number("45Val")
  assert result.is_error(parsed_value)

  let assert Ok(JsonNumber(parsed_value)) = parse_number("3.5")
  assert parsed_value == FloatNumber(3.5)

  let assert Ok(JsonNumber(parsed_value)) = parse_number("45.0")
  assert parsed_value == FloatNumber(45.0)
}

pub fn parse_string_test() {
  let assert Ok(JsonString(parsed_value)) = parse_string("\"hello world\"")
  assert parsed_value == "hello world"

  let res = parse_string("\"hello world")
  assert res |> result.is_error()

  let res = parse_string("false")
  assert res |> result.is_error()
}
