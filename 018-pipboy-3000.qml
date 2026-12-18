import QtQuick 2.15
import QtQuick.LocalStorage 2.0
import QtGraphicalEffects 1.15
import org.asteroid.controls 1.0
import org.asteroid.utils 1.0
import org.nemomobile.lipstick 0.1
import org.pipboy.sensors 1.0
import Nemo.Mce 1.0
import Nemo.Configuration 1.0

Item {
    id: root
    anchors.fill: parent

    readonly property string imgDir: "file:///usr/share/asteroid-launcher/watchfaces-img/pipboy/"

    // 6 Official Color Schemes from Pip-Boy Remake
    property int colorIdx: 0
    readonly property var palettes: [
        { name: "GREEN",  primary: "#74E354", mid: "#2A5E20", bg: "#0D2B0B" },
        { name: "AMBER",  primary: "#E89B4C", mid: "#633D18", bg: "#2B1808" },
        { name: "RED",    primary: "#E85D4C", mid: "#632218", bg: "#2B0B08" },
        { name: "SILVER", primary: "#D8D8D8", mid: "#525252", bg: "#1E1E1E" },
        { name: "CYAN",   primary: "#5CE1E6", mid: "#1B5E63", bg: "#08282B" },
        { name: "GOLD",   primary: "#E8D44C", mid: "#635A18", bg: "#2B2608" }
    ]
    readonly property color pipColor: palettes[colorIdx].primary
    readonly property color pipMid:   palettes[colorIdx].mid
    readonly property color pipBg:    palettes[colorIdx].bg

    // All 16 Vault Boy Animation Sets + BY HOUR (matches time of day!) + AUTO (walk + random breaks)
    // animMode: 0=BY HOUR, 1=AUTO, 2..17=individual animations
    property int animMode: 0
    readonly property var animModeNames: [
        "BY HOUR", "AUTO",
        "WALK", "WAKE UP", "JUMP ROPE", "NEWS",
        "THUMBS", "NUKA-COLA", "CHEERS", "WINK",
        "NUKE RIDE", "X-RAY", "TNT", "ON FIRE",
        "READING", "FLEX", "TIRED", "SLEEPY"
    ]
    readonly property var animSets: [
        { tag: "walk",   frames: 8,  ms: 115 }, // 0 (10:00)
        { tag: "wakeup", frames: 23, ms: 95  }, // 1 (07:00)
        { tag: "rope",   frames: 4,  ms: 140 }, // 2 (08:00)
        { tag: "news",   frames: 7,  ms: 150 }, // 3 (09:00)
        { tag: "thumbs", frames: 14, ms: 100 }, // 4 (11:00)
        { tag: "nuka",   frames: 17, ms: 95  }, // 5 (12:00)
        { tag: "cheers", frames: 22, ms: 90  }, // 6 (13:00)
        { tag: "wink",   frames: 19, ms: 85  }, // 7 (14:00)
        { tag: "nuke",   frames: 4,  ms: 140 }, // 8 (15:00)
        { tag: "xray",   frames: 9,  ms: 120 }, // 9 (16:00)
        { tag: "tnt",    frames: 15, ms: 100 }, // 10 (17:00)
        { tag: "fire",   frames: 15, ms: 100 }, // 11 (18:00)
        { tag: "read",   frames: 14, ms: 110 }, // 12 (19:00)
        { tag: "flex",   frames: 9,  ms: 115 }, // 13 (20:00)
        { tag: "tired",  frames: 16, ms: 105 }, // 14 (21:00)
        { tag: "sleepy", frames: 11, ms: 115 }  // 15 (22:00-06:59)
    ]
    // Hourly schedule (07:00..22:00) -> index into animSets
    function hourlyAnimIdx() {
        var h = wallClock.time.getHours()
        if (h === 7) return 1       // WAKE UP
        if (h === 8) return 2       // JUMP ROPE
        if (h === 9) return 3       // NEWS
        if (h === 10) return 0      // WALK
        if (h === 11) return 4      // THUMBS
        if (h === 12) return 5      // NUKA-COLA
        if (h === 13) return 6      // CHEERS
        if (h === 14) return 7      // WINK
        if (h === 15) return 8      // NUKE RIDE
        if (h === 16) return 9      // X-RAY
        if (h === 17) return 10     // TNT
        if (h === 18) return 11     // ON FIRE
        if (h === 19) return 12     // READING
        if (h === 20) return 13     // FLEX
        if (h === 21) return 14     // TIRED
        return 15                   // SLEEPY (22:00-06:59)
    }
    function targetAnimIdxForMode(m) {
        if (m === 0) return hourlyAnimIdx()
        if (m === 1) return 0 // WALK base for AUTO
        return Math.max(0, Math.min(animSets.length - 1, m - 2))
    }
    property int activeAnimIdx: 0 // index into animSets currently playing
    property bool playingBreakAnim: false
    property bool loopAnim: true
    property bool animPlaying: true
    property int vbFrame: 0

    // 6 Footer Logos
    property int footerIdx: 0
    readonly property var footerNames: ["FALLOUT", "NEW VEGAS", "VAULT-TEC", "NUKA-COLA", "ROBCO", "WEST TEK"]

    property bool showScanlines: true
    property bool useFahrenheit: false
    property bool settingsOpen: false

    // Live Weather & Heart Rate State
    property string weatherTemp: "--°"
    property string weatherIcon: "w_partly.png"
    property real weatherLat: 51.5074
    property real weatherLon: -0.1278
    property bool hasCoords: false
    property string lastBpm: "--"

    FontLoader {
        id: pipFont
        source: root.imgDir + "monofonto.otf"
    }

    MceBatteryLevel { id: batteryLevel }
    MceBatteryState { id: batteryState }

    ConfigurationValue {
        id: syncWeatherMax
        key: "/org/asteroidos/weather/day0/max-temp"
        defaultValue: 0
        onValueChanged: if (root.weatherTemp === "--°") root.applySyncedWeather()
    }
    ConfigurationValue {
        id: syncWeatherMin
        key: "/org/asteroidos/weather/day0/min-temp"
        defaultValue: 0
        onValueChanged: if (root.weatherTemp === "--°") root.applySyncedWeather()
    }
    ConfigurationValue {
        id: syncWeatherId
        key: "/org/asteroidos/weather/day0/id"
        defaultValue: 0
        onValueChanged: if (root.weatherTemp === "--°") root.applySyncedWeather()
    }

    WatchSensors {
        id: watchSensors
        onLastBpmChanged: {
            if (lastBpm > 0) {
                root.lastBpm = String(lastBpm)
                root.saveCfg("lastBpm", root.lastBpm)
            }
        }
        onHttpFinished: function(reqId, ok, body) {
            var cb = root._httpPending[reqId]
            if (!cb) return
            delete root._httpPending[reqId]
            if (ok) {
                try { cb(JSON.parse(body)) } catch (e) {}
            }
        }
    }

    property var _httpPending: ({})

    Loader {
        id: launcherLoader
        active: false
        sourceComponent: Component {
            LauncherModel {}
        }
    }

    function launchApp(substr) {
        try {
            if (!launcherLoader.active) launcherLoader.active = true
            var model = launcherLoader.item
            if (!model) return
            var cnt = model.itemCount
            for (var i = 0; i < cnt; i++) {
                var item = model.get(i)
                if (item && item.filePath && item.filePath.indexOf(substr) >= 0) {
                    item.launchApplication()
                    return
                }
            }
        } catch (e) {}
    }

    function triggerRandomAnim() {
        if ((root.animMode !== 0 && root.animMode !== 1) || root.settingsOpen || displayAmbient) return
        var baseIdx = targetAnimIdxForMode(root.animMode)
        var next = Math.floor(Math.random() * animSets.length)
        if (next === baseIdx) next = (next + 1) % animSets.length
        activeAnimIdx = next
        vbFrame = 0
        playingBreakAnim = true
        animPlaying = true
    }

    function scheduleNextRandom() {
        if (root.animMode !== 1) {
            randomBreakTimer.stop()
            return
        }
        randomBreakTimer.interval = 8000 + Math.floor(Math.random() * 10000) // 8-18s
        randomBreakTimer.restart()
    }

    function twoDigits(x) {
        return x < 10 ? ("0" + x) : String(x)
    }

    function owmToPipIcon(id) {
        if (id >= 200 && id < 300) return "w_storm.png"
        if ((id >= 300 && id < 400) || (id >= 500 && id < 600)) return "w_rain.png"
        if (id >= 600 && id < 700) return "w_snow.png"
        if (id >= 700 && id < 800) return "w_fog.png"
        if (id === 800) return "w_clear.png"
        if (id === 801 || id === 802) return "w_partly.png"
        return "w_cloudy.png"
    }

    function applySyncedWeather() {
        var maxK = Number(syncWeatherMax.value) || 0
        var minK = Number(syncWeatherMin.value) || 0
        if (maxK > 100) {
            var k = (minK > 100) ? ((maxK + minK) / 2.0) : maxK
            var tc = k - 273.15
            var tVal = root.useFahrenheit ? Math.round(tc * 9 / 5 + 32) : Math.round(tc)
            root.weatherTemp = tVal + "°"
            var cid = Number(syncWeatherId.value) || 802
            root.weatherIcon = root.owmToPipIcon(cid)
        } else {
            root.weatherTemp = "--°"
        }
    }

    function wmoToPipIcon(code) {
        if (code === 0 || code === 1) return "w_clear.png"
        if (code === 2) return "w_partly.png"
        if (code === 3) return "w_cloudy.png"
        if (code === 45 || code === 48) return "w_fog.png"
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "w_rain.png"
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "w_snow.png"
        if (code >= 95) return "w_storm.png"
        return "w_cloudy.png"
    }

    // --- SQLite Settings Persistence ---
    function openDb() {
        return LocalStorage.openDatabaseSync("PipBoyWFDB", "1.0", "PipBoy Watchface Settings", 50000)
    }

    function saveCfg(k, v) {
        try {
            var db = openDb()
            db.transaction(function(tx) {
                tx.executeSql("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)")
                tx.executeSql("INSERT OR REPLACE INTO kv (k, v) VALUES (?, ?)", [k, String(v)])
            })
        } catch (e) {}
    }

    function loadCfg() {
        try {
            var db = openDb()
            db.transaction(function(tx) {
                tx.executeSql("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)")
                var rs = tx.executeSql("SELECT k, v FROM kv")
                for (var i = 0; i < rs.rows.length; i++) {
                    var k = rs.rows.item(i).k
                    var v = rs.rows.item(i).v
                    if (k === "colorIdx") root.colorIdx = parseInt(v, 10) % root.palettes.length
                    else if (k === "animMode") {
                        root.animMode = parseInt(v, 10) % root.animModeNames.length
                        root.activeAnimIdx = root.targetAnimIdxForMode(root.animMode)
                    }
                    else if (k === "footerIdx") root.footerIdx = parseInt(v, 10) % root.footerNames.length
                    else if (k === "loopAnim") root.loopAnim = (v === "true")
                    else if (k === "showScanlines") root.showScanlines = (v === "true")
                    else if (k === "useFahrenheit") root.useFahrenheit = (v === "true")
                    else if (k === "lat") { root.weatherLat = parseFloat(v); root.hasCoords = true }
                    else if (k === "lon") { root.weatherLon = parseFloat(v) }
                    else if (k === "lastTemp") root.weatherTemp = v
                    else if (k === "lastIcon") root.weatherIcon = v
                    else if (k === "lastBpm") root.lastBpm = v
                }
            })
        } catch (e) {}
    }

    // --- Weather Fetch (every 30 min, non-blocking libcurl via WatchSensors, zero Qt Bearer stall) ---
    function httpGetWithBleFallback(url, onOk) {
        var reqId = watchSensors.httpGet(url)
        root._httpPending[reqId] = onOk
    }

    function fetchWeather() {
        // Always populate from AsteroidOS built-in synced BLE weather as instant baseline,
        // then upgrade to live Open-Meteo current temp when Wi-Fi or BLE Bridge is available.
        applySyncedWeather()
        if (!hasCoords) {
            httpGetWithBleFallback("https://ipwho.is/", function(ld) {
                if (ld && ld.latitude !== undefined) {
                    root.weatherLat = ld.latitude
                    root.weatherLon = ld.longitude
                    root.hasCoords = true
                    saveCfg("lat", ld.latitude)
                    saveCfg("lon", ld.longitude)
                    fetchWeatherNow()
                }
            })
        } else {
            fetchWeatherNow()
        }
    }

    function fetchWeatherNow() {
        var url = "https://api.open-meteo.com/v1/forecast?latitude=" + root.weatherLat + "&longitude=" + root.weatherLon + "&current=temperature_2m,weather_code"
        httpGetWithBleFallback(url, function(d) {
            if (d && d.current) {
                var tc = d.current.temperature_2m
                var tVal = root.useFahrenheit ? Math.round(tc * 9 / 5 + 32) : Math.round(tc)
                root.weatherTemp = tVal + "°"
                root.weatherIcon = root.wmoToPipIcon(d.current.weather_code || 0)
                saveCfg("lastTemp", root.weatherTemp)
                saveCfg("lastIcon", root.weatherIcon)
            }
        })
    }

    Timer {
        id: initialWeatherTimer
        interval: 1500
        repeat: false
        onTriggered: root.fetchWeather()
    }

    Timer {
        interval: 1800000 // 30 minutes
        running: !displayAmbient
        repeat: true
        onTriggered: root.fetchWeather()
    }

    // Play Vault Boy animation cleanly (either continuous loop or play-once on wake)
    Connections {
        target: root
        function onDisplayAmbientChanged() {
            burnInProtectionManager.widthOffset  = displayAmbient ? root.width * 0.20 : 8
            burnInProtectionManager.heightOffset = displayAmbient ? root.height * 0.34 : 8
            if (!displayAmbient) {
                root.vbFrame = 0
                root.playingBreakAnim = false
                root.activeAnimIdx = root.targetAnimIdxForMode(root.animMode)
                root.animPlaying = true
                watchSensors.refresh()
            } else {
                root.animPlaying = false
            }
        }
    }

    Timer {
        id: randomBreakTimer
        interval: 10000
        running: !displayAmbient && !root.settingsOpen && root.animMode === 1 && !root.playingBreakAnim
        repeat: false
        onTriggered: root.triggerRandomAnim()
    }

    Timer {
        id: vbTimer
        interval: root.animSets[root.activeAnimIdx].ms
        running: !displayAmbient && !root.settingsOpen && (root.loopAnim || root.animPlaying)
        repeat: true
        onTriggered: {
            var maxF = root.animSets[root.activeAnimIdx].frames
            if (root.vbFrame + 1 >= maxF) {
                root.vbFrame = 0
                if (root.playingBreakAnim) {
                    // Finished break animation -> return to base (hourly or walk)
                    root.playingBreakAnim = false
                    root.activeAnimIdx = root.targetAnimIdxForMode(root.animMode)
                    if (root.animMode === 1) root.scheduleNextRandom()
                } else if (root.animMode === 0) {
                    // Keep BY HOUR synced when the hour rolls over
                    var hIdx = root.hourlyAnimIdx()
                    if (hIdx !== root.activeAnimIdx) root.activeAnimIdx = hIdx
                    if (!root.loopAnim) root.animPlaying = false
                } else if (!root.loopAnim) {
                    root.animPlaying = false
                }
            } else {
                root.vbFrame += 1
            }
        }
    }

    Component.onCompleted: {
        loadCfg()
        root.activeAnimIdx = root.targetAnimIdxForMode(root.animMode)
        initialWeatherTimer.start()
        if (root.animMode === 1) scheduleNextRandom()
        burnInProtectionManager.widthOffset  = 8
        burnInProtectionManager.heightOffset = 8
    }

    // --- Active Pip-Boy Face (hidden in AOD for clean minimal phosphor clock & battery savings) ---
    Item {
        id: activeFace
        anchors.fill: parent
        visible: !displayAmbient

    // --- 1. CRT Background (transparent in AOD just like stock watchfaces) ---
    Rectangle {
        anchors.fill: parent
        visible: !displayAmbient
        color: "#000000"
    }

    RadialGradient {
        anchors.fill: parent
        visible: !displayAmbient
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.pipBg }
            GradientStop { position: 0.72; color: "#030A03" }
            GradientStop { position: 1.0; color: "#000000" }
        }
    }

    // --- 2. Top "Pip-Boy" Bracketed Banner ---
    Item {
        id: topBanner
        width: parent.width * 0.56
        height: parent.height * 0.12
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.025
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: displayAmbient ? 0.35 : 1.0

        // Flanking square dots
        Rectangle {
            width: 5; height: 5; color: root.pipColor
            anchors.right: topBox.left; anchors.rightMargin: 8; anchors.verticalCenter: topBox.verticalCenter
        }
        Rectangle {
            width: 5; height: 5; color: root.pipColor
            anchors.left: topBox.right; anchors.leftMargin: 8; anchors.verticalCenter: topBox.verticalCenter
        }

        Rectangle {
            id: topBox
            width: parent.width * 0.76
            height: parent.height * 0.90
            anchors.centerIn: parent
            color: displayAmbient ? "transparent" : Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.14)

            // Bottom U-bracket line
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: root.pipColor }
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: 7; color: root.pipColor }
            Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: 7; color: root.pipColor }

            Image {
                id: pipLogoRaw
                anchors.centerIn: parent
                width: parent.width * 0.74
                height: parent.height * 0.55
                source: root.imgDir + "pipboy_logo.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                visible: false
            }
            ColorOverlay {
                anchors.fill: pipLogoRaw
                source: pipLogoRaw
                color: root.pipColor
            }
        }
    }

    // --- 3. Upper Info Row (Left: Month | Right: Live Weather + Pip-Boy Icon) ---
    Item {
        id: upperRow
        width: parent.width * 0.58
        height: parent.height * 0.088
        anchors.top: topBanner.bottom
        anchors.topMargin: parent.height * 0.012
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: displayAmbient ? 0.50 : 1.0

        // Left: Shoe icon + Month
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Item {
                width: root.height * 0.038
                height: root.height * 0.038
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    id: shoeRaw
                    anchors.fill: parent
                    source: root.imgDir + "shoe.png"
                    fillMode: Image.PreserveAspectFit
                    visible: false
                }
                ColorOverlay { anchors.fill: shoeRaw; source: shoeRaw; color: root.pipColor }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(watchSensors.steps)
                font.family: pipFont.name
                font.pixelSize: root.height * 0.042
                color: root.pipColor
            }
        }

        // Right: Live Weather Temp + Stylized Pip-Boy Weather Icon (tap to open SimpleWeather!)
        Item {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            width: weatherRow.implicitWidth
            height: parent.height

            Row {
                id: weatherRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.weatherTemp
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.042
                    color: root.pipColor
                }

                Item {
                    width: root.height * 0.048
                    height: root.height * 0.048
                    anchors.verticalCenter: parent.verticalCenter
                    Image {
                        id: wRaw
                        anchors.fill: parent
                        source: root.imgDir + root.weatherIcon
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }
                    ColorOverlay { anchors.fill: wRaw; source: wRaw; color: root.pipColor }
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                enabled: !displayAmbient
                onClicked: root.launchApp("asteroid-simpleweather")
            }
        }

        // Top horizontal bracket line under upperRow
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: root.pipColor; opacity: 0.85 }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: 6; color: root.pipColor; opacity: 0.85 }
        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: 6; color: root.pipColor; opacity: 0.85 }
    }

    // --- 4. Center Hero: [SUN/28] | Stacked HH/MM + sec | Animated Vault Boy | [Heart/Batt] ---
    Item {
        id: heroArea
        width: parent.width * 0.90
        height: parent.height * 0.44
        anchors.top: upperRow.bottom
        anchors.topMargin: parent.height * 0.015
        anchors.horizontalCenter: parent.horizontalCenter

        // FAR LEFT: [ SUN / 28 ] vertical bracket
        Item {
            id: leftDateCol
            width: parent.width * 0.16
            height: parent.height * 0.72
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            opacity: displayAmbient ? 0.55 : 1.0

            // Left vertical bracket
            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1.5; color: root.pipColor; opacity: 0.8 }
            Rectangle { anchors.left: parent.left; anchors.top: parent.top; width: 6; height: 1.5; color: root.pipColor; opacity: 0.8 }
            Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; width: 6; height: 1.5; color: root.pipColor; opacity: 0.8 }

            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 3
                spacing: 4

                // Inverted Day-of-Week pill (SUN)
                Rectangle {
                    width: root.width * 0.115
                    height: root.height * 0.070
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: root.pipColor
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatDate(wallClock.time, "ddd").toUpperCase()
                        font.family: pipFont.name
                        font.pixelSize: root.height * 0.048
                        font.bold: true
                        color: "#000000"
                    }
                }

                // Day Number (28)
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.twoDigits(wallClock.time.getDate())
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.072
                    color: root.pipColor
                }

                // Thick accent bar under date
                Rectangle {
                    width: root.width * 0.115
                    height: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: root.pipColor
                }
            }

            // Tap Date -> open Calendar app!
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                enabled: !displayAmbient
                onClicked: root.launchApp("asteroid-calendar")
            }
        }

        // CENTER-LEFT: STACKED HUGE HH / MM + underlined seconds
        Item {
            id: stackedClock
            width: parent.width * 0.34
            height: parent.height
            anchors.left: leftDateCol.right
            anchors.leftMargin: parent.width * 0.02

            Column {
                anchors.centerIn: parent
                spacing: -root.height * 0.035

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        var h = wallClock.time.getHours()
                        if (use12H.value) {
                            h = h % 12
                            if (h === 0) h = 12
                        }
                        return root.twoDigits(h)
                    }
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.215
                    color: root.pipColor
                    opacity: displayAmbient ? 0.80 : 1.0
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.twoDigits(wallClock.time.getMinutes())
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.215
                    color: root.pipColor
                    opacity: displayAmbient ? 0.80 : 1.0
                }
            }

            // Small underlined seconds tucked beside minutes
            Column {
                visible: !displayAmbient
                anchors.right: parent.right
                anchors.rightMargin: -root.width * 0.03
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.height * 0.035
                spacing: 2

                Text {
                    text: root.twoDigits(wallClock.time.getSeconds())
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.056
                    color: root.pipColor
                }
                Rectangle {
                    width: parent.width
                    height: 2
                    color: root.pipColor
                }
            }
        }

        // CENTER-RIGHT: Animated Vault Boy (tap to replay or cycle animation!)
        Item {
            id: vbBox
            width: parent.width * 0.34
            height: parent.height * 0.94
            anchors.left: stackedClock.right
            anchors.leftMargin: parent.width * 0.01
            anchors.verticalCenter: parent.verticalCenter
            opacity: displayAmbient ? 0.28 : 1.0

            Image {
                id: vbRaw
                anchors.fill: parent
                source: root.imgDir + "vb_" + root.animSets[root.activeAnimIdx].tag + "_" + root.vbFrame + ".png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                visible: false
            }
            ColorOverlay {
                anchors.fill: vbRaw
                source: vbRaw
                color: root.pipColor
            }

            MouseArea {
                anchors.fill: parent
                enabled: !displayAmbient
                onClicked: {
                    if (root.animMode === 0 || root.animMode === 1) {
                        root.triggerRandomAnim()
                    } else {
                        root.vbFrame = 0
                        root.animPlaying = true
                    }
                }
            }
        }

        // FAR RIGHT: Right vertical bracket + Heart/Status Box
        Item {
            id: rightCol
            width: parent.width * 0.13
            height: parent.height * 0.72
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            opacity: displayAmbient ? 0.45 : 1.0

            // Right vertical bracket
            Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1.5; color: root.pipColor; opacity: 0.8 }
            Rectangle { anchors.right: parent.right; anchors.top: parent.top; width: 6; height: 1.5; color: root.pipColor; opacity: 0.8 }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 6; height: 1.5; color: root.pipColor; opacity: 0.8 }

            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -3
                spacing: 4

                Rectangle {
                    width: root.width * 0.088
                    height: root.width * 0.088
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: root.pipColor
                    Item {
                        anchors.centerIn: parent
                        width: parent.width * 0.72
                        height: parent.height * 0.72
                        Image {
                            id: heartRaw
                            anchors.fill: parent
                            source: root.imgDir + "heart.png"
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: false
                        }
                        ColorOverlay {
                            anchors.fill: heartRaw
                            source: heartRaw
                            color: "#000000"
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.lastBpm
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.044
                    color: root.pipColor
                }
            }

            // Tap Heart -> open Heart Rate Monitor!
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                enabled: !displayAmbient
                onClicked: root.launchApp("asteroid-hrm")
            }
        }
    }

    // --- 5. Lower PWR Bar: [ ⚡ PWR ] [ ████░░░  65% ] ---
    Item {
        id: pwrRow
        width: parent.width * 0.66
        height: parent.height * 0.095
        anchors.top: heroArea.bottom
        anchors.topMargin: parent.height * 0.012
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: displayAmbient ? 0.50 : 1.0

        Row {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height * 0.76
            spacing: 6

            // Left: ⚡ PWR box
            Rectangle {
                width: parent.width * 0.28
                height: parent.height
                color: displayAmbient ? "transparent" : Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.16)

                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Item {
                        width: root.height * 0.036
                        height: root.height * 0.036
                        anchors.verticalCenter: parent.verticalCenter
                        Image { id: boltRaw; anchors.fill: parent; source: root.imgDir + "bolt.png"; fillMode: Image.PreserveAspectFit; visible: false }
                        ColorOverlay { anchors.fill: boltRaw; source: boltRaw; color: root.pipColor }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "PWR"
                        font.family: pipFont.name
                        font.pixelSize: root.height * 0.044
                        color: root.pipColor
                    }
                }
            }

            // Right: Segmented Bar + %
            Rectangle {
                width: parent.width * 0.69
                height: parent.height
                color: displayAmbient ? "transparent" : Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.16)

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 6

                    Rectangle {
                        width: parent.width * 0.58
                        height: parent.height * 0.44
                        anchors.verticalCenter: parent.verticalCenter
                        color: "transparent"
                        border.color: root.pipColor
                        border.width: 1.5

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 1.5
                            width: Math.max(0, (parent.width - 3) * (batteryLevel.percent / 100.0))
                            color: root.pipColor
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: batteryLevel.percent + "%"
                        font.family: pipFont.name
                        font.pixelSize: root.height * 0.044
                        color: root.pipColor
                    }
                }
            }
        }

        // Bottom horizontal bracket line
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: root.pipColor; opacity: 0.85 }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; width: 2; height: 6; color: root.pipColor; opacity: 0.85 }
        Rectangle { anchors.bottom: parent.bottom; anchors.right: parent.right; width: 2; height: 6; color: root.pipColor; opacity: 0.85 }
    }

    // --- 6. Bottom Footer Banner (tap to open Pip-Boy Settings!) ---
    Item {
        id: footerBanner
        width: parent.width * 0.56
        height: parent.height * 0.115
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.025
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: displayAmbient ? 0.35 : 1.0

        Rectangle {
            anchors.fill: parent
            color: displayAmbient ? "transparent" : Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.14)

            Rectangle { width: 5; height: 5; color: root.pipColor; anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter }
            Rectangle { width: 5; height: 5; color: root.pipColor; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter }

            Image {
                id: footerLogoRaw
                anchors.centerIn: parent
                width: parent.width * 0.56
                height: parent.height * 0.68
                source: root.imgDir + "footer_" + (root.footerIdx + 1) + ".png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                visible: false
            }
            ColorOverlay {
                anchors.fill: footerLogoRaw
                source: footerLogoRaw
                color: root.pipColor
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: !displayAmbient
            onClicked: root.settingsOpen = true
        }
    }

    // --- 7. Subtle CRT Scanlines Overlay ---
    Canvas {
        anchors.fill: parent
        visible: !displayAmbient && root.showScanlines && !root.settingsOpen
        opacity: 0.18
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = "#000000"
            for (var y = 0; y < height; y += 3) {
                ctx.fillRect(0, y, width, 1.2)
            }
        }
    }
    } // end activeFace

    // --- 7b. Minimal Glowing CRT/LCD Always-On Display (AOD) ---
    Item {
        id: aodFace
        anchors.fill: parent
        visible: displayAmbient

        Rectangle {
            anchors.fill: parent
            color: "#000000"
        }

        Item {
            id: aodClockWrap
            anchors.centerIn: parent
            width: aodTimeText.implicitWidth + 40
            height: aodTimeText.implicitHeight + 40

            Text {
                id: aodTimeText
                anchors.centerIn: parent
                text: {
                    var h = wallClock.time.getHours()
                    if (use12H.value) {
                        h = h % 12
                        if (h === 0) h = 12
                    }
                    return root.twoDigits(h) + ":" + root.twoDigits(wallClock.time.getMinutes())
                }
                font.family: pipFont.name
                font.pixelSize: root.height * 0.25
                font.letterSpacing: 3
                color: Qt.lighter(root.pipColor, 1.32)
            }

            Glow {
                anchors.fill: aodTimeText
                source: aodTimeText
                radius: 16
                samples: 25
                spread: 0.24
                color: root.pipColor
                opacity: 0.85
            }
        }
    }

    // --- 8. Built-in Pip-Boy Settings Overlay (Single-screen, no scroll needed) ---
    Rectangle {
        visible: root.settingsOpen && !displayAmbient
        anchors.fill: parent
        color: "#F5040D04"
        z: 50

        // Catch background taps so nothing behind triggers
        MouseArea { anchors.fill: parent }

        Column {
            anchors.centerIn: parent
            width: parent.width * 0.78
            spacing: root.height * 0.014

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "PIP-BOY CONFIG"
                font.family: pipFont.name
                font.pixelSize: root.height * 0.046
                color: root.pipColor
            }

            Repeater {
                model: ["color", "anim", "loop", "footer", "scan", "unit"]
                delegate: Rectangle {
                    readonly property string optId: modelData
                    readonly property string optLabel: {
                        if (optId === "color") return "COLOR"
                        if (optId === "anim") return "ANIMATION"
                        if (optId === "loop") return "PLAY"
                        if (optId === "footer") return "FOOTER"
                        if (optId === "scan") return "CRT"
                        return "TEMP"
                    }
                    readonly property string optVal: {
                        if (optId === "color") return root.palettes[root.colorIdx].name
                        if (optId === "anim") return root.animModeNames[root.animMode]
                        if (optId === "loop") return root.loopAnim ? "LOOP" : "ON WAKE"
                        if (optId === "footer") return root.footerNames[root.footerIdx]
                        if (optId === "scan") return root.showScanlines ? "ON" : "OFF"
                        return root.useFahrenheit ? "°F" : "°C"
                    }

                    width: parent.width
                    height: root.height * 0.088
                    color: optArea.pressed ? Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.35) : Qt.rgba(root.pipColor.r, root.pipColor.g, root.pipColor.b, 0.14)
                    border.color: root.pipColor
                    border.width: 1

                    Text {
                        anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        text: optLabel
                        font.family: pipFont.name
                        font.pixelSize: root.height * 0.038
                        color: root.pipColor
                    }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        text: optVal + " ›"
                        font.family: pipFont.name
                        font.pixelSize: root.height * 0.038
                        font.bold: true
                        color: root.pipColor
                    }

                    MouseArea {
                        id: optArea
                        anchors.fill: parent
                        onClicked: {
                            if (optId === "color") {
                                root.colorIdx = (root.colorIdx + 1) % root.palettes.length
                                root.saveCfg("colorIdx", root.colorIdx)
                            } else if (optId === "anim") {
                                var nextMode = (root.animMode + 1) % root.animModeNames.length
                                root.playingBreakAnim = false
                                root.vbFrame = 0
                                root.activeAnimIdx = root.targetAnimIdxForMode(nextMode)
                                root.animMode = nextMode
                                root.animPlaying = true
                                root.saveCfg("animMode", nextMode)
                                if (nextMode === 1) root.scheduleNextRandom()
                                else randomBreakTimer.stop()
                            } else if (optId === "loop") {
                                root.loopAnim = !root.loopAnim
                                root.saveCfg("loopAnim", root.loopAnim)
                            } else if (optId === "footer") {
                                root.footerIdx = (root.footerIdx + 1) % root.footerNames.length
                                root.saveCfg("footerIdx", root.footerIdx)
                            } else if (optId === "scan") {
                                root.showScanlines = !root.showScanlines
                                root.saveCfg("showScanlines", root.showScanlines)
                            } else if (optId === "unit") {
                                root.useFahrenheit = !root.useFahrenheit
                                root.saveCfg("useFahrenheit", root.useFahrenheit)
                                root.fetchWeather()
                            }
                        }
                    }
                }
            }

            // Always-visible DONE / CLOSE button
            Rectangle {
                width: parent.width * 0.62
                height: root.height * 0.095
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.pipColor
                Text {
                    anchors.centerIn: parent
                    text: "✕  CLOSE"
                    font.family: pipFont.name
                    font.pixelSize: root.height * 0.044
                    font.bold: true
                    color: "#000000"
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.settingsOpen = false
                }
            }
        }
    }
}
