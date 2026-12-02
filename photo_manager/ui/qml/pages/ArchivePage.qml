/* PhotoManager - 照片管理系统
 * Copyright (C) 2026 蒙汗药
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import theme 1.0
import components 1.0
import i18n 1.0

/* 作废视图（原"归档"）：列出已作废（archived=1）的照片，默认从普通浏览隐藏。
   这里可单张或批量恢复显示。与I18n.tr("程序内不删除")红线一致：
   作废只改数据库标记、绝不删除或改动原图。 */
Item {
    id: root
    objectName: "archivePage"

    signal photoClicked(int photoId)

    property int cellSize: 128
    property var photos: []

    /* 0.7.11：拖动圈选 + 批量恢复——与图库 0.5.30 同款交互。
       _selMap 用 id→true 的映射（整体替换触发绑定刷新，QML var 属性
       就地 push/splice 不触发更新）；手势状态放根部（同图库口径）。 */
    property var _selMap: ({})
    property int selectedCount: 0
    property bool _rubberActive: false
    property point _rubberStart
    property point _rubberCur
    property string _rubberMode: "replace"
    property var _rubberBaseSel: []
    property point _pressPos
    property bool _cellLeftPressed: false
    property bool _suppressClick: false
    /* Flow 无视图模型，圈选命中走卡片注册表几何相交（同图库分组模式） */
    property var _cellRegistry: []

    function refresh() {
        var rows = LibraryBridge.archivedPhotos(0, 5000)
        root.photos = rows
        countText.text = rows.length + I18n.tr(" 张已作废")
        emptyText.visible = (rows.length === 0)
        /* 已作废集合可能整体变化，清空选择防悬挂 id */
        root._selMap = ({})
        root.selectedCount = 0
    }

    function _restore(id) {
        if (LibraryBridge.setArchived(id, false)) {
            toastLayer.show(I18n.tr("已恢复显示"), "success")
            refresh()
        }
    }

    function restoreAll() {
        if (root.photos.length === 0) return
        var ids = root.photos.map(function (p) { return p.id })
        var n = LibraryBridge.setArchivedBatch(ids, false)
        if (n > 0) {
            toastLayer.show(I18n.tr("已恢复 ") + n + I18n.tr(" 张到主时间轴"), "success")
            refresh()
        }
    }

    /* 0.7.11：批量恢复圈选中的照片 */
    function restoreSelected() {
        var ids = Object.keys(root._selMap).map(Number)
        if (ids.length === 0) return
        var n = LibraryBridge.setArchivedBatch(ids, false)
        if (n > 0) {
            toastLayer.show(I18n.tr("已恢复 ") + n + I18n.tr(" 张到主时间轴"), "success")
            refresh()
        }
    }

    /* 0.7.11：拖动圈选结束——对卡片注册表做几何相交判定（Flow 行高不定，
       不能像等距网格那样反算索引）。replace=普通拖动；Ctrl/Shift+拖动=追加。 */
    function _finishRubber() {
        var x1 = Math.min(_rubberStart.x, _rubberCur.x)
        var x2 = Math.max(_rubberStart.x, _rubberCur.x)
        var y1 = Math.min(_rubberStart.y, _rubberCur.y)
        var y2 = Math.max(_rubberStart.y, _rubberCur.y)
        var sel = (_rubberMode === "add") ? _rubberBaseSel.slice() : []
        for (var i = 0; i < root._cellRegistry.length; ++i) {
            var cell = root._cellRegistry[i]
            var p = cell.mapToItem(gridHost, 0, 0)
            if (p.x < x2 && p.x + cell.width > x1 &&
                    p.y < y2 && p.y + cell.height > y1) {
                if (sel.indexOf(cell.thePid) < 0)
                    sel.push(cell.thePid)
            }
        }
        var m = {}
        for (var k = 0; k < sel.length; ++k)
            m[sel[k]] = true
        root._selMap = m
        root.selectedCount = sel.length
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Row {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            leftPadding: Theme.spacingMedium
            rightPadding: Theme.spacingMedium
            spacing: Theme.spacingSmall

            Text {
                text: I18n.tr("作废（不删除）")
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.fontFamily
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                id: countText
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.textDim
            }
            Item { Layout.fillWidth: true }
            PMButton {
                objectName: "archiveRestoreSelBtn"
                tooltip: I18n.tr("把拖动圈选的照片批量恢复显示（取消作废，原图不动）")
                text: root.selectedCount > 0
                      ? I18n.tr("恢复所选 ") + root.selectedCount
                      : I18n.tr("恢复所选")
                height: 30
                enabled: root.selectedCount > 0
                onClicked: root.restoreSelected()
            }
            PMButton {
                objectName: "archiveRestoreAllBtn"
                tooltip: I18n.tr("全部恢复显示（取消作废，照片从未被删除过）")
                text: I18n.tr("恢复全部")
                height: 30
                enabled: root.photos.length > 0
                onClicked: root.restoreAll()
            }
        }

        Rectangle {
            id: gridHost
            objectName: "archiveGridHost"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            Layout.bottomMargin: Theme.spacingMedium
            color: Theme.surface
            radius: Theme.radiusLarge
            border.width: 1
            border.color: Theme.divider

            /* 0.7.11：空白处起圈选 / 单击清空已选（与图库同款）。
               z:-1 压到 ScrollView 之下——否则会挡住卡片单击 */
            MouseArea {
                anchors.fill: parent
                z: -1
                preventStealing: true
                acceptedButtons: Qt.LeftButton
                onPressed: (mouse) => {
                    root._pressPos = Qt.point(mouse.x, mouse.y)
                    root._cellLeftPressed = true
                    root._suppressClick = false
                    root._rubberBaseSel = Object.keys(root._selMap).map(Number)
                }
                onPositionChanged: (mouse) => {
                    if (!root._cellLeftPressed || !(mouse.buttons & Qt.LeftButton))
                        return
                    var p = Qt.point(mouse.x, mouse.y)
                    var dx = p.x - root._pressPos.x, dy = p.y - root._pressPos.y
                    if (!root._rubberActive && dx * dx + dy * dy > 64) {
                        root._rubberActive = true
                        root._rubberMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                                           ? "add" : "replace"
                        root._rubberStart = root._pressPos
                    }
                    if (root._rubberActive)
                        root._rubberCur = p
                }
                onReleased: (mouse) => {
                    if (root._rubberActive) {
                        root._finishRubber()
                        root._rubberActive = false
                        root._cellLeftPressed = false
                        mouse.accepted = true
                    }
                }
                onClicked: {
                    /* 空白处单击（未拖出圈选）= 清空已选 */
                    if (root._suppressClick) {
                        root._suppressClick = false
                        return
                    }
                    root._selMap = ({})
                    root.selectedCount = 0
                }
            }

            /* 拖动圈选矩形：gridHost 直接子项 = 视口覆盖层，不随内容滚动 */
            Rectangle {
                id: archRubber
                z: 10
                visible: root._rubberActive
                x: Math.min(root._rubberStart.x, root._rubberCur.x)
                y: Math.min(root._rubberStart.y, root._rubberCur.y)
                width: Math.abs(root._rubberCur.x - root._rubberStart.x)
                height: Math.abs(root._rubberCur.y - root._rubberStart.y)
                color: "transparent"
                border.width: 1
                border.color: Theme.primary

                Rectangle {
                    anchors.fill: parent
                    color: Theme.primary
                    opacity: 0.15
                }
            }

            ScrollView {
                id: sv
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                clip: true
                ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }

                Flow {
                    width: sv.availableWidth
                    spacing: Theme.spacingSmall

                    Repeater {
                        model: root.photos
                        delegate: Rectangle {
                            id: archCell
                            /* 0.7.11：注册表命中用的照片 id */
                            property int thePid: modelData.id
                            width: root.cellSize
                            height: root.cellSize
                            radius: Theme.radiusMedium
                            color: Theme.bg
                            /* 0.7.11：圈选中的卡片加主题色描边 */
                            border.width: root._selMap[modelData.id] ? 2 : 1
                            border.color: root._selMap[modelData.id] ? Theme.primary : Theme.divider
                            clip: true
                            Component.onCompleted: root._cellRegistry.push(archCell)
                            Component.onDestruction: {
                                var ri = root._cellRegistry.indexOf(archCell)
                                if (ri >= 0) root._cellRegistry.splice(ri, 1)
                            }

                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                anchors.margins: 2
                                fillMode: Image.PreserveAspectCrop
                                source: modelData.thumb || ""
                                asynchronous: true
                                cache: true
                                smooth: false
                                visible: status === Image.Ready
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: Theme.surfaceAlt
                                visible: thumbImg.status !== Image.Ready
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.faceCount > 0 ? "◎×" + modelData.faceCount : "?"
                                    font.pixelSize: 18
                                    color: Theme.textDim
                                }
                            }
                            Text {
                                visible: modelData.rating > 0
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.margins: 4
                                text: "★".repeat(modelData.rating)
                                font.pixelSize: 10
                                color: "#f5c842"
                                style: Text.Outline
                                styleColor: "black"
                            }
                            /* 右上角"恢复"按钮：取消归档（回到主时间轴，原图不动） */
                            PMButton {
tooltip: I18n.tr("恢复这张照片在普通浏览中显示（取消作废）")
                                objectName: "archiveRestoreBtn_" + modelData.id
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 3
                                width: 46
                                height: 20
                                text: I18n.tr("恢复")
                                font.pixelSize: 10
                                onClicked: root._restore(modelData.id)
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                /* 0.7.11：圈选拖动激活期间阻止 ScrollView 抢占鼠标 */
                                preventStealing: root._rubberActive
                                onPressed: (mouse) => {
                                    root._pressPos = mapToItem(gridHost, mouse.x, mouse.y)
                                    root._cellLeftPressed = true
                                    root._suppressClick = false
                                }
                                onPositionChanged: (mouse) => {
                                    if (!root._cellLeftPressed || !(mouse.buttons & Qt.LeftButton))
                                        return
                                    var p = mapToItem(gridHost, mouse.x, mouse.y)
                                    var dx = p.x - root._pressPos.x, dy = p.y - root._pressPos.y
                                    if (!root._rubberActive && dx * dx + dy * dy > 64) {
                                        root._rubberActive = true
                                        root._rubberMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                                                           ? "add" : "replace"
                                        root._rubberStart = root._pressPos
                                    }
                                    if (root._rubberActive)
                                        root._rubberCur = p
                                }
                                onReleased: (mouse) => {
                                    if (root._rubberActive) {
                                        root._finishRubber()
                                        root._rubberActive = false
                                        /* 圈选结束的 release 不再触发单击查看 */
                                        root._suppressClick = true
                                        root._cellLeftPressed = false
                                        mouse.accepted = true
                                    }
                                }
                                onClicked: {
                                    if (root._suppressClick) {
                                        root._suppressClick = false
                                        return
                                    }
                                    root.photoClicked(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            Text {
                id: emptyText
                visible: false
                anchors.centerIn: parent
                width: parent.width - 40
                text: I18n.tr("还没有作废的照片。\n在右侧信息面板点「作废（不删除）」，或右键照片选「作废所选」，即可把不想再看到的照片移出普通浏览（随时可恢复）。")
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: Theme.textDim
                wrapMode: Text.Wrap
            }
        }
    }
}
