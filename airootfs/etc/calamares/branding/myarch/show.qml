import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation

    Timer {
        interval: 9000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Rectangle { anchors.fill: parent; color: "#@@BASE@@"; z: -1 }

    component Tip: Slide {
        id: tip
        property string heading
        property string body
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.8
            spacing: 18
            Text {
                width: parent.width
                text: tip.heading
                color: "#@@ACCENT@@"
                font { family: "Inter"; pixelSize: 34; weight: Font.Bold }
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                text: tip.body
                color: "#@@TEXT@@"
                textFormat: Text.StyledText
                font { family: "Inter"; pixelSize: 19 }
                lineHeight: 1.45
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }

    Tip { heading: "Installing @@DISTRO_NAME@@ @@RICE_TITLE@@"; body: "This takes a few minutes. Here are some shortcuts for your first login." }
    Tip { heading: "Super is the key"; body: "<b>Super + Space</b> opens apps<br/><b>Super + Return</b> opens a terminal<br/><b>Super + Q</b> closes a window" }
    Tip { heading: "Forgot a shortcut?"; body: "<b>Super + /</b> lists all of them. Type to search." }
    Tip { heading: "Ten workspaces"; body: "<b>Super + 1…0</b> switches between them<br/><b>Super + Shift + 1…0</b> takes the window along" }
    Tip { heading: "Make it yours"; body: "Put your settings in <b>~/.config/hypr/user.lua</b><br/><b>Super + W</b> changes the wallpaper" }
    Tip { heading: "It is still Arch"; body: "The Arch repositories, the AUR through <b>yay</b>, and Flatpak all work.<br/>Run <b>update</b> in a terminal to update everything." }
}
