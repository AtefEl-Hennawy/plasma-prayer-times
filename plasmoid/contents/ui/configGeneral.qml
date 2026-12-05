import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property string cfg_locationMode: "coordinates"
    property alias cfg_city: cityField.text
    property alias cfg_country: countryField.text
    property alias cfg_state: stateField.text
    property alias cfg_latitude: latitudeField.text
    property alias cfg_longitude: longitudeField.text
    property alias cfg_method: methodField.text
    property alias cfg_school: schoolSelect.currentIndex
    property alias cfg_midnightMode: midnightSelect.currentIndex
    property alias cfg_hijriOffsetDays: offsetSpin.value
    property alias cfg_beforeMinutes: beforeSpin.value
    property alias cfg_afterMinutes: afterSpin.value
    property alias cfg_use24Hour: timeFormat.checked

    Kirigami.FormLayout {
        Controls.Label {
            Kirigami.FormData.isSection: true
            text: "Location · AlAdhan"
        }
        Controls.ComboBox {
            Kirigami.FormData.label: "Location mode:"
            model: ["Coordinates", "City"]
            currentIndex: page.cfg_locationMode === "city" ? 1 : 0
            onActivated: page.cfg_locationMode = currentIndex === 1 ? "city" : "coordinates"
        }
        Controls.TextField {
            id: cityField
            Kirigami.FormData.label: "City:"
            placeholderText: "Cairo"
        }
        Controls.TextField {
            id: countryField
            Kirigami.FormData.label: "Country:"
            placeholderText: "Egypt"
        }
        Controls.TextField {
            id: stateField
            Kirigami.FormData.label: "State (optional):"
        }
        Controls.TextField {
            id: latitudeField
            Kirigami.FormData.label: "Latitude:"
            placeholderText: "29.9711838"
        }
        Controls.TextField {
            id: longitudeField
            Kirigami.FormData.label: "Longitude:"
            placeholderText: "31.2752086"
        }
        Controls.Label {
            text: "Only the selected location mode is used. Your computer's timezone must match this location."
            wrapMode: Text.WordWrap
            Layout.maximumWidth: 380
            font.pointSize: 9
        }
        Controls.Label {
            Kirigami.FormData.isSection: true
            text: "Prayer calculation"
        }
        Controls.TextField {
            id: methodField
            Kirigami.FormData.label: "AlAdhan method:"
            placeholderText: "auto (or numeric method ID)"
        }
        Controls.ComboBox {
            id: schoolSelect
            Kirigami.FormData.label: "Asr school:"
            model: ["Standard · Shafi / Maliki / Hanbali (0)", "Hanafi (1)"]
        }
        Controls.ComboBox {
            id: midnightSelect
            Kirigami.FormData.label: "Midnight mode:"
            model: ["Standard (0)", "Jafari (1)"]
        }
        Controls.SpinBox {
            id: offsetSpin
            Kirigami.FormData.label: "Hijri correction (days):"
            from: -2
            to: 2
        }
        Controls.Label {
            Kirigami.FormData.isSection: true
            text: "Panel behavior"
        }
        Controls.SpinBox {
            id: beforeSpin
            Kirigami.FormData.label: "Countdown before (min):"
            from: 0
            to: 120
        }
        Controls.SpinBox {
            id: afterSpin
            Kirigami.FormData.label: "Show elapsed after (min):"
            from: 0
            to: 120
        }
        Controls.CheckBox {
            id: timeFormat
            Kirigami.FormData.label: "Clock:"
            text: "Use 24-hour time"
        }
        Controls.Label {
            text: "When windows overlap, the next prayer countdown always wins. Sunrise is information only, not a prayer."
            wrapMode: Text.WordWrap
            Layout.maximumWidth: 380
            font.pointSize: 9
        }
    }
}
