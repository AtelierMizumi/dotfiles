// The names OpenMeteo.js gives to its weather codes, in Vietnamese.

const VI = {
    "Clear sky": "Trời quang", "Mainly clear": "Ít mây", "Partly cloudy": "Có mây", "Overcast": "Trời u ám",
    "Fog": "Sương mù", "Rime fog": "Sương muối",
    "Light drizzle": "Mưa phùn nhẹ", "Drizzle": "Mưa phùn", "Heavy drizzle": "Mưa phùn dày", "Freezing drizzle": "Mưa phùn lạnh giá",
    "Heavy freezing drizzle": "Mưa phùn lạnh giá, dày",
    "Light rain": "Mưa nhỏ", "Rain": "Có mưa", "Heavy rain": "Mưa to", "Freezing rain": "Mưa băng", "Heavy freezing rain": "Mưa băng to",
    "Light snow": "Tuyết nhẹ", "Snow": "Có tuyết", "Heavy snow": "Tuyết dày", "Snow grains": "Tuyết hạt",
    "Light showers": "Mưa rào nhẹ", "Showers": "Mưa rào", "Violent showers": "Mưa rào rất to",
    "Snow showers": "Mưa tuyết", "Heavy snow showers": "Mưa tuyết dày",
    "Thunderstorm": "Có dông", "Thunderstorm with hail": "Dông kèm mưa đá", "Thunderstorm with heavy hail": "Dông kèm mưa đá to"
}

function say(name, vietnamese) { return vietnamese && VI[name] ? VI[name] : name }

if (typeof module !== "undefined") module.exports = { say }
