# Solar for Android

Jetpack Compose reader of pvs-serve, for the Pixel. Same build setup as PhotoLogAndroid.

## Build

    ./gradlew testDebugUnitTest      # JVM tests
    ./gradlew installRelease         # onto a connected phone

Needs the Android SDK with platform 37.2 and a JDK: with no system Java, use
Android Studio's (`JAVA_HOME=/Applications/Android\ Studio.app/Contents/jbr/Contents/Home`).
Release is signed with the local debug key, for USB installs only.

`local.properties` (gitignored) holds the SDK path and the default server
base URL (the app adds `/api`; editable in the app):

    solar.server=https://your-mac.your-tailnet.ts.net    # via Tailscale, anywhere
    # solar.server=http://Your-Mac.local:8080            # home LAN only

## Live test

`LiveApiTest` parses saved responses and skips without them:

    curl -s http://Your-Mac.local:8080/api/latest > /tmp/api/latest.json
    curl -s http://Your-Mac.local:8080/api/day/YYYY-MM-DD > /tmp/api/day.json
    curl -s http://Your-Mac.local:8080/api/clock/YYYY-MM-DD > /tmp/api/clock.json
    SOLAR_API_DIR=/tmp/api ./gradlew testDebugUnitTest

## Network

Android 17 asks for "Nearby devices" (`ACCESS_LOCAL_NETWORK`) before any
home-network connection, `.local` names included.

Away from home the phone reaches the Mac through Tailscale: `tailscale serve`
on the Mac gives pvs-serve an HTTPS `ts.net` address, open only to the tailnet.
