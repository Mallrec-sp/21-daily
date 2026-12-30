// Author: Mallrec
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Daily21.Models

Popup {
    id: editor
    required property HomeViewModel home
    property int kind: 0
    parent: Overlay.overlay
    modal: true
    focus: true
    width: Math.min(parent.width - 24, 434)
    height: Math.min(parent.height - 28, form.implicitHeight + padding * 2)
    x: (parent.width - width) / 2
    y: Math.max(10, (parent.height - height) * 0.36)
    padding: 20
    closePolicy: home.busy ? Popup.NoAutoClose : Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { color: "#FFFFFF"; radius: 26 }
    Overlay.modal: Rectangle { color: "#700D271E" }

    function start(text, icon) {
        home.clearError()
        kind = icon
        nameInput.text = text
        open()
    }
    function save() {
        if (saveButton.enabled)
            home.createHabit(nameInput.text, kind)
    }
    onOpened: {
        if (nameInput.text.length === 0)
            nameInput.forceActiveFocus()
    }
    onClosed: {
        nameInput.focus = false
        home.clearError()
    }
    Connections {
        target: editor.home
        function onCreated() { editor.close() }
    }
    contentItem: Flickable {
        contentHeight: form.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: form
            width: parent.width
            spacing: 14
            Item {
                width: parent.width
                height: 40
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("新建习惯")
                    color: "#173D33"
                    font.pixelSize: 22
                    font.bold: true
                }
                AbstractButton {
                    anchors.right: parent.right
                    width: 44
                    height: 40
                    enabled: !editor.home.busy
                    Accessible.name: qsTr("取消")
                    onClicked: editor.close()
                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: "#527064"
                        font.pixelSize: 27
                    }
                }
            }
            TextField {
                id: nameInput
                width: parent.width
                height: 54
                leftPadding: 14
                rightPadding: 14
                maximumLength: 32
                font.pixelSize: 17
                color: "#173D33"
                placeholderText: qsTr("习惯名称，例如每天散步")
                placeholderTextColor: "#81928A"
                selectByMouse: true
                readOnly: editor.home.busy
                onTextEdited: editor.home.clearError()
                onAccepted: editor.save()
                background: Rectangle {
                    color: "#F4F8F3"
                    border.color: nameInput.activeFocus ? "#20745B" : "#E1EAE3"
                    radius: 14
                }
            }
            Text { text: qsTr("选择图标"); color: "#466356"; font.pixelSize: 14 }
            Row {
                width: parent.width
                Repeater {
                    model: 6
                    AbstractButton {
                        id: option
                        required property int index
                        width: parent.width / 6
                        height: 48
                        Accessible.name: [qsTr("水滴"), qsTr("书本"), qsTr("运动鞋"),
                                          qsTr("莲花"), qsTr("爱心"), qsTr("月亮")][index]
                        Accessible.checked: editor.kind === index
                        enabled: !editor.home.busy
                        onClicked: editor.kind = index
                        background: Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(42, option.width - 3)
                            height: width
                            radius: 13
                            color: smallIcon.tint
                            border.width: editor.kind === option.index ? 2 : 0
                            border.color: smallIcon.ink
                        }
                        HabitIcon {
                            id: smallIcon
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            kind: option.index
                        }
                    }
                }
            }
            Text {
                visible: editor.home.error.length > 0
                width: parent.width
                wrapMode: Text.Wrap
                text: editor.home.error
                color: "#A33832"
                font.pixelSize: 14
            }
            AbstractButton {
                id: saveButton
                width: parent.width
                height: 52
                enabled: nameInput.text.trim().length > 0 && !editor.home.busy && editor.home.isToday
                onClicked: editor.save()
                text: qsTr("保存习惯")
                background: Rectangle {
                    radius: 18
                    color: saveButton.enabled ? "#165748" : "#D6E3DA"
                }
                contentItem: Text {
                    text: saveButton.text
                    color: saveButton.enabled ? "#FFFFFF" : "#5D7568"
                    font.pixelSize: 17
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}
