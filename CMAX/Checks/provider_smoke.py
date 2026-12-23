"""Check live public weather endpoints used by CMAX. No app fixtures are generated."""
import json
import urllib.parse
import urllib.request

def fetch(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        return response.read()

def get_json(url):
    return json.loads(fetch(url))

current = "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,dew_point_2m,uv_index,visibility"
hourly = "temperature_2m,relative_humidity_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,dew_point_2m,uv_index,visibility,is_day"
daily = "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max,wind_speed_10m_max"
query = urllib.parse.urlencode({
    "latitude": "51.5074", "longitude": "-0.1278", "current": current,
    "hourly": hourly, "daily": daily, "minutely_15": "temperature_2m,precipitation,weather_code",
    "timezone": "auto", "timeformat": "unixtime", "forecast_days": "7"
})
weather = get_json("https://api.open-meteo.com/v1/forecast?" + query)
assert isinstance(weather["current"]["temperature_2m"], (float, int))
assert len(weather["hourly"]["time"]) >= 72
assert len(weather["daily"]["time"]) == 7
assert weather["minutely_15"]["time"]
print("Open-Meteo: current, hourly, daily and 15-minute data received")

cities = get_json("https://geocoding-api.open-meteo.com/v1/search?name=Paris&count=2&language=en&format=json")
assert cities["results"][0]["latitude"] is not None
print("Open-Meteo geocoding: search results received")

radar = get_json("https://api.rainviewer.com/public/weather-maps.json")
frame = radar["radar"]["past"][-1]
tile = fetch(radar["host"] + frame["path"] + "/256/7/63/42/2/1_1.png")
assert tile.startswith(b"\x89PNG\r\n\x1a\n")
print("RainViewer: historical frames and a PNG tile received")

request = urllib.request.Request(
    "https://api.weather.gov/alerts/active?point=40.7128,-74.0060",
    headers={"Accept": "application/geo+json", "User-Agent": "CMAX-iOS/1.0"}
)
with urllib.request.urlopen(request, timeout=30) as response:
    alerts = json.load(response)
assert isinstance(alerts["features"], list)
print("National Weather Service: US alert collection received")

