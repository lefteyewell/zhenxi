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

/* 分类浏览页：人物 / 地点 / 设备 共用。
   kind: "people" | "locations" | "devices"，由 LibraryBridge 对应方法取数。 */
Item {
    id: root

    property string kind: "people"
    property string title: I18n.tr("分类")
    property string hint: ""

    signal itemClicked(var item)
    signal renameRequested(int personId, string name)
    signal mergeRequested(int personId, string name)
    signal batchMergeRequested(var ids)
    /* 0.7.7：疑似重复只支持按人查，dupRequested（全库扫描入口）已移除 */
    signal dupForRequested(int pid)   /* 0.6.21 锚点扫描：以选中人物为基准查疑似重复 */

    ListModel { id: itemsModel }
    property var selectedIds: []
    property bool _batchMode: false
    property bool _confirmDelete: false
    /* 0.6.20：点选的人物 id——刷新/弹窗操作后恢复高亮用（跨刷新保持选中态） */
    property int _lastClickedId: -1
    /* 0.6.15：人物列表分页（每页 300，滚动到底自动追加） */
    property int _pplOffset: 0
    property int _pplTotal: 0
    readonly property int _pplPage: 300
    /* 0.5.36：列表排序（0=数量多→少；1=名称 A→Z）。
       0.5.67：①"按数量"此前只是后端默认序（按人物 id），并非数量序——显式
       按 photoCount 降序；②名称排序改自然数序（人物1、人物2…人物10、
       人物100，而不是 字符串序 的 人物1、人物10、人物100）。
       0.7.11：2=数量少→多；3=名称 Z→A；4/5=模糊指数 高→低 / 低→高（仅
       人物——blurIdx=人物全部人脸的平均模糊评分，bridge 分页内排序） */
    property int sortMode: 0

    /* 0.7.11：人物卡片拖动圈选（与图库 0.5.30 同款交互）——按下拖动超 8px
       出橡皮筋，松手把框住的人物并入已选；Ctrl/Shift+拖动=在原选择上追加；
       单击（未拖出圈选）仍走打开人物/勾选。手势状态放根部（同图库：放
       MouseArea 上会变成合成子类，破坏 gui_check 的 className 精确匹配） */
    property bool _rubberActive: false
    property point _rubberStart
    property point _rubberCur
    property string _rubberMode: "replace"
    property var _rubberBaseSel: []
    property point _pressPos
    property bool _cellLeftPressed: false
    property bool _suppressClick: false

    function _naturalCompare(a, b) {
        var ra = String(a).split(/(\d+)/)
        var rb = String(b).split(/(\d+)/)
        for (var i = 0; i < Math.max(ra.length, rb.length); ++i) {
            var xa = ra[i] || "", xb = rb[i] || ""
            var na = parseInt(xa, 10), nb = parseInt(xb, 10)
            if (!isNaN(na) && !isNaN(nb) && /^\d/.test(xa) && /^\d/.test(xb)) {
                if (na !== nb) return na - nb
            } else if (xa !== xb) {
                return xa.localeCompare(xb, "zh")
            }
        }
        return 0
    }

    function _sortedArr(arr) {
        if (root.sortMode === 1)
            return arr.slice().sort(function (a, b) {
                return root._naturalCompare(
                    String(a.name || a.cameraModel || ""),
                    String(b.name || b.cameraModel || ""))
            })
        if (root.sortMode === 3)
            return arr.slice().sort(function (a, b) {
                return root._naturalCompare(
                    String(b.name || b.cameraModel || ""),
                    String(a.name || a.cameraModel || ""))
            })
        if (root.sortMode === 2)
            return arr.slice().sort(function (a, b) {
                var d = (a.photoCount || 0) - (b.photoCount || 0)
                return d !== 0 ? d : root._naturalCompare(
                    String(a.name || a.cameraModel || ""),
                    String(b.name || b.cameraModel || ""))
            })
        if (root.sortMode === 0)
            return arr.slice().sort(function (a, b) {
                var d = (b.photoCount || 0) - (a.photoCount || 0)
                return d !== 0 ? d : root._naturalCompare(
                    String(a.name || a.cameraModel || ""),
                    String(b.name || b.cameraModel || ""))
            })
        /* 4/5=模糊指数：人物路径在 bridge 分页内排序，此处不适用 */
        return arr
    }

    function toggleSelect(id) {
        /* QML 属性 var 的就地修改（push/splice）不触发绑定更新（0.5.x 教训，
           FolderPickerDialog 同款）——必须整体替换新数组，勾选框才会重绘 */
        var arr = selectedIds.slice()
        var idx = arr.indexOf(id)
            if (idx >= 0) arr.splice(idx, 1)
        else arr.push(id)
        selectedIds = arr
        updateBatchBar()
    }

    function updateBatchBar() {
        /* 0.6.29：批量条已并入顶栏一行，本函数保留为兼容空实现
           （toggleSelect / enterBatch / 删除·取消按钮等既有调用点）；
           顺带在勾选数不足 2 时复位删除按钮的二次确认态 */
        if (root.selectedIds.length < 2)
            root._confirmDelete = false
    }

    function enterBatch() {
        _batchMode = !_batchMode
        if (!_batchMode) selectedIds = []
        updateBatchBar()
    }

    /* 0.7.11：拖动圈选结束——按圈选矩形命中人物格（网格等距，索引可反算）。
       replace=普通拖动（清空后选框住的）；add=Ctrl/Shift+拖动（在原选择上追加）。
       圈选命中即自动进入选择模式（批量条/已选面板随 _batchMode 出现）。 */
    function _finishRubber() {
        var pitch = gridView.cellWidth
        var rowH = gridView.cellHeight
        var cols = Math.max(1, Math.floor(gridView.width / pitch))
        var x1 = Math.min(_rubberStart.x, _rubberCur.x) + gridView.contentX
        var x2 = Math.max(_rubberStart.x, _rubberCur.x) + gridView.contentX
        var y1 = Math.min(_rubberStart.y, _rubberCur.y) + gridView.contentY
        var y2 = Math.max(_rubberStart.y, _rubberCur.y) + gridView.contentY
        var c1 = Math.max(0, Math.floor(x1 / pitch))
        var c2 = Math.floor(x2 / pitch)
        var r1 = Math.max(0, Math.floor(y1 / rowH))
        var r2 = Math.floor(y2 / rowH)
        var sel = (_rubberMode === "add") ? _rubberBaseSel.slice() : []
        for (var r = r1; r <= r2; ++r) {
            for (var c = c1; c <= c2; ++c) {
                var idx = r * cols + c
                if (idx >= itemsModel.count)
                    break
                var pid = itemsModel.get(idx).id
                if (sel.indexOf(pid) < 0)
                    sel.push(pid)
            }
        }
        if (sel.length > 0 && !_batchMode)
            _batchMode = true
        selectedIds = sel
        updateBatchBar()
    }

    /* 0.7.3：按 id 从已载入分页取人物信息（右侧「已选人物」面板用）。
       人物卡片只有渲染（随分页载入）后才可勾选，故通常必命中；
       未命中返回 null，由调用方走 bridge 显示口径兜底。 */
    function personInfo(pid) {
        for (var i = 0; i < itemsModel.count; ++i) {
            var it = itemsModel.get(i)
            if (it.id === pid)
                return { id: pid,
                         name: it.name || "",
                         photoCount: it.photoCount || 0,
                         avatarSrc: it.avatarSrc || "",
                         avatarX: it.avatarX || 0,
                         avatarY: it.avatarY || 0,
                         avatarW: it.avatarW || 0,
                         avatarH: it.avatarH || 0 }
        }
        return null
    }

    function refresh() {
        itemsModel.clear()
        if (kind === "people") {
            /* 0.6.15：人物列表分页——7.8 万人物一次性构造完整列表是
               内存/换页假死（"返回"无响应）的根源，每页 300 滚动追加 */
            root._pplOffset = 0
            root._pplTotal = 0
            root._appendPeoplePage()
            root._restoreHighlight()
            return
        }
        var arr = []
        if (kind === "locations")
            arr = LibraryBridge.locations()
        else if (kind === "devices")
            arr = LibraryBridge.devices()
        else if (kind === "tags")
            arr = LibraryBridge.tags()
        arr = root._sortedArr(arr)
        for (var i = 0; i < arr.length; ++i) {
            var it = arr[i]
            if (it.lat === undefined) it.lat = 0
            if (it.lon === undefined) it.lon = 0
            itemsModel.append(it)
        }
        countText.text = arr.length + I18n.tr(" 项")
    }

    function _appendPeoplePage() {
        /* 0.6.25 补25：排序在 bridge 分页切片前完成（此前分页路径绕过
           _sortedArr，排序菜单对人物列表无效——用户实测反馈） */
        var r = LibraryBridge.peoplePaged(root._pplOffset, root._pplPage, "",
                                          root.sortMode)
        var arr = r.items
        for (var i = 0; i < arr.length; ++i) {
            var it = arr[i]
            if (it.lat === undefined) it.lat = 0
            if (it.lon === undefined) it.lon = 0
            itemsModel.append(it)
        }
        root._pplOffset += arr.length
        root._pplTotal = r.total
        countText.text = root._pplTotal + I18n.tr(" 项")
    }

    /* 0.6.20：刷新后恢复点选高亮（重命名/合并等弹窗操作触发 refresh 时，
       ListModel.clear 会把 currentIndex 连带 delegate 一起重建归零，
       用户关掉弹窗就"看不出刚才选的是谁"。按 _lastClickedId 找回索引；
       该人物尚未随分页载入时静默跳过，滚到载入页再恢复意义不大）。 */
    function _restoreHighlight() {
        if (root.kind !== "people" || root._lastClickedId < 0)
            return
        for (var i = 0; i < itemsModel.count; ++i) {
            if (itemsModel.get(i).id === root._lastClickedId) {
                gridView.currentIndex = i
                gridView.positionViewAtIndex(i, GridView.Contain)
                return
            }
        }
    }

    /* 0.7.8b：地点标注地名（与地图页同库 place_labels，两端互通） */
    property var _labelCoords: [0, 0]
    property string _suggestedName: ""

    function openLabelDialog(lat, lon, currentLabel) {
        _labelCoords = [lat, lon]
        _suggestedName = LibraryBridge.reverseGeocode(lat, lon) || ""
        labelField.text = currentLabel || ""
        labelDialog.open()
    }

    function _icon() {
        if (kind === "people") return "◎"
        if (kind === "locations") return "📍"
        if (kind === "tags") return "#"
        return "📷"
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        /* 0.6.21 顶栏重写：普通 Row 中 Layout 附加属性无效（弹性填充失效
           → 右侧大空白；标题不限宽 → 按钮被挤出），改 RowLayout */
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            spacing: Theme.spacingSmall

            Text {
                id: titleText
                text: root.title
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: 320
                font.family: Theme.fontFamily
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: Theme.text
                elide: Text.ElideMiddle
            }
            Text {
                id: countText
                Layout.alignment: Qt.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.textDim
            }
            /* 0.6.29 补（真机反馈）：操作按钮组改为靠左对齐（去掉原弹性填充），
               窗口过窄放不下整组按钮时出现水平滚动条（Flickable + AsNeeded）；
               「取消选择」按钮删除——「选择」本身即进入/退出开关，已勾选项
               再次点击即取消勾选，无需单独的清空按钮 */
            Flickable {
                id: categoryActionsFlick
                /* 0.6.29 探针实证：此处禁止 Layout.fillHeight——RowLayout 内
                   弹性填充会把整行撑到数百像素（0.6.21 同款坑，offscreen
                   探针实测 48→295px）。固定 30 高 + 垂直居中，滚动条悬浮底边 */
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                Layout.alignment: Qt.AlignVCenter
                clip: true
                contentWidth: categoryActionsRow.width
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                /* 0.6.29 补2（真机反馈）：AsNeeded 只在鼠标悬停/交互时短暂出现，
                   改为按需常驻——内容超宽时 AlwaysOn 常驻显示，不超宽 AlwaysOff */
                ScrollBar.horizontal: PMScrollBar {
                    policy: categoryActionsFlick.contentWidth > categoryActionsFlick.width
                            ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                }

                Row {
                    id: categoryActionsRow
                    spacing: Theme.spacingSmall
                    y: 0

            PMButton {
                objectName: "categorySortBtn"
                tooltip: I18n.tr("切换列表排序方式（数量/名称）")
                text: I18n.tr("排序 ▾")
                height: 30
                onClicked: categorySortMenu.popup(this, 0, height + 2)
                Menu {
                    id: categorySortMenu
                    popupType: Popup.Item   /* 0.6.21：native Menu 在麒麟上点击项无效 */
                    MenuItem { text: I18n.tr("按数量（多→少）"); checkable: true; checked: root.sortMode === 0
                               onTriggered: { root.sortMode = 0; root.refresh() } }
                    MenuItem { text: I18n.tr("按数量（少→多）"); checkable: true; checked: root.sortMode === 2
                               onTriggered: { root.sortMode = 2; root.refresh() } }
                    MenuItem { text: I18n.tr("按名称（A→Z）"); checkable: true; checked: root.sortMode === 1
                               onTriggered: { root.sortMode = 1; root.refresh() } }
                    MenuItem { text: I18n.tr("按名称（Z→A）"); checkable: true; checked: root.sortMode === 3
                               onTriggered: { root.sortMode = 3; root.refresh() } }
                    /* 0.7.11：模糊指数=人物全部人脸的平均模糊评分（仅人物页） */
                    MenuItem { text: I18n.tr("按模糊指数（高→低）"); checkable: true; checked: root.sortMode === 4
                               visible: kind === "people"
                               onTriggered: { root.sortMode = 4; root.refresh() } }
                    MenuItem { text: I18n.tr("按模糊指数（低→高）"); checkable: true; checked: root.sortMode === 5
                               visible: kind === "people"
                               onTriggered: { root.sortMode = 5; root.refresh() } }
                }
            }
            /* 0.6.29：人物页操作按钮合并到顶栏一行（真机反馈第二行批量条
               不直观）——排序 / 选择 / 合并 / 删除 / 查找疑似重复；
               合并·删除·查重按可用性置灰（PMButton disabled 态自动变灰），
               按钮位置固定不随勾选数跳动 */
            PMButton {
                objectName: "categoryBatchBtn"
                tooltip: I18n.tr("进入/退出选择模式，可勾选多个人物批量合并或删除；多选期间右侧显示已选人物清单")
                text: _batchMode ? I18n.tr("退出选择") : I18n.tr("选择")
                width: 72
                height: 30
                visible: kind === "people"
                onClicked: root.enterBatch()
            }
            PMButton {
                objectName: "categoryBatchMergeBtn"
                tooltip: root.selectedIds.length >= 2
                         ? I18n.tr("把勾选的人物合并到第一个（照片归属一并转移）")
                         : I18n.tr("需勾选 2 个以上（当前已选 ") + root.selectedIds.length + I18n.tr(" 个）")
                text: I18n.tr("合并")
                width: 56
                height: 30
                visible: kind === "people"
                enabled: root.selectedIds.length >= 2
                onClicked: {
                    if (root.selectedIds.length < 2)
                        return
                    root.batchMergeRequested(root.selectedIds)
                }
            }
            PMButton {
                id: batchDeleteBtn
                objectName: "categoryBatchDeleteBtn"
                /* 0.6.29 补：删除放宽到勾选 1 个即可用（真机反馈：删除单个人物
                   是正常诉求，删除人物只移除人脸归属，照片不受影响） */
                tooltip: root.selectedIds.length >= 1
                         ? I18n.tr("删除选中的人物：人脸回归未指派（可重新聚类或手动指派），照片不受影响")
                         : I18n.tr("请先勾选要删除的人物")
                text: root._confirmDelete && root.selectedIds.length >= 1
                      ? I18n.tr("确认删除？")
                      : I18n.tr("删除")
                width: 84
                height: 30
                visible: kind === "people"
                enabled: root.selectedIds.length >= 1
                emphasized: root._confirmDelete && root.selectedIds.length >= 1
                onClicked: {
                    if (root.selectedIds.length < 1)
                        return
                    if (!root._confirmDelete) {
                        root._confirmDelete = true
                        delReset.restart()
                        return
                    }
                    root._confirmDelete = false
                    delReset.stop()
                    LibraryBridge.deletePersons(root.selectedIds)
                    root.selectedIds = []
                    root.updateBatchBar()
                    root.refresh()
                }
                Timer {
                    id: delReset
                    interval: 4000
                    onTriggered: root._confirmDelete = false
                }
            }
            /* 0.7.7：疑似重复只能按人查——勾选恰 1 个人物才可用；
               未勾选/勾选多个均置灰（原全库扫描入口随 dupRequested 一并移除） */
            PMButton {
                objectName: "dupPersonsBtn"
                tooltip: root.selectedIds.length === 1
                         ? I18n.tr("在后台比对该人物与全库其他人物（含已命名）；可关闭弹窗继续其他操作，完成后底部提示结果；扫描进行中再次发起会自动排队")
                         : (root.selectedIds.length >= 2
                            ? I18n.tr("一次只能按 1 个人物查重：请只勾选 1 个人物（当前已选 ") + root.selectedIds.length + I18n.tr(" 个）")
                            : I18n.tr("请先点「选择」勾选 1 个人物，再查找疑似重复"))
                text: I18n.tr("查找疑似重复")
                width: 104
                height: 30
                visible: kind === "people"
                enabled: root.selectedIds.length === 1
                onClicked: {
                    if (root.selectedIds.length === 1)
                        root.dupForRequested(root.selectedIds[0])
                }
            }
            Text {
                visible: kind === "people" && root.selectedIds.length > 0
                text: I18n.tr("已选 ") + root.selectedIds.length + I18n.tr(" 个人物")
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.primary
            }
                }
            }

            Text {
                text: root.hint
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: 260
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textDim
                elide: Text.ElideRight
            }
        }

        /* 0.6.29：原第二行「批量合并条」已并入顶栏按钮行（见上方五按钮组，0.6.29 补删「取消选择」） */
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            Layout.bottomMargin: Theme.spacingMedium
            color: Theme.surface
            radius: Theme.radiusLarge
            border.width: 1
            border.color: Theme.divider

                ListView {
                    id: listView
                    objectName: "categoryList"
                    visible: kind !== "people"
                    anchors.fill: parent
                    anchors.margins: Theme.spacingSmall
                    spacing: Theme.spacingTiny
                    clip: true
                    ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }
                    model: itemsModel

                delegate: Rectangle {
                    width: listView.width
                    height: 52
                    radius: Theme.radiusMedium
                    color: listView.currentIndex === index ? Theme.hover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingMedium
                        anchors.rightMargin: Theme.spacingMedium
                        spacing: Theme.spacingMedium

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 4
                            visible: root._batchMode && kind === "people"
                            color: root.selectedIds.indexOf(model.id) >= 0 ? Theme.primary : Theme.surface
                            border.width: 1
                            border.color: Theme.divider
                            /* 0.7.8b：√ 字符改 Canvas 手绘对勾（同 0.6.23 口径） */
                            CheckMark {
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.selectedIds.indexOf(model.id) >= 0
                                markColor: Theme.textOnPrimary
                                strokeWidth: 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.toggleSelect(model.id)
                            }
                        }

                        Rectangle {
                            width: 34
                            height: 34
                            radius: Theme.radiusMedium
                            color: Theme.surfaceAlt
                            clip: true
                            /* 0.5.28：人物行显示真实人像（bridge 给出缩略图+像素裁剪框，
                               Image.sourceRect 裁出人脸），便于按长相命名 */
                            property bool hasAvatar: kind === "people"
                                                     && typeof model.avatarW !== "undefined"
                                                     && model.avatarW > 0
                                                     && !!model.avatarSrc
                            Image {
                                anchors.fill: parent
                                visible: parent.hasAvatar
                                source: parent.hasAvatar
                                        ? "file:///" + String(model.avatarSrc).replace(/\\/g, "/") : ""
                                sourceClipRect: Qt.rect(model.avatarX || 0, model.avatarY || 0,
                                                        model.avatarW || 1, model.avatarH || 1)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !parent.hasAvatar
                                text: root._icon()
                                font.pixelSize: 16
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: kind === "devices" ? (model.name || model.cameraModel) : model.name
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.text
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                visible: kind === "locations" && (model.lat || 0) !== 0
                                text: "GPS " + (model.lat || 0).toFixed(3) + ", " + (model.lon || 0).toFixed(3)
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textDim
                            }
                            Text {
                                visible: kind === "devices"
                                text: model.make || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textDim
                            }
                            /* 0.5.37：人物平均人脸模糊指数（0-100，越大越模糊） */
                            Text {
                                visible: kind === "people"
                                         && typeof model.blurIdx !== "undefined"
                                         && model.blurIdx >= 0
                                text: I18n.tr("模糊指数 ") + model.blurIdx
                                      + (model.blurIdx >= 70 ? I18n.tr("（建议清理）") : "")
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: model.blurIdx >= 70 ? Theme.danger : Theme.textDim
                            }
                        }
                        Text {
                            text: model.photoCount + I18n.tr(" 张")
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textDim
                            Layout.rightMargin: (kind === "people" || kind === "tags"
                                                 || kind === "locations") ? 200 : 0
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root._batchMode && kind === "people") {
                                root.toggleSelect(model.id)
                                return
                            }
                            if (kind === "people") root._lastClickedId = model.id
                            listView.currentIndex = index
                            root.itemClicked({
                                name: model.name,
                                id: model.id,
                                lat: model.lat,
                                lon: model.lon,
                                cameraModel: model.cameraModel
                            })
                        }
                    }

                    /* 0.6.22：行间分隔线（用户反馈：行与行边界不明显） */
                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingMedium
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingMedium
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Theme.divider
                    }

                    Row {
                        id: actionButtons
                        anchors.right: parent.right
                        /* 0.7.9a：右缘留出竖向滚动条厚度（12px），此前 8px 按钮被盖 */
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        visible: kind === "people" || kind === "tags" || kind === "locations"
                        z: 2

                        PMButton {
                            objectName: "personRenameBtn"
                            tooltip: I18n.tr("给该人物起名（显示名，不影响文件）")
                            text: I18n.tr("≡ 重命名")
                            width: 92
                            height: 28
                            visible: kind === "people" && (model.id || 0) > 0
                            onClicked: root.renameRequested(model.id, model.name)
                        }
                        PMButton {
                            objectName: "tagRenameBtn"
                            tooltip: I18n.tr("重命名标签（含子标签层级路径）")
                            text: I18n.tr("≡ 重命名")
                            width: 92
                            height: 28
                            visible: kind === "tags"
                            onClicked: root.renameRequested(0, model.name)
                        }
                        PMButton {
                            objectName: "personMergeBtn"
                            tooltip: I18n.tr("把该人物并入另一人物（同一个人被识别成两个簇时用）")
                            text: I18n.tr("＋ 合并")
                            width: 76
                            height: 28
                            visible: kind === "people" && (model.id || 0) > 0
                            onClicked: root.mergeRequested(model.id, model.name)
                        }
                        PMButton {
                            objectName: "tagMergeBtn"
                            tooltip: I18n.tr("把该标签并入另一个标签（照片标签记录一并转移）")
                            text: I18n.tr("＋ 合并")
                            width: 76
                            height: 28
                            visible: kind === "tags"
                            onClicked: root.mergeRequested(0, model.name)
                        }
                        /* 0.7.8b：地点行标注地名（与地图页互通同一 place_labels） */
                        PMButton {
                            objectName: "locLabelBtn"
                            tooltip: I18n.tr("给该坐标标注地名（可一键采用离线数据的建议名）；与球面地图共用标注")
                            text: model.label && model.label !== ""
                                  ? I18n.tr("≡ 改地名") : I18n.tr("标注地名")
                            width: 92
                            height: 28
                            visible: kind === "locations"
                            onClicked: root.openLabelDialog(model.lat, model.lon,
                                                            model.label || "")
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: itemsModel.count === 0
                    text: I18n.tr("暂无数据（先扫描照片并运行分析）")
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.textDim
                }
            }

            /* 人物视图：网格排列（0.5.41），参考全部照片缩略图网格，头像更大更直观 */
            GridView {
                id: gridView
                objectName: "categoryGrid"
                visible: kind === "people"
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                clip: true
                cellWidth: 124
                cellHeight: 152
                currentIndex: -1
                /* 0.6.15：滚到列表末尾自动加载下一页人物 */
                onAtYEndChanged: {
                    if (atYEnd && root.kind === "people"
                            && root._pplOffset < root._pplTotal)
                        root._appendPeoplePage()
                }
                ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }
                model: itemsModel

                /* 0.7.11：空白处起圈选 / 单击取消已选（与图库 0.5.67 同款）。
                   z:-1 压到 delegate 之下——否则会盖住人物卡片吞掉单击 */
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton
                    onPressed: (mouse) => {
                        root._pressPos = mapToItem(gridView, mouse.x, mouse.y)
                        root._cellLeftPressed = true
                        root._suppressClick = false
                        root._rubberBaseSel = root.selectedIds.slice()
                    }
                    onPositionChanged: (mouse) => {
                        if (!root._cellLeftPressed || !(mouse.buttons & Qt.LeftButton))
                            return
                        var p = mapToItem(gridView, mouse.x, mouse.y)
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
                        /* 空白处单击（未拖出圈选）= 清空已选人物 */
                        if (root._suppressClick) {
                            root._suppressClick = false
                            return
                        }
                        root.selectedIds = []
                        root.updateBatchBar()
                    }
                }

                /* 拖动圈选矩形（0.7.11）：GridView 直接子项 = 视口覆盖层，不随内容滚动 */
                Rectangle {
                    id: pplRubber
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

                delegate: Rectangle {
                    width: gridView.cellWidth
                    height: gridView.cellHeight
                    color: gridView.currentIndex === index ? Theme.hover : "transparent"
                    radius: Theme.radiusMedium
                    /* 0.6.20：选中态加强——仅 hover 色在密集网格里太弱，
                       加 2px 主色描边，弹窗往返后一眼可辨当前人物 */
                    border.width: gridView.currentIndex === index ? 2 : 0
                    border.color: Theme.primary
                    /* 0.6.21：卡片级悬停提示（底部小按钮因防闪烁禁用了
                       hover，自身无法显示 tooltip，改在卡片层说明） */
                    HoverHandler { id: cardHover }
                    ToolTip.visible: cardHover.hovered
                    ToolTip.delay: 550
                    ToolTip.timeout: 4000
                    ToolTip.text: root._batchMode
                        ? I18n.tr("点击勾选 / 取消该人物")
                        : I18n.tr("点击查看该人物的照片；拖动可框选多个人物；悬停底部可重命名 / 合并")

                    Rectangle {
                        id: gAvatar
                        width: 86; height: 86
                        radius: 43
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 10
                        color: Theme.surfaceAlt
                        clip: true
                        property bool hasAvatar: typeof model.avatarW !== "undefined"
                                                 && model.avatarW > 0 && !!model.avatarSrc
                        Image {
                            anchors.fill: parent
                            visible: parent.hasAvatar
                            source: parent.hasAvatar
                                    ? "file:///" + String(model.avatarSrc).replace(/\\/g, "/") : ""
                            sourceClipRect: Qt.rect(model.avatarX || 0, model.avatarY || 0,
                                                    model.avatarW || 1, model.avatarH || 1)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !parent.hasAvatar
                            text: "◎"
                            font.pixelSize: 34
                        }
                        /* 多选勾选框（左上角） */
                        Rectangle {
                            visible: root._batchMode
                            width: 22; height: 22; radius: 6
                            anchors.top: parent.top; anchors.left: parent.left
                            anchors.margins: 5
                            color: root.selectedIds.indexOf(model.id) >= 0 ? Theme.primary : Theme.surface
                            border.width: 1; border.color: Theme.divider
                            /* 0.7.8b：√ 字符改 Canvas 手绘对勾（同 0.6.23 口径） */
                            CheckMark {
                                anchors.fill: parent
                                anchors.margins: 4
                                visible: root.selectedIds.indexOf(model.id) >= 0
                                markColor: Theme.textOnPrimary
                                strokeWidth: 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.toggleSelect(model.id)
                            }
                        }
                        /* 严重模糊徽标（右上角） */
                        Rectangle {
                            visible: typeof model.blurIdx !== "undefined" && model.blurIdx >= 70
                            width: 16; height: 16; radius: 8
                            anchors.top: parent.top; anchors.right: parent.right
                            anchors.margins: 5
                            color: Theme.danger
                        }
                    }

                    Text {
                        id: gName
                        anchors.top: gAvatar.bottom
                        anchors.topMargin: 6
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        /* 0.7.3b：兜底走 bridge 显示口径（名称/界面编号），
                           不再显示内部 id——与界面编号对不上 */
                        text: model.name || LibraryBridge.personDisplayLabel(model.id)
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.text
                        elide: Text.ElideMiddle
                    }
                    Text {
                        anchors.top: gName.bottom
                        anchors.topMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: model.photoCount + I18n.tr(" 张")
                              + (typeof model.blurIdx !== "undefined" && model.blurIdx >= 0
                                 ? I18n.tr(" · 糊") + model.blurIdx : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: (typeof model.blurIdx !== "undefined" && model.blurIdx >= 70)
                               ? Theme.danger : Theme.textDim
                    }

                    MouseArea {
                        id: gma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        /* 0.7.11：圈选拖动激活期间阻止 GridView 抢占鼠标
                           （否则拖出卡片后被视图滚动接管，圈选失效） */
                        preventStealing: root._rubberActive
                        onPressed: (mouse) => {
                            root._pressPos = mapToItem(gridView, mouse.x, mouse.y)
                            root._cellLeftPressed = true
                            root._suppressClick = false
                        }
                        onPositionChanged: (mouse) => {
                            if (!root._cellLeftPressed || !(mouse.buttons & Qt.LeftButton))
                                return
                            var p = mapToItem(gridView, mouse.x, mouse.y)
                            var dx = p.x - root._pressPos.x, dy = p.y - root._pressPos.y
                            if (!root._rubberActive && dx * dx + dy * dy > 64) {
                                root._rubberActive = true
                                root._rubberMode = (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                                                   ? "add" : "replace"
                                root._rubberBaseSel = root.selectedIds.slice()
                                root._rubberStart = root._pressPos
                            }
                            if (root._rubberActive)
                                root._rubberCur = p
                        }
                        onReleased: (mouse) => {
                            if (root._rubberActive) {
                                root._finishRubber()
                                root._rubberActive = false
                                /* 圈选结束的 release 不再触发单击选择 */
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
                            if (root._batchMode) { root.toggleSelect(model.id); return }
                            root._lastClickedId = model.id
                            gridView.currentIndex = index
                            root.itemClicked({
                                name: model.name, id: model.id,
                                lat: model.lat, lon: model.lon, cameraModel: model.cameraModel
                            })
                        }
                    }
                    /* 悬停操作：重命名 / 合并（卡片底部，不遮挡头像点击区）
                       0.5.63 修复「点人物无反应」：原实现按钮锚定头像中央且默认
                       接收悬停事件——按钮出现时从 gma 抢走悬停态 →
                       containsMouse=false → 按钮消失 → gma 得回悬停 → 按钮又出现，
                       形成闪烁环；用户点击在闪烁周期中按下/释放落在不同元素上，
                       点击事件被吞。修复：① 按钮移到底部（头像点击区始终可导航）
                       ② hoverEnabled:false（按钮不再抢悬停，彻底消除闪烁） */
                    Row {
                        id: gActions
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        spacing: 4
                        visible: gma.containsMouse && (model.id || 0) > 0
                        z: 3
                        PMButton {
                            objectName: "personRenameBtn"
                            text: I18n.tr("重命名"); width: 60; height: 20
                            hoverEnabled: false
                            onClicked: root.renameRequested(model.id, model.name)
                        }
                        PMButton {
                            objectName: "personMergeBtn"
                            text: I18n.tr("合并"); width: 48; height: 20
                            hoverEnabled: false
                            onClicked: root.mergeRequested(model.id, model.name)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: itemsModel.count === 0
                text: I18n.tr("暂无数据（先扫描照片并运行分析）")
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: Theme.textDim
            }
        }
    }

    /* 地点标注地名弹窗（0.7.8b）：与地图页同一 place_labels，保存后刷新列表。
       Popup contentItem 必须 ColumnLayout（项目既有坑） */
    Popup {
        id: labelDialog
        objectName: "catLabelDialog"
        modal: true
        closePolicy: Popup.CloseOnEscape
        width: Math.min(400, root.width - 40)
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        padding: Theme.spacingMedium
        background: Rectangle {
            radius: Theme.radiusLarge
            color: Theme.surface
            border.width: 1
            border.color: Theme.divider
        }
        contentItem: ColumnLayout {
            spacing: Theme.spacingMedium
            Text {
                text: I18n.tr("标注地名")
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                text: I18n.tr("只有你确认的名字才会显示；留空则删除标注。")
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.textDim
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingSmall
                Text {
                    Layout.fillWidth: true
                    text: root._suggestedName !== ""
                          ? I18n.tr("建议：") + root._suggestedName
                          : I18n.tr("无可用的建议地名")
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: root._suggestedName !== "" ? Theme.accent : Theme.textDim
                    wrapMode: Text.Wrap
                }
                PMButton {
                    objectName: "catLabelAdoptBtn"
                    text: I18n.tr("采用")
                    height: 28
                    enabled: root._suggestedName !== ""
                    tooltip: I18n.tr("采用建议名作为我的标注")
                    onClicked: labelField.text = root._suggestedName
                }
            }
            TextField {
                id: labelField
                objectName: "catLabelField"
                Layout.fillWidth: true
                placeholderText: I18n.tr("输入地名，如：老家的院子")
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: Theme.text
                onAccepted: catLabelSaveBtn.clicked()
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingSmall
                Item { Layout.fillWidth: true }
                PMButton {
                    text: I18n.tr("取消")
                    height: 30
                    onClicked: labelDialog.close()
                }
                PMButton {
                    id: catLabelSaveBtn
                    objectName: "catLabelSaveBtn"
                    text: I18n.tr("保存")
                    height: 30
                    onClicked: {
                        LibraryBridge.setMapLabel(root._labelCoords[0],
                                                  root._labelCoords[1],
                                                  labelField.text)
                        labelDialog.close()
                        root.refresh()
                    }
                }
            }
        }
    }
}
