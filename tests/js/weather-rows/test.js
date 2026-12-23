// Forecast row slicing and rain advice for WeatherFace (Track C, Task 1).
const assert = require("assert")
const W = require(require("../lib/locate.js")("modules/mizu/desktopWidgets/faces/WeatherRows.js"))

const now = new Date(2026, 11, 23, 18, 25, 0) // 18:25 local
const sample = [
    { time: new Date(2026, 11, 23, 17, 0).toISOString(), hour: 17, icon: "cloud", temp: 24, rain: 10 },
    { time: new Date(2026, 11, 23, 18, 0).toISOString(), hour: 18, icon: "cloud", temp: 24, rain: 15 },
    { time: new Date(2026, 11, 23, 19, 0).toISOString(), hour: 19, icon: "rainy", temp: 23, rain: 65 },
    { time: new Date(2026, 11, 23, 20, 0).toISOString(), hour: 20, icon: "rainy", temp: 22, rain: 80 },
    { time: new Date(2026, 11, 23, 21, 0).toISOString(), hour: 21, icon: "rainy", temp: 22, rain: 70 },
    { time: new Date(2026, 11, 23, 22, 0).toISOString(), hour: 22, icon: "cloud", temp: 21, rain: 20 },
    { time: new Date(2026, 11, 23, 23, 0).toISOString(), hour: 23, icon: "cloud", temp: 21, rain: 10 },
    { time: new Date(2026, 11, 24, 0, 0).toISOString(), hour: 0, icon: "clear_night", temp: 20, rain: 5 },
    { time: new Date(2026, 11, 24, 1, 0).toISOString(), hour: 1, icon: "clear_night", temp: 20, rain: 5 }
]

// Six hours starting from the next full hour (19:00 through 00:00 across midnight).
const six = W.next(sample, now, 6)
assert.strictEqual(six.length, 6)
assert.deepStrictEqual(six.map(r => r.hour), ["19", "20", "21", "22", "23", "00"])
assert.strictEqual(six[0].temp, 23)
assert.strictEqual(six[0].icon, "rainy")

// Fewer than six hours left returns what is available.
assert.strictEqual(W.next(sample.slice(0, 4), now, 6).length, 2)
assert.deepStrictEqual(W.next([], now, 6), [])

// Rain advice names first rainy hour in the next 12 hours, or "".
assert.strictEqual(W.advice(sample, now, "vi"), "Mưa từ 19 giờ")
assert.strictEqual(W.advice(sample, now, "en"), "Rain from 19:00")

const dry = sample.map(s => Object.assign({}, s, { rain: 10, icon: "partly_cloudy_day" }))
assert.strictEqual(W.advice(dry, now, "vi"), "")
assert.strictEqual(W.advice(dry, now, "en"), "")
assert.strictEqual(W.advice([], now, "vi"), "")

// Real OpenMeteo.js hourly shape ({ label, iconName, temp: "23°", rain }).
const openMeteo = [
    { label: "20:00", iconName: "rainy", condition: "Light rain", temp: "23°", rain: 75 },
    { label: "21:00", iconName: "cloud", condition: "Cloudy", temp: "22°", rain: 20 }
]
const omRows = W.next(openMeteo, now, 6)
assert.deepStrictEqual(omRows[0], { hour: "20", icon: "rainy", temp: 23 })
assert.strictEqual(W.advice(openMeteo, now, "vi"), "Mưa từ 20 giờ")

console.log("weather rows passed")
