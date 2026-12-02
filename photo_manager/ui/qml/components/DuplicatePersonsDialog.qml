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

/* 疑似重复人物（0.6.20 阶段一）：Top-N 未命名人物代表脸批量余弦扫描，
   列出卡在聚类阈值边缘（0.35~阈值）的候选对，并排预览 + 相似度百分比，
   支持合并（并入照片数多的一方）与忽略（跨扫描持久）。
   红线：合并只改 faces.person_id 标签，绝不触碰照片文件。 */
Dialog {
    popupType: Popup.Item   /* 0.6.23：统一场景内渲染（原生顶层窗口在麒麟不显示/Windows 可能被主窗遮挡） */
    id: root
    objectName: "dupPersonsDialog"

    signal messageRequested(string msg, string kind)

    modal: true
    width: Math.min(parent ? parent.width - 60 : 760, 720)
    height: Math.min(parent ? parent.height - 60 : 600, 580)
    x: (parent.width - width) / 2
    y: (parent.height - height) / 2
    padding: 0

    function openDialog() {
        root.open()
    }

    /* 0.6.21 假死修复：候选构建移到后台线程，本方法只发请求；
       数据经 onDupCandidatesReady 信号回填（同步版在大库上会卡 UI 数秒）
       0.6.25 补24：anchorPid>0 时只加载与锚点人物相关的候选对
       （人物页「查找疑似重复」锚点扫后只看这一人的结果） */
    property int anchorPid: 0

    function reload() {
        loading = true
        LibraryBridge.dupCandidatesAsync(root.anchorPid || 0)
    }

    /* 0.7.3b：状态改 JSON 字符串过桥（QVariant dict 在麒麟 6.8 转换不可靠） */
    function _status() { return JSON.parse(LibraryBridge.dupScanStatus()) }

    onOpened: {
        /* 0.6.21：扫描由入口显式触发（人物页「查找疑似重复」锚点扫），
           这里只反映状态 + 拉候选
           0.7.7：全库扫描按钮已移除——查重只支持按人查（勾选 1 个
           人物），弹窗内不再提供全库扫描入口
           0.6.28：扫描中不再显示上次的候选列表（真机反馈"看到旧结果
           分不清本次有没有在扫"）——清空列表、立即显示已存进度 */
        var s = _status()
        scanBusy = s.running === true
        if (scanBusy) {
            pairModel.clear()
            countText.text = _progressText(s.done || 0, s.total || 0)
        } else {
            countText.text = I18n.tr("加载中…")
            reload()
        }
    }

    /* 扫描在后台跑：完成信号到达时（弹窗开着就）刷新列表 */
    property bool scanBusy: false
    property bool loading: false
    /* 0.7.4b：扫描耗时展示——scanBusy 拉真时记起点，进度文案带
       已用时长与按当前速率的预计剩余（弹窗侧计时，晚开弹窗从其
       知晓时刻起算，不影响进度计数本身的准确性） */
    property real scanStartTs: 0
    onScanBusyChanged: if (scanBusy) scanStartTs = Date.now()
    /* 0.7.4b：当前排队的锚点人物（经 dupQueuedChanged 信号响应式更新——
       绑定里直接调桥接方法不进依赖图，入队/出队不会触发重估） */
    property int queuedPid: 0

    function _fmtDur(sec) {
        sec = Math.max(0, Math.round(sec))
        var m = Math.floor(sec / 60)
        var s = sec % 60
        return (m < 10 ? "0" + m : "" + m) + ":" + (s < 10 ? "0" + s : "" + s)
    }

    function _progressText(done, total) {
        /* 0.7.5：total 未知（扫描刚启动/桥接初值 0）统一显示「扫描中…」，
           不再裸显——此前不同入口分别出现「扫描中…」「已对比 0 / 1」
           「加载中…」三种等待口径；现等待口径统一为：扫描中→本函数，
           加载候选→「加载中…」 */
        var el = (Date.now() - scanStartTs) / 1000
        var s
        if (total > 0) {
            total = Math.max(total, 1)
            done = Math.min(Math.max(done, 0), total)
            if (done >= total && total > 1)
                s = I18n.tr("全部对比完毕（") + total + I18n.tr(" 张人脸），正在汇总…")
            else
                s = I18n.tr("已对比 ") + done + " / " + total + I18n.tr(" 张人脸")
            if (done > 0 && total > done)
                s += I18n.tr(" · 预计还需约 ") + _fmtDur(el * (total - done) / done)
        } else {
            s = I18n.tr("扫描中…")
        }
        return s + I18n.tr(" · 已用 ") + _fmtDur(el)
    }

    Connections {
        target: LibraryBridge
        /* 0.7.4b：排队状态响应式跟踪（入队=pid，出队=0） */
        function onDupQueuedChanged(pid) {
            root.queuedPid = pid
        }
        /* 0.6.25 补25：扫描进度在弹窗内以计数显示（不用进度条）——
           累加"已对比 N / M 张人脸"直到全部对比完毕 */
        function onDupScanProgress(done, total) {
            if (!root.visible)
                return
            root.scanBusy = true
            countText.text = root._progressText(done, total)
        }
        function onDupScanFinished(n) {
            root.scanBusy = false
            /* 0.7.4b：n<0 = 扫描异常或锚点无可用代表脸——此前无任何分支，
               弹窗按死锚点过滤显示空列表且无解释（补跑排队期间锚点人物
               被合并/删除时同样命中）；现明确提示并解除锚点过滤 */
            if (n < 0) {
                if (root.anchorPid > 0) {
                    root.messageRequested(
                        I18n.tr("所选人物没有可用于对比的人脸，已显示全部候选"), "warning")
                    root.anchorPid = 0
                } else {
                    root.messageRequested(I18n.tr("扫描失败，请重试"), "error")
                }
                if (root.visible)
                    root.reload()
                return
            }
            if (root.visible) {
                root.reload()
                if (n > 0)
                    root.messageRequested(
                        I18n.tr("扫描完成：发现 ") + n + I18n.tr(" 组疑似重复人物"), "success")
                else if (n === 0)
                    root.messageRequested(I18n.tr("扫描完成：未发现疑似重复人物"), "info")
            }
        }
        function onDupCandidatesReady(jsonStr) {
            /* 0.7.3 加固：loading 复位不再受 visible 门禁；计数文本先于
               逐行 append 落位，单行 append 异常只丢该行并 console.warn，
               不再把整次刷新吞掉（真机 0.7.1 曾卡死在「正在汇总…」）
               0.7.3b：数据改 JSON 字符串过桥（QVariant list[dict] 在
               麒麟 6.8 跨线程 emit → QML 转换不可靠，全库扫/锚点扫后
               候选均不回填、弹窗空白） */
            root.loading = false
            if (!root.visible)
                return
            var arr = []
            var parseOk = true
            try {
                arr = JSON.parse(jsonStr)
            } catch (e) {
                parseOk = false
                console.warn("疑似重复候选 JSON 解析失败:", e)
                arr = []
            }
            pairModel.clear()
            var n = 0
            for (var i = 0; i < arr.length; ++i) {
                try {
                    pairModel.append(arr[i])
                    ++n
                } catch (e) {
                    console.warn("疑似重复候选行追加失败:", e)
                }
            }
            /* 0.7.4b：解析失败不再误报「暂无候选」——明确区分加载失败 */
            countText.text = !parseOk
                ? I18n.tr("候选数据加载失败，请关闭弹窗后重试")
                : (n > 0 ? I18n.tr("共 ") + n + I18n.tr(" 组疑似重复")
                         : (root.scanBusy ? I18n.tr("扫描中…") : I18n.tr("暂无候选")))
        }
    }

    ListModel { id: pairModel }

    /* 0.7.4b：扫描中每秒刷新耗时/预计剩余（进度信号间隙也走秒） */
    Timer {
        interval: 1000
        running: root.scanBusy && root.visible
        repeat: true
        onTriggered: {
            var s = root._status()
            if (s.running === true)
                countText.text = root._progressText(s.done || 0, s.total || 0)
        }
    }

    background: Rectangle {
        color: Theme.surface
        radius: Theme.radiusLarge
        border.width: 1
        border.color: Theme.divider
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            spacing: Theme.spacingSmall

            PopupDragHandle { target: root; Layout.fillWidth: true; Layout.preferredHeight: 44 }
            Text {
                Layout.alignment: Qt.AlignVCenter
                text: I18n.tr("疑似重复人物")
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                id: countText
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: Theme.textDim
                elide: Text.ElideRight
            }
            /* 0.6.25 补24：锚点过滤提示与解除
               0.7.3b：显示人物名/界面显示编号（personDisplayLabel）——
               此前直显 persons.id，与界面「人物 N」编号对不上 */
            Text {
                objectName: "dupAnchorLabel"
                visible: root.anchorPid > 0
                Layout.alignment: Qt.AlignVCenter
                text: I18n.tr("仅看：") + (root.anchorPid > 0
                      ? LibraryBridge.personDisplayLabel(root.anchorPid) : "")
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Theme.primary
            }
            PMButton {
                visible: root.anchorPid > 0
                text: I18n.tr("显示全部")
                height: 28
                enabled: !root.scanBusy
                tooltip: I18n.tr("解除按人物过滤，显示全部候选对")
                onClicked: {
                    root.anchorPid = 0
                    root.reload()
                }
            }
            PMButton {
                text: I18n.tr("关闭")
                height: 28
                Layout.alignment: Qt.AlignVCenter
                onClicked: root.close()
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            text: I18n.tr("相似度在聚类阈值边缘、可能是同一个人的未命名人物组合。"
                          + "合并方向：一方已命名（改过名）时并入该方，"
                          + "否则并入照片数多的一方（只改归属标签，照片不受影响）。"
                          + "扫描在后台进行，关闭本弹窗不会中断；完成后底部会提示结果，点击可直接回到这里。"
                          + "扫描进行中再次发起查找会自动排队，当前扫描完成后依次执行。")
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textDim
            wrapMode: Text.Wrap
        }

        /* 0.7.4b：排队状态——锚点请求在单飞行互斥期被排队后，弹窗内
           常驻提示（此前只有一次性底部 toast，用户看不出自己的扫描
           在等）；排队请求会在当前扫描完成后自动补跑 */
        Text {
            objectName: "dupQueueHint"
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            visible: root.scanBusy && root.anchorPid > 0
                     && root.queuedPid === root.anchorPid
            text: I18n.tr("排队中：当前扫描完成后将自动按「")
                  + (root.anchorPid > 0
                     ? LibraryBridge.personDisplayLabel(root.anchorPid) : "")
                  + I18n.tr("」补扫")
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: Theme.primary
            wrapMode: Text.Wrap
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Theme.spacingMedium
            Layout.rightMargin: Theme.spacingMedium
            color: Theme.bg
            radius: Theme.radiusMedium
            border.width: 1
            border.color: Theme.divider

            ListView {
                id: pairList
                objectName: "dupPairList"
                anchors.fill: parent
                anchors.margins: Theme.spacingSmall
                clip: true
                spacing: 4
                ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }
                model: pairModel

                delegate: Rectangle {
                    width: pairList.width
                    height: 92
                    radius: Theme.radiusMedium
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.divider
                    /* 0.7.11：防行内容溢出画出列表边界（被滚动条/容器边框盖） */
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingMedium
                        /* 0.7.8c：右边距让开常驻滚动条（PMScrollBar 厚 12px）——
                           此前合并/忽略按钮右缘被滚动条盖住 */
                        anchors.rightMargin: Theme.spacingMedium + 14
                        /* 0.7.11：行内间距 16→8——此前 7×16=112px 间距叠加固定
                           宽度内容（双头像+双名列+相似度+双按钮≈673px）超过
                           行可用宽（720 弹窗下仅 626px），RowLayout 过约束把
                           「合并→」挤出右缘、钻进滚动条与边框下面显示不全 */
                        spacing: Theme.spacingSmall

                        /* 左侧人物头像（代表脸缓存裁剪，无需等 HQ） */
                        Rectangle {
                            width: 64; height: 64; radius: 32
                            color: Theme.surfaceAlt
                            clip: true
                            property bool hasAv: typeof model.avA !== "undefined" && !!model.avA
                            Image {
                                anchors.fill: parent
                                visible: parent.hasAv
                                source: parent.hasAv
                                        ? "file:///" + String(model.avA.avatarSrc).replace(/\\/g, "/") : ""
                                sourceClipRect: parent.hasAv
                                        ? Qt.rect(model.avA.avatarX || 0, model.avA.avatarY || 0,
                                                  model.avA.avatarW || 1, model.avA.avatarH || 1) : Qt.rect(0, 0, 1, 1)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !parent.hasAv
                                text: "◎"; font.pixelSize: 22
                            }
                        }
                        Column {
                            /* 0.7.11：可压缩列——preferredWidth 0.24 仅是期望值，
                               过约束时布局可压到 minimumWidth（64），名字靠
                               ElideMiddle 截断；此前列 implicitWidth=文本全宽
                               不可压缩，是溢出的主因 */
                            Layout.fillWidth: true
                            Layout.maximumWidth: pairList.width * 0.26
                            Layout.minimumWidth: 64
                            Text {
                                width: parent.width
                                text: model.aName
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Theme.text
                                elide: Text.ElideMiddle
                            }
                            Text {
                                text: (model.aCount || 0) + I18n.tr(" 张")
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textDim
                            }
                        }

                        Text {
                            text: I18n.tr("相似 ") + model.sim + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: model.sim >= 45 ? Theme.warning : Theme.text
                        }

                        Rectangle {
                            width: 64; height: 64; radius: 32
                            color: Theme.surfaceAlt
                            clip: true
                            property bool hasAv: typeof model.avB !== "undefined" && !!model.avB
                            Image {
                                anchors.fill: parent
                                visible: parent.hasAv
                                source: parent.hasAv
                                        ? "file:///" + String(model.avB.avatarSrc).replace(/\\/g, "/") : ""
                                sourceClipRect: parent.hasAv
                                        ? Qt.rect(model.avB.avatarX || 0, model.avB.avatarY || 0,
                                                  model.avB.avatarW || 1, model.avB.avatarH || 1) : Qt.rect(0, 0, 1, 1)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !parent.hasAv
                                text: "◎"; font.pixelSize: 22
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            Layout.maximumWidth: pairList.width * 0.26
                            Layout.minimumWidth: 64
                            Text {
                                width: parent.width
                                text: model.bName
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Theme.text
                                elide: Text.ElideMiddle
                            }
                            Text {
                                text: (model.bCount || 0) + I18n.tr(" 张")
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textDim
                            }
                        }

                        /* 0.7.11：删除原 fillWidth 占位——列已是 fillWidth，
                           占位会与两列均分剩余宽，名字列反而变窄 */
                        PMButton {
                            objectName: "dupMergeBtn"
                            text: I18n.tr("合并 →")
                            height: 30
                            /* 0.7.11：RowLayout 接管子项 width（width: 84 无效），
                               改用 preferred+minimum 双保险——过约束时不被压缩
                               （否则显示不全），平时恢复设计宽度 84 */
                            Layout.preferredWidth: 84
                            Layout.minimumWidth: 84
                            tooltip: I18n.tr("把左侧人物并入右侧（已命名或照片数多的一方，保留该方名称）")
                            onClicked: {
                                var n = LibraryBridge.mergePersons(model.a, model.b)
                                if (n > 0) {
                                    /* 补24：锚点人物被并入对方（已删除）时
                                       解除过滤，展示剩余候选 */
                                    if (root.anchorPid === model.a)
                                        root.anchorPid = 0
                                    root.messageRequested(
                                        I18n.tr("已合并：") + model.aName + " → " + model.bName, "success")
                                    /* 0.6.28：乐观移除本行——合并立即从列表消失、
                                       计数跟着减（后台 reload 随后同步权威数据）；
                                       此前只靠异步 reload，单飞行丢请求时行不消失，
                                       用户不知道合并是否成功（真机反馈） */
                                    var idx = index
                                    Qt.callLater(function() {
                                        pairModel.remove(idx, 1)
                                        if (pairModel.count === 0)
                                            countText.text = root.scanBusy
                                                ? I18n.tr("扫描中…") : I18n.tr("暂无候选")
                                    })
                                    root.reload()
                                } else {
                                    root.messageRequested(I18n.tr("合并失败"), "warning")
                                }
                            }
                        }
                        PMButton {
                            objectName: "dupIgnoreBtn"
                            text: I18n.tr("忽略")
                            height: 30
                            Layout.preferredWidth: 64
                            Layout.minimumWidth: 64
                            tooltip: I18n.tr("不再提示这一对（重新扫描也会跳过）")
                            onClicked: {
                                LibraryBridge.dupIgnore(model.a, model.b)
                                /* 0.6.28：同合并——乐观移除 + reload 同步 */
                                var idx = index
                                Qt.callLater(function() {
                                    pairModel.remove(idx, 1)
                                    if (pairModel.count === 0)
                                        countText.text = root.scanBusy
                                            ? I18n.tr("扫描中…") : I18n.tr("暂无候选")
                                })
                                root.reload()
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: pairModel.count === 0
                    text: root.scanBusy
                          ? I18n.tr("正在扫描未命名人物代表脸…")
                          : I18n.tr("暂无候选。在人物页勾选 1 个人物后点「查找疑似重复」开始扫描")
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.textDim
                }
            }
        }
    }
}
