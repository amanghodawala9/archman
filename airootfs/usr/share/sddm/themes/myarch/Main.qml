import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: config.base

    property int sessionIndex: sessionModel.lastIndex
    readonly property real unit: Math.max(0.75, height / 1080)
    readonly property int corner: Math.min(parseInt(config.radius), 24) * unit

    function login() { sddm.login(user.text, password.text, root.sessionIndex) }

    Connections {
        target: sddm
        function onLoginFailed() {
            password.text = ""
            message.text = "Wrong username or password"
            password.forceActiveFocus()
            shake.start()
        }
    }

    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: config.base; opacity: 0.35 }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.16
        spacing: 4 * root.unit
        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.text
            font { family: config.font; pixelSize: 112 * root.unit; weight: Font.Bold }
        }
        Text {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.text
            font { family: config.font; pixelSize: 26 * root.unit }
        }
        Timer {
            interval: 1000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: {
                var now = new Date()
                clock.text = Qt.formatTime(now, "HH:mm")
                date.text = Qt.formatDate(now, "dddd, d MMMM")
            }
        }
    }

    component Field: TextField {
        id: field
        width: 340 * root.unit
        height: 52 * root.unit
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: config.text
        placeholderTextColor: config.muted
        selectionColor: config.accent
        selectedTextColor: config.base
        font { family: config.font; pixelSize: 17 * root.unit }
        background: Rectangle {
            radius: root.corner
            color: config.base
            opacity: 0.9
            border { width: 2; color: field.activeFocus ? config.accent : config.surface }
        }
    }

    Column {
        id: form
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.56
        spacing: 12 * root.unit

        SequentialAnimation {
            id: shake
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: -14; duration: 50 }
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: 14; duration: 90 }
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
        }

        Field {
            id: user
            text: userModel.lastUser
            placeholderText: "Username"
            onAccepted: password.forceActiveFocus()
            KeyNavigation.tab: password
        }
        Field {
            id: password
            echoMode: TextInput.Password
            passwordCharacter: "●"
            placeholderText: "Password"
            onAccepted: root.login()
            onTextEdited: message.text = ""
            KeyNavigation.tab: loginButton
        }
        Button {
            id: loginButton
            width: password.width
            height: password.height
            onClicked: root.login()
            Keys.onReturnPressed: root.login()
            contentItem: Text {
                text: "Log in"
                color: config.base
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font { family: config.font; pixelSize: 17 * root.unit; weight: Font.DemiBold }
            }
            background: Rectangle { radius: root.corner; color: config.accent; opacity: loginButton.hovered || loginButton.activeFocus ? 1 : 0.88 }
        }
        Text {
            id: message
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.red
            font { family: config.font; pixelSize: 15 * root.unit }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: keyboard.capsLock
            text: "Caps Lock is on"
            color: config.text
            font { family: config.font; pixelSize: 15 * root.unit }
        }
    }

    // With no previous login, greet the first account by name
    Repeater {
        model: userModel
        Item { Component.onCompleted: if (index === 0 && user.text === "") user.text = model.name }
    }

    component Pill: Button {
        id: pill
        height: 40 * root.unit
        leftPadding: 18 * root.unit
        rightPadding: 18 * root.unit
        contentItem: Text {
            text: pill.text
            color: pill.hovered ? config.accent : config.text
            verticalAlignment: Text.AlignVCenter
            font { family: config.font; pixelSize: 15 * root.unit }
        }
        background: Rectangle { radius: root.corner; color: config.base; opacity: 0.8 }
    }

    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 28 * root.unit }
        Repeater {
            id: sessions
            model: sessionModel
            Pill {
                visible: index === root.sessionIndex && sessions.count > 1
                text: "Session: " + model.name
                onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessions.count
            }
        }
    }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 28 * root.unit }
        spacing: 10 * root.unit
        Pill { text: "Suspend"; visible: sddm.canSuspend; onClicked: sddm.suspend() }
        Pill { text: "Restart"; visible: sddm.canReboot; onClicked: sddm.reboot() }
        Pill { text: "Shut down"; visible: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }

    Component.onCompleted: password.forceActiveFocus()
}
