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

/* 自绘文件夹选择器：不依赖 Qt 系统对话框，打包后弹出行为与源码一致 */
Popup {
    id: root

    objectName: "folderPicker"

    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: 560
    /* 0.6.23 补14：高度自适应窗口（用户真机字体度量下最小高度总和曾超 500 致内容溢出弹窗） */
    height: parent ? Math.min(500, Math.max(320, parent.height - 48)) : 500
    padding: 0

    property string dialogTitle: I18n.tr("选择文件夹")
    /* 0.7.9a：true 时搜索框搜整个电脑目录（回收站/系统目录除外）；
       false（默认）维持原口径——只搜库内已收录目录。
       移出选目标场景用 true（目标多半在库外）。 */
    property bool searchWholePC: false
    property string currentPath: ""
    property bool multiSelect: true       // 为 false 时隐藏多选框（备份/移出/导出等"选目标"场景）
    property bool showRecursiveOption: false  // 扫描入库场景显示"包含子文件夹"选项
    property bool recursiveOption: true       // 当前选择：是否包含子文件夹
    property var _selMap: ({})
    property int _selCount: 0
    signal pathChosen(string path)
    signal pathsChosen(var paths)

    function toggleSelect(path) {
        if (!root.multiSelect) return
        var m = {}
        for (var k in root._selMap) m[k] = true
        if (m[path]) {
            delete m[path]
        } else {
            m[path] = true
        }
        /* 必须整体重新赋值触发 var 属性变更通知：QML 绑定对 JS 对象的内部修改
           无感知，delegate 的 isSelected 只在创建时求值（曾致勾选后无视觉反馈，
           切走再切回 delegate 重建才显示勾选）。 */
        root._selMap = m
        root._selCount = 0
        for (var k in m) root._selCount++
        selHint.text = root._selCount > 0
            ? I18n.tr("已选 ") + root._selCount + I18n.tr(" 个文件夹（确定将一起扫描）")
            : root.hintText()
        clearSelBtn.visible = root._selCount > 0
    }

    function hintText() {
        return root.multiSelect
            ? I18n.tr("勾选文件夹可多选并一起添加；单击名称可进入子文件夹")
            : I18n.tr("单击进入子文件夹，选择目标后点确定")
    }

    function clearSelection() {
        /* 同 toggleSelect：整体重置触发变更通知，立即清掉所有勾选视觉 */
        root._selMap = {}
        root._selCount = 0
        selHint.text = root.hintText()
        clearSelBtn.visible = false
    }

    function selectedPaths() {
        var paths = []
        for (var k in root._selMap) paths.push(k)
        return paths
    }

    function refresh() {
        var kids = LibraryBridge.fsChildren(root.currentPath)
        var dirs = []
        for (var i = 0; i < kids.length; i++)
            if (kids[i].isDir)
                dirs.push(kids[i])
        folderList.model = dirs
        folderList.currentIndex = -1
        emptyText.visible = dirs.length === 0
    }

    /* 0.6.6：搜索状态与过滤（searchActive 时 folderList 显示搜索结果）。
       0.7.9a：searchWholePC 时走整盘异步搜索（searchFsFoldersAsync），
       结果经 fsFoldersFound 增量回发、列表渐进填充；否则库内目录同步搜 */
    property bool searchActive: false
    function applyFolderFilter(text) {
        var q = (text || "").trim()
        searchActive = q.length > 0
        if (!searchActive) {
            emptyText.text = I18n.tr("（此文件夹没有子文件夹）")
            refresh()
            return
        }
        if (root.searchWholePC) {
            folderList.model = []
            emptyText.text = I18n.tr("正在整个电脑搜索文件夹…")
            emptyText.visible = true
            LibraryBridge.searchFsFoldersAsync(q)
            return
        }
        var res = LibraryBridge.searchFolders(q)
        folderList.model = res
        folderList.currentIndex = -1
        emptyText.text = I18n.tr("库内没有名称包含「") + q + I18n.tr("」的文件夹")
        emptyText.visible = res.length === 0
    }

    /* 整盘搜索结果回发：只接受与当前关键词一致的结果（连续输入去抖） */
    Connections {
        target: LibraryBridge
        function onFsFoldersFound(query, json) {
            if (!root.searchActive || !root.searchWholePC)
                return
            var cur = folderSearchField.text.trim()
            if (query.toLowerCase() !== cur.toLowerCase())
                return
            var res = JSON.parse(json)
            folderList.model = res
            folderList.currentIndex = -1
            emptyText.visible = false
        }
    }

    function openDialog(initialPath) {
        root.currentPath = initialPath || LibraryBridge.fsLastRoot() || LibraryBridge.fsHome()
        refresh()
        root.open()
    }

    background: Rectangle {
        radius: Theme.radiusLarge
        color: Theme.surface
        border.width: 1
        border.color: Theme.divider
    }

    contentItem: ColumnLayout {
        width: root.availableWidth
        height: root.availableHeight
        spacing: 0
        clip: true   /* 0.6.23 补14：溢出内容不再画出弹窗外框 */

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            Layout.minimumHeight: 0   /* 0.6.23 补14：允许收缩，防真机字体度量撑爆弹窗 */
            Layout.leftMargin: Theme.spacingLarge
            Layout.rightMargin: Theme.spacingMedium
            spacing: Theme.spacingSmall

            PopupDragHandle { target: root; Layout.fillWidth: true; Layout.preferredHeight: 52 }

            Text {
                Layout.maximumWidth: 300
                elide: Text.ElideRight
                text: root.dialogTitle
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: Theme.text
            }
            Item { Layout.fillWidth: true }
            PMButton {
                text: "×"
                onClicked: root.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.divider
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            Layout.topMargin: Theme.spacingSmall
            Layout.bottomMargin: Theme.spacingSmall
            spacing: Theme.spacingSmall

            PMButton {
                objectName: "pickerUp"
                tooltip: I18n.tr("返回上一级目录")
                text: I18n.tr("上级")
                onClicked: {
                    root.currentPath = LibraryBridge.fsParent(root.currentPath)
                    root.refresh()
                }
            }
            PMButton {
                objectName: "pickerHome"
                tooltip: I18n.tr("跳到用户主目录")
                text: I18n.tr("主页")
                onClicked: {
                    root.currentPath = LibraryBridge.fsHome()
                    root.refresh()
                }
            }
            PMButton {
                objectName: "pickerRoot"
                tooltip: I18n.tr("返回此电脑的盘符列表")
                text: I18n.tr("我的电脑")
                onClicked: {
                    root.currentPath = ""
                    root.refresh()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 6
                color: Theme.bg
                border.width: 1
                border.color: Theme.divider
                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideMiddle
                    text: root.currentPath === "" ? I18n.tr("（磁盘列表）") : root.currentPath
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.text
                }
            }
        }

        /* 0.6.6：按名称搜索文件夹——跨库内已收录目录（import/export/备份等
           选目标弹窗共用本组件）。有关键词时列表切换为搜索结果，
           单击结果即进入该目录并清空搜索。 */
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            Layout.bottomMargin: Theme.spacingSmall
            spacing: Theme.spacingSmall

            TextField {
                id: folderSearchField
                objectName: "folderSearchField"
                Layout.fillWidth: true
                placeholderText: root.searchWholePC
                    ? I18n.tr("按名称搜索文件夹（整个电脑，回收站除外）")
                    : I18n.tr("按名称搜索文件夹（库内已收录的目录）")
                font.family: Theme.fontFamily
                font.pixelSize: 12
                selectByMouse: true
                onTextChanged: root.applyFolderFilter(text)
            }
            PMButton {
                visible: root.searchActive
                text: I18n.tr("清除")
                tooltip: I18n.tr("清除目录搜索关键字")
                onClicked: folderSearchField.text = ""
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 120   /* 0.6.23 补14：列表保底可见高度 */
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            radius: Theme.radiusMedium
            color: Theme.bg
            border.width: 1
            border.color: Theme.divider

            ListView {
                id: folderList
                objectName: "folderList"
                anchors.fill: parent
                anchors.margins: 4
                clip: true
                spacing: 2
                ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }

                delegate: Item {
                    width: folderList.width
                    height: 36
                    property bool isSelected: root.multiSelect && root._selMap[modelData.path] === true
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: {
                            if (isSelected) return Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12)
                            if (folderList.currentIndex === index) return Theme.hover
                            return "transparent"
                        }
                    }
                    Rectangle {
                        visible: root.multiSelect
                        width: 16
                        height: 16
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 4
                        color: isSelected ? Theme.primary : "transparent"
                        border.width: 1
                        border.color: isSelected ? Theme.primary : Theme.divider
                        /* 0.6.25 补25：√ 字符改 Canvas 手绘对勾 */
                        CheckMark {
                            anchors.fill: parent
                            anchors.margins: 3
                            visible: isSelected
                            strokeWidth: 2
                        }
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: root.multiSelect ? 36 : 12
                        anchors.right: parent.right
                        /* 右侧留 16px：竖向滚动条厚 12px（0.7.9a 防遮挡） */
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: modelData.name
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: folderList.currentIndex === index ? Theme.primary : Theme.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            folderList.currentIndex = index
                            root.currentPath = modelData.path
                            if (root.searchActive)
                                folderSearchField.text = ""   /* 触发恢复浏览列表 */
                            root.refresh()
                        }
                    }
                    MouseArea {
                        visible: root.multiSelect
                        width: 28
                        height: 28
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: root.toggleSelect(modelData.path)
                    }
                }
            }

            Text {
                id: emptyText
                anchors.centerIn: parent
                visible: false
                text: I18n.tr("（此文件夹没有子文件夹）")
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.textDim
            }
        }

        /* 子文件夹选项：独立一行，避免挤占底部按钮行（曾因行宽不足被裁切） */
        CheckBox {
            id: recursiveChk
            objectName: "pickerRecursiveChk"
            visible: root.showRecursiveOption
            text: I18n.tr("包含子文件夹")
            checked: root.recursiveOption
            font.family: Theme.fontFamily
            font.pixelSize: 12
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            Layout.bottomMargin: Theme.spacingSmall
            onToggled: root.recursiveOption = checked
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            spacing: Theme.spacingSmall

            Text {
                id: selHint
                Layout.fillWidth: true
                Layout.maximumWidth: 320
                elide: Text.ElideRight
                text: root.hintText()
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textDim
            }
            Item { Layout.fillWidth: true }
            PMButton {
                id: clearSelBtn
                objectName: "pickerClearSel"
                text: I18n.tr("清空选择")
                visible: false
                tooltip: I18n.tr("清空已勾选的全部目录")
                onClicked: root.clearSelection()
            }
            PMButton {
                objectName: "pickerCancel"
                tooltip: I18n.tr("取消选择并关闭")
                text: I18n.tr("取消")
                onClicked: root.close()
            }
            PMButton {
                objectName: "pickerOk"
                tooltip: I18n.tr("确定所选目录")
                text: I18n.tr("确定")
                onClicked: {
                    var paths = root.multiSelect ? root.selectedPaths() : []
                    if (paths.length > 0) {
                        root.pathsChosen(paths)
                    } else {
                        root.pathChosen(root.currentPath)
                    }
                    if (root.multiSelect) root.clearSelection()
                    root.close()
                }
            }
        }
    }
}
