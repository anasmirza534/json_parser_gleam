import gleam/list
import gleam/result
import gleeunit
import internal.{
  FloatNumber, IntNumber, JsonArray, JsonBool, JsonNull, JsonNumber, JsonObject,
  JsonString, from_string, parse_array, parse_boolean, parse_null, parse_number,
  parse_object, parse_string, to_string,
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
  let json_ints = [1, 2, 3] |> list.map(fn(n) { n |> IntNumber |> JsonNumber })

  let assert Ok(#(JsonArray(values), "")) = parse_array("[1, 2,3]")
  assert values == json_ints

  let assert Ok(#(JsonArray([]), "")) = parse_array("[]")

  let assert Ok(#(JsonArray([]), "")) = parse_array("[ ]")

  assert parse_array("[1,2,]") |> result.is_error()

  let assert Ok(#(JsonArray(_), "")) = parse_array("[[1,2] , [3,4]]")
}

pub fn parse_object_test() {
  let json_obj =
    [#("a", 1), #("b", 2), #("c", 3)]
    |> list.map(fn(m) {
      let #(k, v) = m
      #(k, v |> IntNumber |> JsonNumber)
    })

  let assert Ok(#(JsonObject(values), "")) =
    parse_object("{\"a\": 1, \"b\":2,\"c\":3}")
  assert values == json_obj

  let assert Ok(#(JsonObject([]), "")) = parse_object("{}")

  let assert Ok(#(JsonObject([]), "")) = parse_object("{   }")

  assert parse_object("{\"a\":1,}") |> result.is_error()
}

pub fn from_string_integration_test() {
  // primitives
  let assert Ok(JsonNull) = from_string("null")
  let assert Ok(JsonBool(True)) = from_string("true")
  let assert Ok(JsonBool(False)) = from_string("false")
  let assert Ok(JsonNumber(IntNumber(42))) = from_string("42")
  let assert Ok(JsonNumber(FloatNumber(3.14))) = from_string("3.14")
  let assert Ok(JsonString("hello")) = from_string("\"hello\"")

  // whitespace tolerance
  let assert Ok(JsonNumber(IntNumber(7))) = from_string("   7   ")
  let assert Ok(JsonBool(True)) = from_string("  true  ")

  // empty collections
  let assert Ok(JsonArray([])) = from_string("[]")
  let assert Ok(JsonObject([])) = from_string("{}")
  let assert Ok(JsonArray([])) = from_string("[ ]")
  let assert Ok(JsonObject([])) = from_string("{   }")

  // flat array of primitives
  let assert Ok(JsonArray(values)) = from_string("[1, 2, 3]")
  assert values == [1, 2, 3] |> list.map(fn(n) { n |> IntNumber |> JsonNumber })

  let assert Ok(JsonArray(values)) = from_string("[true, false, null]")
  assert values == [JsonBool(True), JsonBool(False), JsonNull]

  let assert Ok(JsonArray(values)) = from_string("[\"a\", \"b\", \"c\"]")
  assert values == [JsonString("a"), JsonString("b"), JsonString("c")]

  // flat object of primitives
  let assert Ok(JsonObject(values)) =
    from_string("{\"name\": \"Anas\", \"age\": 30, \"active\": true}")
  assert values
    == [
      #("name", JsonString("Anas")),
      #("age", JsonNumber(IntNumber(30))),
      #("active", JsonBool(True)),
    ]

  // real-ish flat record
  let assert Ok(JsonObject(_)) =
    from_string(
      "{\"id\": 101, \"price\": 19.99, \"inStock\": true, \"category\": null}",
    )

  // round-trip: parse then serialize a flat value back
  let assert Ok(parsed) = from_string("[1,2,3]")
  assert to_string(parsed) == "[1,2,3]"

  // nesting
  let assert Ok(JsonArray([
    JsonArray([JsonNumber(IntNumber(1)), JsonNumber(IntNumber(2))]),
    JsonArray([JsonNumber(IntNumber(3)), JsonNumber(IntNumber(4))]),
  ])) = from_string("[[1,2],[3,4]]")

  let assert Ok(JsonObject([
    #("a", JsonObject([#("b", JsonNumber(IntNumber(1)))])),
  ])) = from_string("{\"a\":{\"b\":1}}")

  let assert Ok(JsonObject([#("time", JsonString("12:30"))])) =
    from_string("{\"time\":\"12:30\"}")

  let assert Ok(JsonArray([JsonString("a,b")])) = from_string("[\"a,b\"]")

  // string values keep raw escape sequences, not decoded characters
  let assert Ok(JsonString(raw)) = from_string("\"say \\\"hi\\\"\"")
  assert raw == "say \\\"hi\\\""
  // NOT the fully-decoded `say "hi"` a spec-complete parser would give you
}
