// The weather card's rows and its one line of advice, on the shape WeatherSource really gives (OpenMeteo.js).
const assert = require("assert")
const W = require(require("../lib/locate.js")("modules/mizu/desktopWidgets/faces/WeatherRows.js"))
const at = (label, condition, rain) => ({ label, condition, rain, iconName: "x", temp: "23°" })
const dry = ["21:00", "00:00", "03:00", "06:00", "09:00", "12:00", "15:00", "18:00"].map(l => at(l, "Overcast", 10))
const with_ = (i, e) => dry.map((d, n) => n === i ? Object.assign({}, d, e) : d)

assert.deepStrictEqual(W.next(dry, 6, true).map(r => r.hour), ["Giờ này", "00:00", "03:00", "06:00", "09:00", "12:00"])
assert.strictEqual(W.next(dry, 6, false)[0].hour, "Now")
assert.strictEqual(W.next(dry, 6, true)[1].temp, "23°")
assert.strictEqual(W.next(dry.slice(0, 2), 6, true).length, 2)
assert.deepStrictEqual(W.next(undefined, 6, true), [])

assert.strictEqual(W.advice(dry, true), "")
assert.strictEqual(W.advice([], true), "")
assert.strictEqual(W.advice(with_(2, { condition: "Light rain", rain: 40 }), true), "Mưa từ khoảng 03:00")
assert.strictEqual(W.advice(with_(2, { rain: 80 }), false), "Rain from about 03:00")
// Rain further away than twelve hours is not worth a line yet.
assert.strictEqual(W.advice(with_(6, { condition: "Heavy rain" }), true), "")
// It rains already: then the end of it matters, not the start.
const wet = dry.map((d, i) => i < 2 ? Object.assign({}, d, { condition: "Light drizzle" }) : d)
assert.strictEqual(W.advice(wet, true), "Tạnh khoảng 03:00")
assert.strictEqual(W.advice(dry.map(d => Object.assign({}, d, { condition: "Rain" })), true), "Mưa suốt 12 giờ tới")
console.log("weather rows passed")
