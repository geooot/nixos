import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool active: false
    property var binds: []

    readonly property string stateDir: {
        const xdg = Quickshell.env("XDG_STATE_HOME");
        return (xdg && xdg.length > 0 ? xdg : Quickshell.env("HOME") + "/.local/state") + "/hypr";
    }

    Theme {
        id: theme
    }

    onActiveChanged: {
        if (active && binds.length === 0)
            keysFile.reload();
    }

    FileView {
        id: keysFile
        path: root.stateDir + "/keys.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.binds = parsed;
                    if (list.currentIndex >= parsed.length)
                        list.currentIndex = Math.max(0, parsed.length - 1);
                }
            } catch (e) {
                // Caught mid-write; the next change event reloads it.
            }
        }
    }

    function navMove(d) {
        if (binds.length === 0)
            return;
        list.currentIndex = Math.max(0, Math.min(list.currentIndex + d, binds.length - 1));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function navActivate() {
    }

    function navAdjust(d) {
        navMove(d * 5);
    }

    ListView {
        id: list

        anchors.fill: parent
        clip: true
        model: root.binds

        delegate: Row {
            id: bindRow

            required property var modelData
            required property int index

            width: list.width
            height: 20
            spacing: 8

            Text {
                width: 175
                text: bindRow.modelData[0]
                color: bindRow.index === list.currentIndex ? theme.fg : theme.accent
                font.family: theme.fontFamily
                font.pixelSize: theme.smallSize
                elide: Text.ElideRight
            }

            Text {
                width: Math.max(0, list.width - 175 - bindRow.spacing)
                text: bindRow.modelData[1]
                color: theme.dim
                font.family: theme.fontFamily
                font.pixelSize: theme.smallSize
                elide: Text.ElideRight
            }
        }
    }
}
