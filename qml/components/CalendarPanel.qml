// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Column {
    id: panel
    required property HomeViewModel home
    width: parent.width

    Item {
        enabled: !calendar.paging && !handleDrag.tracking
        width: parent.width
        height: 54
        AbstractButton {
            id: month
            width: caption.width + 28
            height: parent.height
            onClicked: panel.home.toggleMonth()
            Accessible.name: caption.text + (panel.home.expanded ? qsTr("，收起月历") : qsTr("，展开月历"))
            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                text: panel.home.monthLabel
                font.pixelSize: 23
                font.bold: true
                color: "#133D33"
            }
            Chevron {
                x: caption.width + 11
                anchors.verticalCenter: parent.verticalCenter
                rotation: 180 * calendar.progress
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: -8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            AbstractButton {
                width: 42
                height: 44
                Accessible.name: panel.home.expanded ? qsTr("上个月") : qsTr("上一周")
                onClicked: calendar.slideTo(-1)
                Chevron { anchors.centerIn: parent; rotation: 90 }
            }
            AbstractButton {
                id: todayButton
                width: 54
                height: 44
                text: qsTr("今天")
                onClicked: panel.home.goToday()
                background: Rectangle {
                    anchors.centerIn: parent
                    width: 52
                    height: 30
                    radius: 15
                    color: "#E1EFE5"
                }
                contentItem: Text {
                    text: todayButton.text
                    font.pixelSize: 13
                    font.bold: true
                    color: "#185F48"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
            AbstractButton {
                width: 42
                height: 44
                Accessible.name: panel.home.expanded ? qsTr("下个月") : qsTr("下一周")
                onClicked: calendar.slideTo(1)
                Chevron { anchors.centerIn: parent; rotation: -90 }
            }
        }
    }
    Row {
        width: parent.width
        Repeater {
            model: [qsTr("一"), qsTr("二"), qsTr("三"), qsTr("四"), qsTr("五"), qsTr("六"), qsTr("日")]
            Text {
                required property string modelData
                width: panel.width / 7
                height: 31
                text: modelData
                font.pixelSize: 13
                color: "#6B8077"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
    Item {
        id: calendar
        width: parent.width
        clip: true
        readonly property int rowHeight: 44
        readonly property var monthDays: panel.home.monthDays
        readonly property real travel: rowHeight * (monthDays.length / 7 - 1)
        property real progress: handleDrag.tracking
                                ? Math.max(0, Math.min(1, handleDrag.startProgress + handleDrag.distance / travel))
                                : panel.home.expanded ? 1 : 0
        Behavior on progress {
            enabled: !handleDrag.tracking
            NumberAnimation { duration: 280; easing.type: Easing.InOutCubic }
        }

        readonly property var visibleDays: progress > 0 ? monthDays : panel.home.days
        readonly property int selectedWeek: {
            for (let i = 0; i < visibleDays.length; ++i) {
                if (visibleDays[i].selected)
                    return Math.floor(i / 7)
            }
            return 0
        }
        // 当前页和相邻页共用一个偏移量，不同周数的月份同时过渡高度。
        property real offset: 0
        readonly property int direction: offset === 0 ? 0 : offset < 0 ? 1 : -1
        readonly property var preview: direction ? panel.home.adjacentDays(direction) : []
        readonly property bool paging: pageDrag.active || slide.running || waiting
        property bool waiting: false
        height: rowHeight + travel * progress
                + (preview.length - visibleDays.length) / 7 * rowHeight * Math.abs(offset) / width

        function slideTo(step: int) {
            if (panel.home.busy || handleDrag.tracking || (progress > 0 && progress < 1))
                step = 0
            slide.to = -step * width
            slide.start()
        }

        DragHandler {
            id: pageDrag
            target: null
            yAxis.enabled: false
            enabled: !slide.running && !calendar.waiting && !handleDrag.tracking
                     && (calendar.progress === 0 || calendar.progress === 1)
            onTranslationChanged: {
                if (active)
                    calendar.offset = Math.max(-calendar.width, Math.min(calendar.width, activeTranslation.x))
            }
            onActiveChanged: {
                if (!active)
                    calendar.slideTo(Math.abs(calendar.offset) > 44 ? calendar.direction : 0)
            }
        }
        NumberAnimation {
            id: slide
            target: calendar
            property: "offset"
            duration: 230
            easing.type: Easing.OutCubic
            onFinished: {
                if (calendar.direction === 0)
                    return
                // 等新页的数据就绪后再复位，避免旧页闪回。
                panel.home.shift(calendar.direction)
                calendar.waiting = panel.home.busy
                if (!calendar.waiting)
                    calendar.offset = 0
            }
        }
        Connections {
            target: panel.home
            function onBusyChanged() {
                if (calendar.waiting && !panel.home.busy) {
                    calendar.offset = 0
                    calendar.waiting = false
                }
            }
        }
        DatePage {
            x: calendar.offset
            dates: calendar.visibleDays
        }
        DatePage {
            x: calendar.offset + calendar.direction * calendar.width
            dates: calendar.preview
        }
    }

    component DatePage: Item {
        id: page
        required property var dates
        width: calendar.width
        height: calendar.height
        Repeater {
            model: page.dates
            AbstractButton {
                id: cell
                required property int index
                required property var modelData
                readonly property int week: Math.floor(index / 7)
                width: panel.width / 7
                height: calendar.rowHeight
                x: (index % 7) * width
                y: (week - calendar.selectedWeek * (1 - calendar.progress)) * height
                opacity: week === calendar.selectedWeek ? 1 : Math.min(1, calendar.progress * 1.5)
                enabled: !calendar.paging && !handleDrag.tracking && (panel.home.expanded || calendar.progress === 0)
                Accessible.name: modelData.label + (modelData.marked ? qsTr("，有打卡") : "")
                Accessible.checked: modelData.selected
                onClicked: panel.home.selectDay(index)
                background: Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(40, cell.width - 2)
                    height: width
                    radius: width / 2
                    color: cell.modelData.selected ? "#185C48" : cell.down ? "#E1EFE5" : "transparent"
                    border.color: "#185C48"
                    border.width: cell.modelData.today ? 1 : 0
                }
                contentItem: Text {
                    text: cell.modelData.number
                    font.pixelSize: 16
                    font.bold: cell.modelData.selected || cell.modelData.today
                    color: cell.modelData.selected ? "#FFFFFF" : cell.modelData.outside
                           ? "#A6B6AE" : "#173D33"
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Rectangle {
                    visible: cell.modelData.marked
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 33
                    width: 4
                    height: 4
                    radius: 2
                    color: cell.modelData.selected ? "#D9F7A4" : "#218264"
                }
            }
        }
    }
    AbstractButton {
        enabled: !calendar.paging
        width: parent.width
        height: 24
        onClicked: panel.home.toggleMonth()
        Accessible.name: panel.home.expanded ? qsTr("收起月历") : qsTr("展开月历")
        DragHandler {
            id: handleDrag
            target: null
            xAxis.enabled: false
            dragThreshold: 5
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            property bool tracking: false
            property real startProgress: 0
            property real distance: 0
            onTranslationChanged: if (active) distance = activeTranslation.y
            onActiveChanged: {
                if (active) {
                    startProgress = calendar.progress
                    distance = 0
                    tracking = true
                } else {
                    const threshold = Math.min(calendar.rowHeight, calendar.travel / 4)
                    if (panel.home.expanded ? distance < -threshold : distance > threshold)
                        panel.home.toggleMonth()
                    tracking = false
                }
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 34
            height: 4
            radius: 2
            color: "#CDDAD1"
        }
    }

    component Chevron: Item {
        width: 12
        height: 12
        Repeater {
            model: 2
            Rectangle {
                required property int index
                width: 8
                height: 2
                x: index === 0 ? -1 : 4
                y: 5
                radius: 1
                color: "#224F40"
                rotation: index === 0 ? 45 : -45
            }
        }
    }
}
