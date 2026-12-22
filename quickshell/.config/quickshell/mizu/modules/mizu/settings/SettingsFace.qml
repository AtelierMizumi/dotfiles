import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 Master-Detail Settings (landscape 1659x760 inside OnePlus 13).
// Left rail: search bar + grouped rounded category cards with solid circular icon badges.
// Right pane: active sub-page with grouped cards, Light/Dark preview, per-monitor brightness,
// and unified long-press / right-click context menu overlay + copy toast.
Item {
    id: face

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark
    readonly property bool classicPanel: true

    width: 1440
    height: 760

    property var source: null
    property var notificationSource: null
    property string screenName: ""
    property string clockText: "00:00AM"
    property string dateText: "Sun, 20 Sep"

    property real screenInset: 26
    property real cornerRadius: 54
    property real renderScale: 1
    property bool active: true
    property bool calm: true

    signal closeRequested()
    signal searchLeft()

    readonly property color backdropColor: SettingsLook.canvas(face.dark)

    // Grouped ColorOS 17 category catalog (preserves all 7 existing page IDs + adds "display").
    readonly property var pages: [
        { id: "quick",      group: 0, icon: "instant_mix",     badge: SettingsLook.badge("quick"),      label: "Quick",                title: "Quick",                sub: "Most-used controls and phone model" },
        { id: "display",    group: 0, icon: "light_mode",      badge: SettingsLook.badge("display"),    label: "Display & brightness", title: "Display & brightness", sub: "Theme mode, per-monitor brightness and scale" },
        { id: "appearance", group: 0, icon: "palette",         badge: SettingsLook.badge("appearance"), label: "Appearance",           title: "Appearance",           sub: "Wallpaper, scheme, accent and contrast" },
        { id: "bar",        group: 1, icon: "toast",           badge: SettingsLook.badge("bar"),        label: "Bar",                  title: "Bar",                  sub: "Position, style, modules and size" },
        { id: "desktop",    group: 1, icon: "desktop_windows", badge: SettingsLook.badge("desktop"),    label: "Desktop",              title: "Desktop",              sub: "Wallpaper, widgets and Live2D" },
        { id: "general",    group: 1, icon: "tune",            badge: SettingsLook.badge("general"),    label: "General",              title: "General",              sub: "Language, alerts, weather, phone and lock" },
        { id: "niri",       group: 1, icon: "grid_view",       badge: SettingsLook.badge("niri"),       label: "Niri",                 title: "Niri",                 sub: "Outputs, workspaces and config file" },
        { id: "about",      group: 2, icon: "info",            badge: SettingsLook.badge("about"),      label: "About",                title: "About",                sub: "Shell info, defaults and credits" }
    ]

    property int pageIndex: 0
    property var visited: pages.map((page, i) => i === 0)

    function visit(i) {
        if (i < 0 || i >= pages.length || visited[i])
            return
        const v = visited.slice()
        v[i] = true
        visited = v
    }

    function go(i) {
        pageIndex = Math.max(0, Math.min(pages.length - 1, i))
        visit(pageIndex)
        if (searching)
            clearSearch()
    }

    function goTo(id) {
        const i = pages.findIndex(p => p.id === id)
        if (i >= 0)
            go(i)
    }

    function showHub() {
        searchField.focus = false
    }

    function step(d) {
        go(pageIndex + d)
    }

    function remember() {
        SettingsService.set("settings.page", pages[pageIndex].id)
    }

    function restorePage() {
        const saved = SettingsService.get("settings.page")
        const i = pages.findIndex(p => p.id === saved)
        if (i >= 0)
            go(i)
    }

    onPageIndexChanged: {
        visit(pageIndex)
        face.remember()
    }

    Component.onCompleted: {
        if (SettingsService.loaded)
            face.restorePage()
    }

    Connections {
        target: SettingsService
        function onLoadedChanged() {
            if (SettingsService.loaded)
                face.restorePage()
        }
    }

    function scrollPagesToTop() {
        for (let i = 0; i < pageRepeater.count; i++) {
            const slot = pageRepeater.itemAt(i)
            if (slot && slot.item && slot.item.scrollToTop)
                slot.item.scrollToTop()
        }
    }

    onActiveChanged: {
        if (!active) {
            clearSearch()
            contextMenu.hide()
        }
    }

    // Background warmup of unvisited pages once the phone settles.
    Timer {
        interval: 260
        repeat: true
        running: face.active && face.calm
        onTriggered: {
            for (let i = 0; i < face.pages.length; i++) {
                if (!face.visited[i]) {
                    face.visit(i)
                    return
                }
            }
            running = false
        }
    }

    // ===== context menu + clipboard + toast =====
    function openContextMenu(spec, gx, gy) {
        contextMenu.show(spec, gx, gy)
    }

    function showToast(msg) {
        toastText.text = msg
        toast.opacity = 1
        toastTimer.restart()
    }

    Process {
        id: clipProc
        command: ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", ""]
    }

    Timer {
        id: toastTimer
        interval: 1800
        onTriggered: toast.opacity = 0
    }

    // ===== search =====
    property string searchText: ""
    property var results: []
    property int selected: 0
    readonly property bool searching: searchText.trim() !== ""

    function clearSearch() {
        searchField.text = ""
        searchText = ""
        results = []
    }

    function typeIntoSearch(character) {
        searchField.forceActiveFocus()
        if (character && character.length > 0)
            searchField.text += character
    }

    onSearchTextChanged: {
        if (searching) {
            for (let i = 0; i < pages.length; i++)
                visit(i)
        }
        searchTimer.restart()
    }

    Timer {
        id: searchTimer
        interval: 100
        onTriggered: face.rebuildResults()
    }

    function indexItems(node, pageIdx, card, out) {
        const kids = node.children
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            const cardTitle = c.isSectionCard === true ? String(c.title) : card
            if (typeof c.label === "string" && c.label !== "" && c.selected === undefined) {
                out.push({
                    item: c,
                    page: pageIdx,
                    card: cardTitle,
                    label: c.label,
                    icon: typeof c.icon === "string" ? c.icon : "",
                    hay: (c.label + " " + (typeof c.detail === "string" ? c.detail : "") + " "
                        + cardTitle + " " + pages[pageIdx].label).toLowerCase()
                })
            } else if (c.children && c.children.length > 0) {
                indexItems(c, pageIdx, cardTitle, out)
            }
        }
    }

    function rebuildResults() {
        const q = searchText.trim().toLowerCase()
        if (q === "") {
            results = []
            return
        }
        const words = q.split(/\s+/)
        const out = []
        for (let i = 0; i < pageRepeater.count; i++) {
            const slot = pageRepeater.itemAt(i)
            if (!slot || !slot.item || !slot.item.cards)
                continue
            const all = []
            indexItems(slot.item.cards, i, "", all)
            for (const r of all) {
                if (words.every(w => r.hay.indexOf(w) >= 0))
                    out.push(r)
            }
        }
        results = out
        selected = 0
    }

    function openResult(r) {
        const slot = pageRepeater.itemAt(r.page)
        clearSearch()
        go(r.page)
        searchLeft()
        Qt.callLater(() => {
            if (slot && slot.item)
                slot.item.scrollToItem(r.item)
        })
    }

    function scrollToCard(pageId, cardTitle) {
        for (let i = 0; i < pages.length; i++) {
            if (pages[i].id === pageId) {
                go(i)
                Qt.callLater(() => {
                    const slot = pageRepeater.itemAt(i)
                    if (slot && slot.item && slot.item.scrollToCardTitle)
                        slot.item.scrollToCardTitle(cardTitle)
                })
                break
            }
        }
    }

    Keys.onEscapePressed: {
        if (contextMenu.open) {
            contextMenu.hide()
            return
        }
        if (searching) {
            clearSearch()
            searchLeft()
            return
        }
        face.closeRequested()
    }

    // ===== layout geometry =====
    readonly property real safeLeft: 76
    readonly property real railW: 360

    // Base rounded canvas matching OnePlus 13 landscape screen (ClippingRectangle clips the left rail cleanly to the rounded corners).
    ClippingRectangle {
        id: bg
        anchors.fill: parent
        radius: Math.max(0, face.cornerRadius)
        color: SettingsLook.canvas(face.dark)

        // Left rail background
        Rectangle {
            x: 0
            y: 0
            width: face.safeLeft + face.railW + 24
            height: parent.height
            color: SettingsLook.rail(face.dark)

            // Hairline divider between rail and detail pane
            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: SettingsLook.divider(face.dark)
            }
        }

        // ===== LEFT RAIL =====
        Item {
            id: rail
            x: face.safeLeft
            y: 22
            width: face.railW
            height: parent.height - 44

            Row {
                id: railHeader
                width: parent.width
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SettingsLook.t("Settings", "Cài đặt")
                    color: SettingsLook.ink(face.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 28
                    font.weight: Font.Bold
                }

                Item { width: Math.max(8, rail.width - 210); height: 1 }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: face.clockText
                    color: SettingsLook.inkSub(face.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }

            // Pill search box
            Rectangle {
                id: searchBox
                y: 56
                width: parent.width
                height: 42
                radius: 21
                color: SettingsLook.card(face.dark)
                border.width: searchField.activeFocus ? 1.5 : 1
                border.color: searchField.activeFocus ? SettingsLook.accent : SettingsLook.hairline(face.dark)
                antialiasing: true

                MaterialIcon {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: 19
                    color: SettingsLook.inkSub(face.dark)
                }

                TextInput {
                    id: searchField
                    anchors { left: parent.left; leftMargin: 42; right: clearSearchBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    clip: true
                    color: SettingsLook.ink(face.dark)
                    selectionColor: SettingsLook.accent
                    selectedTextColor: SettingsLook.white
                    font.family: SettingsLook.font
                    font.pixelSize: 14
                    onTextChanged: face.searchText = text
                    Keys.onDownPressed: if (face.results.length > 0) face.selected = Math.min(face.results.length - 1, face.selected + 1)
                    Keys.onUpPressed: if (face.results.length > 0) face.selected = Math.max(0, face.selected - 1)
                    Keys.onReturnPressed: {
                        if (face.results.length > 0)
                            face.openResult(face.results[Math.min(face.selected, face.results.length - 1)])
                    }
                    Keys.onEscapePressed: {
                        face.clearSearch()
                        face.searchLeft()
                    }

                    Text {
                        visible: searchField.text === "" && !searchField.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: SettingsLook.t("Search settings", "Tìm kiếm cài đặt")
                        color: SettingsLook.inkFaint(face.dark)
                        font: searchField.font
                    }
                }

                Rectangle {
                    id: clearSearchBtn
                    visible: searchField.text !== ""
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    width: 24
                    height: 24
                    radius: 12
                    color: SettingsLook.pill(face.dark)

                    MaterialIcon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 15
                        color: SettingsLook.inkSub(face.dark)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: face.clearSearch()
                    }
                }
            }

            // Grouped rounded category cards (ColorOS 17 Settings hierarchy)
            Flickable {
                y: 112
                width: parent.width
                height: parent.height - 112
                contentHeight: groupCol.implicitHeight + 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: groupCol
                    width: parent.width
                    spacing: 14

                    Repeater {
                        model: [0, 1, 2]

                        delegate: Rectangle {
                            id: groupCard
                            required property int modelData
                            readonly property var items: face.pages.map((p, idx) => Object.assign({}, p, { idx: idx })).filter(p => p.group === groupCard.modelData)

                            width: groupCol.width
                            implicitHeight: catCol.implicitHeight + 12
                            radius: 20
                            color: SettingsLook.card(face.dark)
                            border.width: 1
                            border.color: SettingsLook.hairline(face.dark)
                            antialiasing: true

                            Column {
                                id: catCol
                                x: 6
                                y: 6
                                width: parent.width - 12
                                spacing: 2

                                Repeater {
                                    model: groupCard.items

                                    delegate: Rectangle {
                                        id: catRow
                                        required property var modelData
                                        readonly property bool isActive: !face.searching && face.pageIndex === modelData.idx

                                        width: catCol.width
                                        height: 50
                                        radius: 14
                                        color: catRow.isActive
                                            ? SettingsLook.cardActive(face.dark)
                                            : (catArea.containsMouse ? SettingsLook.cardHover(face.dark) : "transparent")
                                        antialiasing: true

                                        Behavior on color { ColorAnimation { duration: 110 } }

                                        Rectangle {
                                            x: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 30
                                            height: 30
                                            radius: 15
                                            color: catRow.modelData.badge
                                            antialiasing: true

                                            MaterialIcon {
                                                anchors.centerIn: parent
                                                name: catRow.modelData.icon
                                                size: 17
                                                fill: 1
                                                color: SettingsLook.white
                                            }
                                        }

                                        Text {
                                            x: 52
                                            width: parent.width - 80
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: catRow.modelData.label
                                            color: catRow.isActive ? SettingsLook.accent : SettingsLook.ink(face.dark)
                                            font.family: SettingsLook.font
                                            font.pixelSize: 14
                                            font.weight: catRow.isActive ? Font.DemiBold : Font.Medium
                                        }

                                        MaterialIcon {
                                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                            name: "chevron_right"
                                            size: 18
                                            color: catRow.isActive ? SettingsLook.accent : SettingsLook.inkFaint(face.dark)
                                        }

                                        MouseArea {
                                            id: catArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: face.go(catRow.modelData.idx)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ===== RIGHT DETAIL PANE =====
        Item {
            id: detailPane
            x: face.safeLeft + face.railW + 52
            y: 22
            width: parent.width - x - 34
            height: parent.height - 36

            // Detail header + close button
            Item {
                id: detailHeader
                width: parent.width
                height: 58

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 56
                    spacing: 2

                    Text {
                        text: face.searching
                            ? SettingsLook.t("Search results", "Kết quả tìm kiếm")
                            : face.pages[face.pageIndex].title
                        color: SettingsLook.ink(face.dark)
                        font.family: SettingsLook.font
                        font.pixelSize: 22
                        font.weight: Font.Bold
                    }

                    Text {
                        text: face.searching
                            ? (face.results.length + (face.results.length === 1 ? " match" : " matches"))
                            : face.pages[face.pageIndex].sub
                        color: SettingsLook.inkSub(face.dark)
                        font.family: SettingsLook.font
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 38
                    height: 38
                    radius: 19
                    color: closeArea.containsMouse ? SettingsLook.pillHover(face.dark) : SettingsLook.pill(face.dark)
                    antialiasing: true

                    MaterialIcon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 20
                        color: SettingsLook.ink(face.dark)
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: face.closeRequested()
                    }
                }
            }

            // Active page container
            Item {
                id: pageArea
                y: 66
                width: parent.width
                height: parent.height - 66
                clip: true
                opacity: face.searching ? 0 : 1
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 120 } }

                Repeater {
                    id: pageRepeater
                    model: face.pages

                    delegate: Loader {
                        id: slot
                        required property var modelData
                        required property int index

                        width: pageArea.width
                        height: pageArea.height
                        opacity: slot.index === face.pageIndex ? 1 : 0
                        visible: opacity > 0.01
                        enabled: slot.index === face.pageIndex
                        active: face.visited[slot.index] === true
                        asynchronous: slot.index !== face.pageIndex
                        sourceComponent: face.pageComponents[slot.modelData.id]

                        Behavior on opacity { NumberAnimation { duration: 120 } }

                        onLoaded: {
                            if (face.searching)
                                searchTimer.restart()
                        }
                    }
                }
            }

            // Search results view
            Item {
                id: searchArea
                y: 66
                width: parent.width
                height: parent.height - 66
                clip: true
                opacity: face.searching ? 1 : 0
                visible: opacity > 0.01
                enabled: face.searching

                Behavior on opacity { NumberAnimation { duration: 120 } }

                Text {
                    visible: face.results.length === 0
                    anchors.centerIn: parent
                    text: SettingsLook.t("No matching settings", "Không tìm thấy cài đặt phù hợp")
                    color: SettingsLook.inkSub(face.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 15
                }

                Flickable {
                    anchors.fill: parent
                    contentHeight: resCol.implicitHeight + 24
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: resCol
                        width: parent.width - 14
                        spacing: 8

                        Repeater {
                            model: face.results

                            delegate: Rectangle {
                                id: resRow
                                required property var modelData
                                required property int index

                                width: resCol.width
                                height: 60
                                radius: 16
                                color: resRow.index === face.selected || resArea.containsMouse
                                    ? SettingsLook.cardHover(face.dark)
                                    : SettingsLook.card(face.dark)
                                border.width: 1
                                border.color: resRow.index === face.selected ? SettingsLook.accent : SettingsLook.hairline(face.dark)
                                antialiasing: true

                                Rectangle {
                                    x: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 32
                                    height: 32
                                    radius: 16
                                    color: SettingsLook.pill(face.dark)

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        name: resRow.modelData.icon !== "" ? resRow.modelData.icon : "settings"
                                        size: 18
                                        color: SettingsLook.ink(face.dark)
                                    }
                                }

                                Column {
                                    x: 58
                                    width: parent.width - 96
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: resRow.modelData.label
                                        color: SettingsLook.ink(face.dark)
                                        font.family: SettingsLook.font
                                        font.pixelSize: 15
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: face.pages[resRow.modelData.page].label + (resRow.modelData.card !== "" ? "  ·  " + resRow.modelData.card : "")
                                        color: SettingsLook.inkSub(face.dark)
                                        font.family: SettingsLook.font
                                        font.pixelSize: 12
                                    }
                                }

                                MaterialIcon {
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    name: "chevron_right"
                                    size: 18
                                    color: SettingsLook.inkFaint(face.dark)
                                }

                                MouseArea {
                                    id: resArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: face.selected = resRow.index
                                    onClicked: face.openResult(resRow.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Context menu popover overlay
        SettingContextMenu {
            id: contextMenu
            onCopyRequested: value => {
                clipProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", value]
                clipProc.running = true
            }
            onToastRequested: msg => face.showToast(msg)
        }

        // Subtle confirmation toast
        Rectangle {
            id: toast
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
            width: toastText.implicitWidth + 32
            height: 36
            radius: 18
            color: face.dark ? SettingsLook.toastDark : SettingsLook.toastLight
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
            opacity: 0
            visible: opacity > 0.01
            z: 250
            antialiasing: true

            Behavior on opacity { NumberAnimation { duration: 150 } }

            Text {
                id: toastText
                anchors.centerIn: parent
                color: SettingsLook.white
                font.family: SettingsLook.font
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    // ===== page loaders =====
    Component { id: quickPage;      SettingsPageQuick      { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: displayPage;    SettingsPageDisplay    { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: appearancePage; SettingsPageAppearance { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: barPage;        SettingsPageBar        { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: desktopPage;    SettingsPageDesktop    { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: generalPage;    SettingsPageGeneral    { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: niriPage;       SettingsPageNiri       { host: face; width: pageArea.width; height: pageArea.height } }
    Component { id: aboutPage;      SettingsPageAbout      { host: face; width: pageArea.width; height: pageArea.height } }

    readonly property var pageComponents: ({
        quick: quickPage,
        display: displayPage,
        appearance: appearancePage,
        bar: barPage,
        desktop: desktopPage,
        general: generalPage,
        niri: niriPage,
        about: aboutPage
    })
}
