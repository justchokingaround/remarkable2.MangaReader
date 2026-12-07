import QtQuick

Item {
    id: dlRoot

    property var queueItems: []
    property int queueTotal: 0
    property var downloadedItems: []
    property real cacheBytes: 0
    property bool autoDeleteRead: false

    property var expandedGroups: ({})
    property string confirmDeleteKey: ""

    onVisibleChanged: if (!visible) confirmDeleteKey = ""

    signal openDownloadedChapter(var dlObj)
    signal cancelDownload(string key, bool cancelAll)
    signal deleteDownload(var dlObj)
    signal deleteMangaDownloads(string sourceId, string mangaId)
    signal toggleAutoDeleteRead(bool enabled)
    signal clearTempCache()

    readonly property var groupedDownloads: {
        let list = downloadedItems || [];
        let map = {};
        let order = [];
        for (let i = 0; i < list.length; ++i) {
            let it = list[i];
            let k = (it.source_id || "") + "::" + (it.manga_id || "");
            if (!map[k]) {
                map[k] = {
                    key: k,
                    source_id: it.source_id || "",
                    source_name: it.source_name || it.source_id || "",
                    manga_id: it.manga_id || "",
                    manga_title: it.manga_title || it.manga_id || "",
                    total_bytes: 0,
                    chapters: []
                };
                order.push(map[k]);
            }
            map[k].total_bytes += (it.size_bytes || 0);
            map[k].chapters.push(it);
        }
        for (let j = 0; j < order.length; ++j) {
            order[j].chapters.sort(function(a, b) {
                let na = (a.chapter_num !== undefined && a.chapter_num !== null) ? Number(a.chapter_num) : 0;
                let nb = (b.chapter_num !== undefined && b.chapter_num !== null) ? Number(b.chapter_num) : 0;
                return na - nb;
            });
        }
        return order;
    }

    readonly property real totalDownloadedBytes: {
        let sum = 0;
        let list = downloadedItems || [];
        for (let i = 0; i < list.length; ++i) sum += (list[i].size_bytes || 0);
        return sum;
    }

    function toggleGroup(k) {
        let next = Object.assign({}, expandedGroups);
        next[k] = !next[k];
        expandedGroups = next;
    }

    function formatSize(bytes) {
        if (!bytes || bytes <= 0) return "0 MB";
        let mb = bytes / (1024 * 1024);
        if (mb < 1) return Math.round(bytes / 1024) + " KB";
        return mb.toFixed(1) + " MB";
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: dlCol.height + 48
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: dlCol
            x: 28
            y: 24
            width: parent.width - 56
            spacing: 24

            // 1. Active Queue Section
            Column {
                visible: dlRoot.queueTotal > 0 || (dlRoot.queueItems && dlRoot.queueItems.length > 0)
                width: parent.width
                spacing: 14

                Item {
                    width: parent.width
                    height: 60

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Download Queue (" + (dlRoot.queueTotal > 0 ? dlRoot.queueTotal : (dlRoot.queueItems ? dlRoot.queueItems.length : 0)) + ")"
                        font.pixelSize: 28
                        font.bold: true
                        color: "#000000"
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 176
                        height: 56
                        color: cancelAllArea.pressed ? "#000000" : "#FFFFFF"
                        border.width: 2
                        border.color: "#000000"

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel All"
                            font.pixelSize: 21
                            font.bold: true
                            color: cancelAllArea.pressed ? "#FFFFFF" : "#000000"
                        }
                        MouseArea {
                            id: cancelAllArea
                            anchors.fill: parent
                            onClicked: (mouse) => dlRoot.cancelDownload("", true)
                        }
                    }
                }

                Repeater {
                    model: dlRoot.visible ? dlRoot.queueItems : []
                    delegate: Rectangle {
                        width: dlCol.width
                        height: 118
                        color: "#FFFFFF"
                        border.width: 2
                        border.color: "#000000"

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 20
                            anchors.right: qCancelBtn.left
                            anchors.rightMargin: 20
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                width: parent.width
                                text: (modelData.manga_title || "") + "  —  " +
                                      (modelData.chapter_num !== undefined ? ("Ch. " + modelData.chapter_num) : (modelData.chapter_title || "Chapter"))
                                font.pixelSize: 24
                                font.bold: true
                                color: "#000000"
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: modelData.status || "Queued"
                                font.pixelSize: 20
                                color: "#444444"
                                elide: Text.ElideRight
                            }

                            // Crisp monochrome progress bar
                            Rectangle {
                                width: parent.width
                                height: 14
                                color: "#F0F0F0"
                                border.width: 2
                                border.color: "#000000"

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * ((modelData.progress_pct || 0) / 100.0)))
                                    height: parent.height
                                    color: "#000000"
                                }
                            }
                        }

                        Rectangle {
                            id: qCancelBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            width: 64
                            height: 64
                            color: qCancelArea.pressed ? "#000000" : "#FFFFFF"
                            border.width: 2
                            border.color: "#000000"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 24
                                font.bold: true
                                color: qCancelArea.pressed ? "#FFFFFF" : "#000000"
                            }
                            MouseArea {
                                id: qCancelArea
                                anchors.fill: parent
                                onClicked: (mouse) => dlRoot.cancelDownload(modelData.key || "", false)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: dlRoot.queueTotal > (dlRoot.queueItems ? dlRoot.queueItems.length : 0)
                    width: dlCol.width
                    height: 64
                    color: "#F8F8F8"
                    border.width: 2
                    border.color: "#000000"

                    Text {
                        anchors.centerIn: parent
                        text: "+ " + (dlRoot.queueTotal - (dlRoot.queueItems ? dlRoot.queueItems.length : 0)) + " more chapters queued"
                        font.pixelSize: 21
                        color: "#333333"
                    }
                }
            }

            // 2. Saved Offline Chapters Header
            Item {
                width: parent.width
                height: 64

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: "Offline Chapters (" + (dlRoot.downloadedItems ? dlRoot.downloadedItems.length : 0) + ")"
                        font.pixelSize: 28
                        font.bold: true
                        color: "#000000"
                    }

                    Text {
                        text: "Offline: " + dlRoot.formatSize(dlRoot.totalDownloadedBytes) + "  ·  Temp cache: " + dlRoot.formatSize(dlRoot.cacheBytes)
                        font.pixelSize: 19
                        color: "#555555"
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 230
                    height: 58
                    color: clrCacheArea.pressed ? "#000000" : "#FFFFFF"
                    border.width: 2
                    border.color: "#000000"

                    Text {
                        anchors.centerIn: parent
                        text: "Clear Temp Cache"
                        font.pixelSize: 20
                        font.bold: true
                        color: clrCacheArea.pressed ? "#FFFFFF" : "#000000"
                    }
                    MouseArea {
                        id: clrCacheArea
                        anchors.fill: parent
                        onClicked: (mouse) => dlRoot.clearTempCache()
                    }
                }
            }

            // Auto-delete read chapters setting row
            Rectangle {
                width: parent.width
                height: 76
                color: "#FFFFFF"
                border.width: 2
                border.color: "#000000"

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.right: autoDelToggleBtn.left
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: "Auto-delete read chapters"
                        font.pixelSize: 22
                        font.bold: true
                        color: "#000000"
                    }
                    Text {
                        text: "Automatically remove a chapter's offline files once marked read"
                        font.pixelSize: 17
                        color: "#555555"
                        elide: Text.ElideRight
                        width: parent.width
                    }
                }

                Rectangle {
                    id: autoDelToggleBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    width: 112
                    height: 50
                    color: dlRoot.autoDeleteRead ? "#000000" : "#FFFFFF"
                    border.width: 2
                    border.color: "#000000"

                    Text {
                        anchors.centerIn: parent
                        text: dlRoot.autoDeleteRead ? "ON" : "OFF"
                        font.pixelSize: 20
                        font.bold: true
                        color: dlRoot.autoDeleteRead ? "#FFFFFF" : "#000000"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: (mouse) => dlRoot.toggleAutoDeleteRead(!dlRoot.autoDeleteRead)
                    }
                }
            }

            // Empty Offline State
            Rectangle {
                visible: !dlRoot.downloadedItems || dlRoot.downloadedItems.length === 0
                width: parent.width
                height: 250
                color: "#F8F8F8"
                border.width: 2
                border.color: "#000000"

                Text {
                    anchors.centerIn: parent
                    text: "No downloaded chapters yet. Tap ⬇ on any manga chapter to read offline."
                    font.pixelSize: 22
                    color: "#444444"
                }
            }

            // Offline Manga Groups
            Column {
                visible: dlRoot.groupedDownloads.length > 0
                width: parent.width
                spacing: 14

                Repeater {
                    model: dlRoot.visible ? dlRoot.groupedDownloads : []
                    delegate: Column {
                        id: grpCol
                        width: dlCol.width
                        spacing: 0

                        readonly property var grp: modelData
                        readonly property bool isExpanded: Boolean(dlRoot.expandedGroups[grp.key])
                        readonly property bool isConfirming: dlRoot.confirmDeleteKey === grp.key

                        Rectangle {
                            width: grpCol.width
                            height: 112
                            color: "#FFFFFF"
                            border.width: 2
                            border.color: "#000000"

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 22
                                anchors.right: grpDelBtn.left
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    width: parent.width
                                    text: (grpCol.isExpanded ? "▾ " : "▸ ") + grpCol.grp.manga_title
                                    font.pixelSize: 25
                                    font.bold: true
                                    color: "#000000"
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: grpCol.grp.chapters.length + (grpCol.grp.chapters.length === 1 ? " chapter" : " chapters") +
                                          "  ·  " + dlRoot.formatSize(grpCol.grp.total_bytes) +
                                          "  ·  " + grpCol.grp.source_name
                                    font.pixelSize: 20
                                    color: "#444444"
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: grpDelBtn.left
                                onClicked: (mouse) => dlRoot.toggleGroup(grpCol.grp.key)
                            }

                            Rectangle {
                                id: grpDelBtn
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                width: 170
                                height: 62
                                color: (grpCol.isConfirming || grpDelArea.pressed) ? "#000000" : "#FFFFFF"
                                border.width: 2
                                border.color: "#000000"

                                Text {
                                    anchors.centerIn: parent
                                    text: grpCol.isConfirming ? "Confirm?" : "Delete all"
                                    font.pixelSize: 20
                                    font.bold: true
                                    color: (grpCol.isConfirming || grpDelArea.pressed) ? "#FFFFFF" : "#000000"
                                }
                                MouseArea {
                                    id: grpDelArea
                                    anchors.fill: parent
                                    onClicked: (mouse) => {
                                        if (grpCol.isConfirming) {
                                            dlRoot.confirmDeleteKey = "";
                                            dlRoot.deleteMangaDownloads(grpCol.grp.source_id, grpCol.grp.manga_id);
                                        } else {
                                            dlRoot.confirmDeleteKey = grpCol.grp.key;
                                        }
                                    }
                                }
                            }
                        }

                        // Expanded per-chapter rows
                        Column {
                            visible: grpCol.isExpanded
                            width: grpCol.width
                            spacing: 0

                            Repeater {
                                model: (dlRoot.visible && grpCol.isExpanded) ? grpCol.grp.chapters : []
                                delegate: Rectangle {
                                    width: grpCol.width
                                    height: 86
                                    color: "#F8F8F8"
                                    border.width: 1
                                    border.color: "#000000"

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 36
                                        anchors.right: chDlRowBtns.left
                                        anchors.rightMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: {
                                            let c = (modelData.chapter_num !== undefined && modelData.chapter_num !== null)
                                                    ? ("Chapter " + modelData.chapter_num)
                                                    : (modelData.chapter_title || "Chapter");
                                            if (modelData.chapter_title && modelData.chapter_num !== undefined) {
                                                c += " - " + modelData.chapter_title;
                                            }
                                            if (modelData.size_bytes > 0) {
                                                c += "  (" + dlRoot.formatSize(modelData.size_bytes) + ")";
                                            }
                                            return c;
                                        }
                                        font.pixelSize: 21
                                        color: "#222222"
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.right: chDlRowBtns.left
                                        onClicked: (mouse) => dlRoot.openDownloadedChapter(modelData)
                                    }

                                    Row {
                                        id: chDlRowBtns
                                        anchors.right: parent.right
                                        anchors.rightMargin: 18
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 10

                                        Rectangle {
                                            width: 132
                                            height: 54
                                            color: readDlArea.pressed ? "#FFFFFF" : "#000000"
                                            border.width: 2
                                            border.color: "#000000"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "Read →"
                                                font.pixelSize: 19
                                                font.bold: true
                                                color: readDlArea.pressed ? "#000000" : "#FFFFFF"
                                            }
                                            MouseArea {
                                                id: readDlArea
                                                anchors.fill: parent
                                                onClicked: (mouse) => dlRoot.openDownloadedChapter(modelData)
                                            }
                                        }

                                        Rectangle {
                                            width: 106
                                            height: 54
                                            color: delDlArea.pressed ? "#000000" : "#FFFFFF"
                                            border.width: 2
                                            border.color: "#000000"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "Delete"
                                                font.pixelSize: 19
                                                font.bold: true
                                                color: delDlArea.pressed ? "#FFFFFF" : "#000000"
                                            }
                                            MouseArea {
                                                id: delDlArea
                                                anchors.fill: parent
                                                onClicked: (mouse) => dlRoot.deleteDownload(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
