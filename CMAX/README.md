# CMAX

CMAX is a native iPhone weather application built with SwiftUI, Swift Charts, MapKit, Core Location, and UserNotifications. The project targets iOS 17 and later. Xcode 26 or newer is required to use the iOS 26 glass surfaces. Earlier supported iOS versions use material surfaces.

## Open and run

1. Open CMAX.xcodeproj in Xcode on a Mac.
2. Select the shared CMAX scheme and an iPhone simulator.
3. Run the app. The initial location is London. Use the location button to search for a city or request a one-time device location fix.
4. Pull down on the overview or use its refresh button to update the forecast.

The app requires internet access for its first weather load. Search and weather data are fetched from Open-Meteo. No sample weather values are substituted when a request fails.

## Features

- Atmospheric overview with current model conditions, local time, feels-like temperature, humidity, sea-level pressure, wind, gusts, dew point, UV, visibility, cloud cover, and next-hour precipitation probability.
- 24-hour, 72-hour, and 7-day forecasts with native temperature, precipitation, and wind charts. Daily details include sunrise and sunset where available.
- Interactive MapKit radar with historical RainViewer frames, playback, coverage mask, panning, zooming, and a one-time device-location control. RainViewer does not supply a cloud tile layer in this integration.
- CMAX Nowcast estimates for 15 minutes, 1 hour, 3 hours, and 6 hours, with input explanations and qualitative confidence.
- City search, saved locations, optional automatic location, unit and appearance preferences, and local notification controls.
- Cached forecasts for up to 24 hours, visible saved-data and offline states, cancellation on location changes, and foreground refresh.
- Optional US official alerts from the National Weather Service for supported locations.

## Data and limitations

Open-Meteo current conditions are numerical model data. They are not direct station observations. Its hourly precipitation probability applies to the preceding hour. The 15-minute series may be interpolated by the provider where higher-resolution data is unavailable.

CMAX interpolates provider values at each horizon. It adds a temperature correction equal to the difference between the current model value and the interpolated hourly value at the present time, multiplied by exp(-horizon / 1 hour). The correction decays with time. Precipitation probabilities are interpolated from hourly provider values, and condition codes come from the nearest hourly forecast. Confidence is qualitative. It considers input availability and changes in pressure, wind, humidity, cloud cover, and precipitation probability. The six-hour estimate is always marked limited. This method has not been calibrated against observations and cannot reliably predict severe storms.

RainViewer supplies historical radar composites, not a forecast. Coverage varies by region. Blank radar can mean no precipitation or missing coverage. The coverage control displays the provider mask. Radar tiles are limited to the provider's maximum zoom and are enlarged at higher map zoom levels. Tile detail is therefore limited.

Local notifications use the selected location. Rain uses a 60% precipitation threshold, temperature changes use 5°C, and strong winds use 50 km/h or gusts of 65 km/h. Significant forecast changes compare successive saved values. Official warnings use the National Weather Service for supported US locations. iOS decides when background refresh runs, so alerts can be delayed or missed. There is no remote push service or guaranteed warning delivery. Consult official local sources for urgent weather guidance.

Location is requested only after the user enables automatic location or chooses the radar location control. Automatic mode requests a single fix when the app becomes active. Coordinates are sent to the weather provider and, for supported US locations, the alert provider. City search terms go to Open-Meteo. MapKit and reverse geocoding use Apple services. Preferences and recent forecasts are stored locally.

## Provider terms

- [Open-Meteo terms](https://open-meteo.com/en/terms) and [attribution](https://open-meteo.com/en/license) describe the free non-commercial API and data licence. Commercial use of the hosted API requires an appropriate plan.
- [RainViewer API terms](https://www.rainviewer.com/api.html) limit the public service to personal, educational, and small-scale use. Confirm suitable terms before commercial distribution.
- [National Weather Service alerts](https://www.weather.gov/documentation/services-web-alerts) are available for supported US locations.

## Project structure

- CMAX/App contains application lifecycle and navigation.
- CMAX/Core contains shared forecast interpolation.
- CMAX/DesignSystem contains atmospheric artwork, surfaces, typography, and formatting.
- CMAX/Features contains the overview, radar, forecast, nowcast, locations, and settings screens.
- CMAX/Data and CMAX/Networking contain provider integration and HTTP requests.
- CMAX/Models contains the shared weather types.
- CMAX/Services contains location, network status, notifications, alerts, and background refresh.
- CMAX/Persistence contains preferences and the forecast cache.
- CMAXTests and CMAXUITests contain unit and navigation tests.

## Tests and automation

Run the shared CMAX scheme's Test action in Xcode. The unit tests cover decoding, units, the nowcast calculation, and cache expiry. UI tests cover navigation, settings, and the location picker.

On a Mac, the command-line test can use an available simulator name.

    xcodebuild test -project CMAX.xcodeproj -scheme CMAX -destination 'platform=iOS Simulator,name=<iPhone simulator>'

The optional live provider check requires Python 3 and internet access.

    python3 Checks/provider_smoke.py

The GitHub Actions workflow selects an available Xcode, resolves dependencies, builds, runs tests, archives the simulator app, and uploads the simulator app, archive, and test results. Simulator artifacts run on a simulator and cannot be installed on an iPhone.

Signed device archives and IPA export are not included. No signed IPA has been produced. The workflow has not been run on a macOS runner in this workspace.

## Verification

The live Open-Meteo forecast and geocoding endpoints, the RainViewer timeline and a tile, and a US National Weather Service alert collection were checked from this workspace. Swift source syntax was parsed with a Swift grammar. Xcode, the iOS SDK, and the iOS Simulator are unavailable on the Windows host used to create the project. The Swift unit tests, UI tests, and iOS build still need execution on macOS.

