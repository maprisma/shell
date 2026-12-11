import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import QtQuick.Effects
import qs.services
import "../BarModel.js" as M

// One tray icon (a StatusNotifierItem): left activates (or opens the menu of
// a menu-only item), middle is the secondary action, right opens the menu.
// For Maprisma LLM Monitor while a model is loaded, the GPU memory (and context
// fill, coloured by level, pulsing while generating) is shown beside the chip.
Item {
    id: root
    property var item
    property var window
    readonly property string ghostText: ""
    readonly property string ghostIcon: item ? item.icon : ""

    signal clicked(int button, real x, real y)
    signal wheel(var event)

    implicitWidth: barLabel !== "" ? Math.max(30, content.implicitWidth + 14) : 30
    implicitHeight: Settings.height

    // The menu in the bar's own colours (TrayMenu), centred under the icon.
    function menu(x) {
        if (root.item && root.item.hasMenu && root.window && root.window.trayMenu) {
            var p = root.mapToItem(null, root.width / 2, 0)
            root.window.trayMenu.show(root.item, p.x)
        }
    }

    onClicked: (button, x) => {
        if (!root.item) return
        if (button === Qt.RightButton || (button === Qt.LeftButton && root.item.onlyMenu))
            menu(x)
        else if (button === Qt.MiddleButton)
            root.item.secondaryActivate()
        else
            root.item.activate()
    }
    onWheel: (event) => {
        // The raw wheel delta (120 a notch), as other tray hosts send it.
        if (!root.item) return
        var horizontal = event.angleDelta.x !== 0 && event.angleDelta.y === 0
        var delta = horizontal ? event.angleDelta.x : event.angleDelta.y
        if (delta !== 0) root.item.scroll(delta, horizontal)
    }

    // Symbolic icons take the bar's text colour, as GTK draws them; others keep theirs.
    readonly property bool symbolic: !!(item && /-symbolic(\?|$)/.test(String(item.icon)))
    // A Maprisma "-active-symbolic" icon (lights lit, model loaded, captions running …) takes
    // the theme accent instead, as Plasma draws an SVG's ColorScheme-Highlight class and COSMIC
    // its accent colour; every Maprisma app is "on" in this same colour.
    readonly property bool active: !!(item && /-active-symbolic(\?|$)/.test(String(item.icon)))

    // Maprisma LLM Monitor: GPU VRAM + optional context % from tooltipDescription, matching Omarchy's bar.
    readonly property var llm: M.llmBarState(item ? item.id : "", active, item ? item.tooltipDescription : "")
    readonly property string barLabel: llm.text
    readonly property real contextFraction: llm.contextFraction
    readonly property bool busy: !!(item && barLabel !== "" && item.status === Status.NeedsAttention)
    // Context level: green < 50 % <= yellow < 75 % <= orange < 90 % <= red; accent when unknown.
    readonly property color levelColor: contextFraction < 0 ? Settings.primary
        : contextFraction >= 0.9 ? "#db6c4f"
        : contextFraction >= 0.75 ? "#e09355"
        : contextFraction >= 0.5 ? "#d9ab5e"
        : "#9cba64"

    property real glow: 0
    SequentialAnimation on glow {
        running: root.busy
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 650; easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) root.glow = 0
    }
    readonly property color activeColor: barLabel !== ""
        ? Qt.tint(levelColor, Qt.rgba(Settings.text.r, Settings.text.g, Settings.text.b, glow * 0.75))
        : Settings.primary

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 5

        IconImage {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 16
            source: root.item ? root.item.icon : ""
            layer.enabled: root.symbolic
            layer.effect: MultiEffect {
                brightness: 1
                colorization: 1
                colorizationColor: root.active ? root.activeColor : Settings.text
            }
        }

        Text {
            visible: root.barLabel !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.barLabel
            color: root.activeColor
            font.family: Settings.font
            font.pixelSize: Settings.px(12)
        }
    }

    // Context fill under the chip: grows with the tokens in use, coloured by level.
    Rectangle {
        visible: root.contextFraction >= 0
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        x: 6
        width: Math.max(0, (parent.width - 2 * x) * Math.max(0.03, root.contextFraction))
        height: 2
        radius: 1
        color: root.levelColor
        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 400 } }
    }
}
