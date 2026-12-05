// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid
import "PrayerLogic.js" as PrayerLogic

PlasmoidItem {
    id: root
    // Compact representation lives in the panel; fullRepresentation is its popup.
    // Panel text is the widget indicator; no icon is drawn.
    Plasmoid.title: "Plasma Prayer Times"
    activationTogglesExpanded: true
    hideOnWindowDeactivate: true

    property var clockNow: new Date()
    property var dayCache: ({})
    property var pending: ({})
    property var attempted: ({})
    property var successfulAt: ({})
    property var errors: ({})
    readonly property string lastError: Object.keys(errors).length
        ? String(errors[Object.keys(errors)[0]]) : ""
    // Breeze-native colors: honor the active Plasma/Kirigami palette instead of
    // painting a second green surface over Plasma's own popup background.
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color secondary: Kirigami.Theme.disabledTextColor
    // Link color is a native foreground accent; highlightColor is intended as
    // a selected-area background, not as text over an unpainted popup.
    readonly property color accent: Kirigami.Theme.linkColor
    readonly property color line: Qt.tint(Kirigami.Theme.backgroundColor,
        Qt.rgba(ink.r, ink.g, ink.b, 0.14))

    readonly property string configSignature: [
        Plasmoid.configuration.locationMode, Plasmoid.configuration.city,
        Plasmoid.configuration.country, Plasmoid.configuration.state,
        Plasmoid.configuration.latitude, Plasmoid.configuration.longitude,
        Plasmoid.configuration.method, Plasmoid.configuration.school,
        Plasmoid.configuration.midnightMode
    ].join("|")
    readonly property var apiConfig: ({
        mode: Plasmoid.configuration.locationMode,
        city: String(Plasmoid.configuration.city || "").trim(),
        country: String(Plasmoid.configuration.country || "").trim(),
        state: String(Plasmoid.configuration.state || "").trim(),
        latitude: String(Plasmoid.configuration.latitude || "").trim(),
        longitude: String(Plasmoid.configuration.longitude || "").trim(),
        method: String(Plasmoid.configuration.method || "").trim() || "auto",
        school: Plasmoid.configuration.school,
        midnightMode: Plasmoid.configuration.midnightMode
    })
    readonly property var display: PrayerLogic.view(
        dayCache, clockNow, Plasmoid.configuration.hijriOffsetDays,
        Plasmoid.configuration.beforeMinutes, Plasmoid.configuration.afterMinutes)
    readonly property var active: display.state
    readonly property string activeName: active.displayName
    readonly property string activeTime: active.event
        ? PrayerLogic.formatTime(active.event.ts, Plasmoid.configuration.use24Hour) : "—"
    // The small panel pill and its hover can additionally display the next
    // Sunrise or calculated Midnight. The expanded popup remains prayer-only.
    readonly property var compactActive: PrayerLogic.compactState(
        dayCache, clockNow, Plasmoid.configuration.beforeMinutes,
        Plasmoid.configuration.afterMinutes)
    readonly property string compactName: compactActive.displayName
    readonly property string compactTime: compactActive.event
        ? PrayerLogic.formatTime(compactActive.event.ts, Plasmoid.configuration.use24Hour) : "—"
    readonly property string panelValue: compactActive.mode === "scheduled"
        ? compactTime : compactActive.short
    readonly property var compactNext: compactActive.next
    readonly property string compactNextName: compactNext
        ? PrayerLogic.label(compactNext.name, compactNext.ts) : "Prayers"
    readonly property string compactNextTime: compactNext
        ? PrayerLogic.formatTime(compactNext.ts, Plasmoid.configuration.use24Hour) : "—"
    readonly property string compactCountdown: PrayerLogic.countdownText(compactNext, clockNow.getTime())
    // The popup always focuses on the NEXT of the five prayers.
    readonly property var nextPrayer: active.next
    readonly property var previousPrayer: active.previous
    readonly property string nextPrayerName: nextPrayer
        ? PrayerLogic.label(nextPrayer.name, nextPrayer.ts) : "Prayers"
    readonly property string nextPrayerTime: nextPrayer
        ? PrayerLogic.formatTime(nextPrayer.ts, Plasmoid.configuration.use24Hour) : "—"
    readonly property string nextCountdown: PrayerLogic.countdownText(nextPrayer, clockNow.getTime())
    readonly property string sincePrevious: PrayerLogic.elapsedText(previousPrayer, clockNow.getTime())
    readonly property string hijriEnglish: PrayerLogic.hijriText(display.hijri, false)
    readonly property string hijriArabic: PrayerLogic.hijriText(display.hijri, true)
    readonly property string locationName: Plasmoid.configuration.locationMode === "city"
        ? Plasmoid.configuration.city : Plasmoid.configuration.city + " · coordinates"

    // Hover stays three lines and follows the same event as the compact pill.
    toolTipMainText: compactNext ? compactNextName + " · " + compactNextTime : "Prayers · Loading"
    toolTipSubText: compactCountdown + "\n" + hijriEnglish

    function resetAndFetch() {
        root.dayCache = ({});
        root.pending = ({});
        root.attempted = ({});
        root.successfulAt = ({});
        root.errors = ({});
        fetchNeeded();
    }
    function fetchNeeded() {
        var now = new Date();
        var required = ({});
        for (var shift = -1; shift <= 1; ++shift)
            required[PrayerLogic.iso(PrayerLogic.offsetDate(now, shift))] = true;
        // Offset applies to the Hijri display date, even across Maghrib.
        var offset = Number(Plasmoid.configuration.hijriOffsetDays);
        required[PrayerLogic.iso(PrayerLogic.offsetDate(now, offset))] = true;
        required[PrayerLogic.iso(PrayerLogic.offsetDate(now, offset + 1))] = true;
        for (var date in required) fetchDate(date);
    }
    function fetchDate(date) {
        var now = Date.now();
        if (root.pending[date]) return;
        var lastAttempt = Number(root.attempted[date] || 0);
        // Successful days refresh every six hours; errors back off 5 minutes.
        var success = Number(root.successfulAt[date] || 0);
        if (success && now - success < 6 * 3600000) return;
        if (lastAttempt && now - lastAttempt < 5 * 60000) return;
        var url;
        try { url = PrayerLogic.urlFor(date, root.apiConfig); }
        catch (e) {
            var bad = Object.assign({}, root.errors);
            bad[date] = String(e.message || e);
            root.errors = bad;
            return;
        }
        var generation = root.configSignature;
        var newAttempts = Object.assign({}, root.attempted);
        newAttempts[date] = now;
        root.attempted = newAttempts;
        var newPending = Object.assign({}, root.pending);
        newPending[date] = true;
        root.pending = newPending;
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (generation !== root.configSignature) return; // stale location response
            var pendingNext = Object.assign({}, root.pending);
            delete pendingNext[date];
            root.pending = pendingNext;
            try {
                if (xhr.status !== 200) throw new Error("AlAdhan HTTP " + xhr.status);
                var parsed = PrayerLogic.normalize(JSON.parse(xhr.responseText));
                var next = Object.assign({}, root.dayCache);
                next[date] = parsed;
                root.dayCache = next;
                var successful = Object.assign({}, root.successfulAt);
                successful[date] = Date.now();
                root.successfulAt = successful;
                var errorsAfterSuccess = Object.assign({}, root.errors);
                delete errorsAfterSuccess[date];
                root.errors = errorsAfterSuccess;
            } catch (e) {
                var errorsAfterFailure = Object.assign({}, root.errors);
                errorsAfterFailure[date] = String(e.message || e);
                root.errors = errorsAfterFailure;
                // Retry after the failure cooldown, not after a successful TTL.
                var retry = Object.assign({}, root.attempted);
                retry[date] = Date.now();
                root.attempted = retry;
            }
        };
        try {
            xhr.open("GET", url);
            xhr.send();
        } catch (e) {
            var pendingAfterError = Object.assign({}, root.pending);
            delete pendingAfterError[date];
            root.pending = pendingAfterError;
            var errorsAfterError = Object.assign({}, root.errors);
            errorsAfterError[date] = String(e.message || e);
            root.errors = errorsAfterError;
        }
    }

    onConfigSignatureChanged: resetAndFetch()
    onClockNowChanged: fetchNeeded()
    onExpandedChanged: { if (expanded) fetchNeeded(); }
    Component.onCompleted: fetchNeeded()
    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: root.clockNow = new Date()
    }

    compactRepresentation: Item {
        id: compact
        // Size to the label, not to a fixed chip. Anchoring a single Text item
        // also keeps the complete prayer/time string optically centered.
        implicitWidth: Math.max(88, panelText.implicitWidth + 16)
        implicitHeight: 32
        Layout.preferredWidth: implicitWidth
        Layout.minimumWidth: implicitWidth
        Layout.preferredHeight: implicitHeight

        // PlasmaComponents.Label takes its foreground from the panel's native
        // color scope, including transparent panels and theme changes.
        PlasmaComponents.Label {
            id: panelText
            anchors.centerIn: parent
            text: root.compactName + "  " + root.panelValue
            font.pixelSize: 12
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: expandedView
        implicitWidth: 364
        implicitHeight: 570
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        // The popup already has a native Plasma surface and rounded edges.
        // Avoid an inset card or a second border inside that surface.
        Column {
            id: content
            anchors.fill: parent
            anchors.margins: 20
            spacing: 0

            Item {
                width: parent.width
                height: 49
                Text {
                    text: "Prayer times"
                    anchors.left: parent.left
                    anchors.top: parent.top
                    color: root.ink
                    font.family: "Noto Serif"
                    font.pixelSize: 25
                    font.weight: Font.Normal
                }
                Text {
                    text: "⌖ " + root.locationName
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    color: root.secondary
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    width: parent.width - 35
                }
                Text {
                    text: "⚙"
                    anchors.right: parent.right
                    anchors.top: parent.top
                    color: root.secondary
                    font.pixelSize: 19
                    Accessible.name: "Configure prayer times"
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -7
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }
            }
            Item { width: 1; height: 14 }
            Item {
                width: parent.width
                height: 56
                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: Qt.formatDate(root.clockNow, "d MMMM yyyy")
                    color: root.ink
                    font.family: "Noto Serif"
                    font.pixelSize: 15
                }
                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: 23
                    text: Qt.formatDate(root.clockNow, "dddd")
                    color: root.secondary
                    font.pixelSize: 10
                }
                Text {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    text: root.hijriEnglish
                    color: root.secondary
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                }
                Text {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 23
                    text: root.display.hijri ? root.hijriArabic : ""
                    color: root.secondary
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignRight
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: root.line
                }
            }
            Item {
                width: parent.width
                height: 122
                Text {
                    id: eyebrow
                    anchors.top: parent.top
                    anchors.topMargin: 17
                    text: root.active.mode === "countdown" ? "●  APPROACHING PRAYER"
                          : "●  NEXT PRAYER"
                    color: root.accent
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1.0
                }
                Row {
                    anchors.top: eyebrow.bottom
                    anchors.topMargin: 8
                    spacing: 10
                    Text {
                        text: root.nextPrayerName
                        color: root.ink
                        font.family: "Noto Serif"
                        font.pixelSize: 35
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.nextPrayerTime
                        color: root.secondary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }
                // One quiet line: prominent countdown, muted elapsed time.
                Row {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 17
                    spacing: 9
                    Text {
                        text: root.nextCountdown
                        color: root.ink
                        opacity: 0.75
                        font.pixelSize: 11
                    }
                    Text {
                        visible: root.sincePrevious.length > 0
                        text: "·"
                        color: root.secondary
                        font.pixelSize: 11
                    }
                    Text {
                        visible: root.sincePrevious.length > 0
                        text: root.sincePrevious
                        color: root.secondary
                        font.pixelSize: 11
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: root.line }
            }
            Item {
                width: parent.width
                height: 37
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "PRAYER SCHEDULE"
                    color: root.secondary
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    font.weight: Font.Bold
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Local time"
                    color: root.secondary
                    font.pixelSize: 10
                }
            }
            Repeater {
                model: root.display.rows
                delegate: Item {
                    id: prayerRow
                    required property var modelData
                    width: content.width
                    height: 30
                    readonly property bool current: modelData.active
                    Rectangle {
                        visible: prayerRow.current
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4; height: 4; radius: 2
                        color: root.accent
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: prayerRow.current ? 12 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: prayerRow.modelData.name
                        color: prayerRow.current ? root.accent
                             : (prayerRow.modelData.key === "Sunrise" ||
                                prayerRow.modelData.key === "Midnight") ? root.secondary : root.ink
                        font.pixelSize: 12
                        font.weight: prayerRow.current ? Font.Bold : Font.Normal
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: PrayerLogic.formatTime(prayerRow.modelData.ts, Plasmoid.configuration.use24Hour)
                        color: prayerRow.current ? root.accent
                             : (prayerRow.modelData.key === "Sunrise" ||
                                prayerRow.modelData.key === "Midnight") ? root.secondary : root.ink
                        font.pixelSize: 12
                        font.weight: prayerRow.current ? Font.Bold : Font.DemiBold
                    }
                }
            }
            Item { width: 1; height: 9 }
            Item {
                width: parent.width
                height: 27
                Text {
                    anchors.left: parent.left
                    text: root.lastError ? "Connection issue · retrying" : "AlAdhan · " + Plasmoid.configuration.method
                    color: root.secondary
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    width: parent.width - 104
                }
                Text {
                    anchors.right: parent.right
                    text: root.display.rollover ? "Hijri day +1 at Maghrib" : "Hijri at Maghrib"
                    color: root.secondary
                    font.pixelSize: 9
                }
            }
        }
    }
}
