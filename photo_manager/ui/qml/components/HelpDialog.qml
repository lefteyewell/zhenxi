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

/* 使用说明：新手向操作手册（内容与 GUI 实际功能一一对应）。
   0.7.3b：与帮助菜单「使用说明…」同名；内容改提纲式——左侧目录
   点章节、右侧显示该章正文（此前 15 章一页滚到底，太长难找）。 */
Popup {
    id: root

    objectName: "helpDialog"

    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: 820
    /* 0.7.9b：高度自适应（上限 724，16 章目录 16×34px 可完整放下；
       小屏时目录区自身可滚动） */
    height: parent ? Math.max(560, Math.min(724, parent.height - 48)) : 640
    padding: 0

    /* 中文序号（目录按位置重编号用）：1→一 … 10→十 … 16→十六 */
    function _zhNum(n) {
        var d = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
        if (n < 10) return d[n]
        if (n === 10) return "十"
        return "十" + d[n - 10]
    }

    /* 目录标题按位置重编号：剥掉键里原有的「X、」/「N. 」前缀，
       按当前下标重算（键本体不动，不影响 I18n 查表） */
    function _tocTitle(t, idx) {
        var m = t.match(/^([一二三四五六七八九十]+、|\d+\.\s*)/)
        if (!m) return t
        var rest = t.substring(m[0].length)
        return /^\d/.test(m[0]) ? (idx + 1) + ". " + rest
                                : _zhNum(idx + 1) + "、" + rest
    }

    /* 0.7.3b：分章内容（字符串与旧版逐字一致，仅按章拆分数组化）。
       0.7.9b：「运行环境与空间需求」移到第一章（用户要求：硬件需求排第一，
       空间公式放最前）；目录序号由显示层按位置重算（键不动、不影响 I18n）。 */
    property var sections: [
        { t: I18n.tr("十六、运行环境与空间需求"), h:
              /* 0.7.9：硬件/空间要求与便携性说明 */
              I18n.tr("<b>十六、运行环境与空间需求</b><br/>") +
              I18n.tr("· <b>空间需求速算公式</b>：程序所在盘 ≈ <b>程序本体</b> + <b>照片张数 × 50~100KB</b> + <b>库数据库大小 × 备份份数</b><br/>") +
              I18n.tr("　　程序本体：Windows 约 1.7GB ／ 麒麟约 1.6GB<br/>") +
              I18n.tr("　　照片张数 × 50~100KB：缩略图等衍生品，与照片文件大小无关<br/>") +
              I18n.tr("　　备份占用：库数据库大小 × 备份份数（默认 3，见 设置 → 库与备份）<br/>") +
              I18n.tr("　　<b>程序本身不放在系统盘时，程序本身对系统盘占用几乎为 0</b>。<br/>") +
              I18n.tr("　　示例：3 万张照片 ≈ 1.7GB + 1.5~3GB + 备份额外若干 → 预留 8GB 很宽裕。<br/>") +
              I18n.tr("· <b>硬件要求</b>：普通多核 CPU、8GB 以上内存即可流畅使用；语义搜索、人脸识别等离线 AI 功能由随包模型在本机完成，<b>无需显卡、无需联网</b>（有独立显卡时部分分析更快，但没有也完全可用）。<br/>") +
              I18n.tr("· <b>安装方式与系统盘</b>：绿色解压即用，无安装器，解压到哪个盘完全自选；不往系统目录写入任何文件（配置存注册表仅几 KB），<b>程序本身不放在系统盘时，程序本身对系统盘占用几乎为 0</b>。<br/>") +
              I18n.tr("· <b>程序本体大小</b>：Windows 版解压后约 1.7GB，麒麟版约 1.6GB——其中离线模型约 790MB（语义搜索 Chinese-CLIP 约 727MB、人脸识别约 38MB、离线地名库 24MB），其余为运行时组件。<br/>") +
              I18n.tr("· <b>数据增长（程序所在盘）</b>：数据库不是照片库，照片原图<b>不会被复制到数据库内</b>；程序目录的 data/ 只存衍生品——缩略图、人脸小头像、库数据库，按照片<b>数量</b>线性增长、与照片文件大小无关，每张约 50~100KB（一万张约 0.5~1GB，十万张约 5~10GB）。建议程序所在盘预留 3GB 起、大库酌情加大。<br/>") +
              I18n.tr("· <b>照片库根目录的影响</b>（设置 → 照片库根目录）：只有设置了根目录<b>且勾选“导入时复制照片到照片库根目录”</b>，导入时不在任何根目录下的照片才会按“源文件夹名/子路径”<b>复制一份</b>存入根目录（该盘占用约增加照片原图总大小）；<b>否则不额外占用任何空间</b>。空间不足时可添加多个根目录（某个根满了自动改用其他有空间的根）或取消勾选该开关。导入前会自动检查照片库空间与数据库增长空间，不足时预警并暂停导入。<br/>") +
              I18n.tr("· <b>备份占用</b>：每次正常退出会自动备份照片库数据库到 data/backups/，只保留最近 N 份（默认 3，见 设置 → 库与备份），更旧的自动删除。每份约为整个库数据库的大小，即备份最多占用库数据库 × N；库很大时可调小份数，或用菜单「备份到…」存到其他盘。<br/>") +
              I18n.tr("· <b>搬到新位置</b>：磁盘空间不足时，完全退出软件后把整个程序文件夹复制/移动到新位置即可，data/（库、缩略图、备份）随目录一起走；只要照片本身不挪动，库内记录的绝对路径继续有效，首次启动一切照旧，<b>无需重新扫描</b>。搬完建议删除或改名旧目录（避免两份混淆），并把快捷方式指向新位置。")
        },
        { t: I18n.tr("一、快速开始"), h:
              I18n.tr("<b>一、快速开始</b><br/>") +
              I18n.tr("1. 点菜单“<b>文件 → 添加照片文件夹…</b>”，选择存放照片的文件夹，稍等片刻；<br/>") +
              I18n.tr("2. 扫描完成后，中间区域会显示全部照片（按拍摄时间倒序）；<br/>") +
              I18n.tr("3. 点击任意照片查看右侧详情；在顶部搜索框输入关键词即可筛选。<br/>") +
              I18n.tr("4.（可选）在“<b>设置 → 照片库根目录</b>”添加照片集中保存盘并勾选“导入时复制照片到照片库根目录”：好处是新导入的照片会自动按“源文件夹名/子路径”归档复制进根目录——照片集中一处、便于备份与整理；支持添加多个根目录，某个根空间不足时自动改用其他有空间的根，多盘扩容无需操心。<br/>") +
              I18n.tr("5. 对存储空间的影响：不勾选“导入时复制照片到照片库根目录”时照片留在原位置，任何盘都不多占；勾选后根目录所在盘会多出一份照片原图的占用，空间不够时添加新根目录或取消勾选即可。对系统空间的影响：程序绿色便携、不写系统目录，<b>程序本身不放在系统盘时，程序本身对系统盘占用几乎为 0</b>。<br/><br/>")
        },
        { t: I18n.tr("二、添加照片"), h:
              I18n.tr("<b>二、添加照片</b><br/>") +
              I18n.tr("· 菜单“文件 → 添加照片文件夹…”→ 选文件夹 → 自动扫描；<b>可勾选“包含子文件夹”</b>") +
              I18n.tr("（默认勾选，取消后只扫描所选文件夹的顶层）；<br/>") +
              I18n.tr("· <b>导入机制</b>：只处理<b>图片格式白名单</b>内的文件") +
              I18n.tr("（图片：jpg/png/heic/heif/avif/jxl/fits/webp/tif/bmp/gif/mpo/psd + 44 种相机 RAW；视频：mp4/mov/mkv/avi/webm 等；PhotoCD/FLIF/BPG/JBIG 等极冷门格式需系统装有 ImageMagick 兜底），")
              + I18n.tr("<b>其他任何非图片/视频文件一律不读取、不分析、不复制</b>，仅在遍历目录时跳过；<br/>") +
              I18n.tr("· <b>JPEG XL（.jxl）开箱即支持</b>：随包内置 libjxl 官方解码器（djxl，BSD 开源许可），无需额外安装；装有 pillow-jxl-plugin 时自动优先走插件。<br/>") +
              I18n.tr("· <b>RAW/HEIC 等大图</b>：Qt 不能直接解码这些格式，打开大图时会<b>自动生成解码预览</b>（缓存于 data/previews/，长边 1920px）后显示；个别损坏文件会提示「无法预览」。<br/>") +
              I18n.tr("· <b>程序已在运行时再次启动</b>（双击图标/ exe）：不会开第二个实例，而是<b>唤起已有窗口</b>（托盘场景同样适用）。<br/>") +
              I18n.tr("· <b>视频</b>：支持常见视频格式（含 iPhone 常用的 H.265/HEVC），自动生成缩略图与时长；在信息面板点「▶ 播放」或双击缩略图，用<b>内嵌播放器</b>播放——播放解码由程序内置组件完成（Windows 走 Qt FFmpeg 后端、麒麟走 gstreamer），<b>无需安装系统解码扩展</b>；极端缺件环境自动提示并改用系统播放器。<b>0.5.51 起视频可被语义检索</b>：入库时按时长均匀抽取 5 个关键帧（信息面板可见帧带），编码为语义向量后可用「clip:文字」搜到视频、也会打场景标签。<br/>") +
              I18n.tr("· 只读取信息、生成缩略图，<b>不会删除、移动或修改原照片</b>；<br/>") +
              I18n.tr("· 再次扫描同一文件夹只会补充新增的照片，不会重复添加；<br/>") +
              I18n.tr("· 菜单“文件 → 管理路径…”可查看已纳入管理的文件夹（树状展示，点击节点展开/收起）。<br/><br/>")
        },
        { t: I18n.tr("三、浏览照片"), h:
              I18n.tr("<b>三、浏览照片</b><br/>") +
              I18n.tr("左侧导航分三组：<br/>") +
              I18n.tr("· <b>浏览</b>：全部照片（按拍摄时间倒序，向下滚动自动加载更多）、按文件夹；<br/>") +
              I18n.tr("· <b>按内容分类</b>：事件、重复、人物、地点、设备、标签；<br/>") +
              I18n.tr("· <b>时间与统计</b>：时间线、相册、回忆、作废（不删除）、已导出、统计、地图、回收站。<br/>") +
              I18n.tr("说明：<br/>") +
              I18n.tr("· <b>按文件夹</b>：点开即按计算机目录树（系统浏览器式）浏览；可切换 <b>仅已添加</b>") +
              I18n.tr("（只看已纳入管理的文件夹及其父/子文件夹）或 <b>全部</b>（显示所有文件夹，未添加的显示为灰色）；<br/>") +
              I18n.tr("· <b>事件</b>：按拍摄时间自动聚类的照片组；<b>人物</b>：按人脸聚类；<b>地点</b>：按 GPS 坐标聚合；") +
              I18n.tr("<b>设备</b>：按相机型号；<b>标签</b>：按标签；<b>重复</b>：查找内容相同或相似的照片（只报告、不删除）；<br/>") +
              I18n.tr("· <b>时间线</b>：按 年→月→天 层级浏览；<b>统计</b>：库统计面板（照片/人脸/标签/评级分布等）；<br/>") +
              I18n.tr("· <b>地图</b>：离线 GPS 散点，按经纬度浏览带坐标照片，点击查看；<br/>") +
              I18n.tr("· <b>回收站</b>：移出管理的照片，可“全部恢复”一键重导入；<br/>") +
              I18n.tr("· 进入事件/人物/地点/设备/标签/月份等照片页时顶部显示“‹ 返回”，一键回到来源页；<br/>") +
              I18n.tr("· 照片右下角标记：◎×N 表示人脸数，文 表示含识别文字——全部标志含义可随时点顶栏「图例」按钮查看。<br/><br/>")
        },
        { t: I18n.tr("四、搜索照片"), h:
              I18n.tr("<b>四、搜索照片</b><br/>") +
              I18n.tr("顶部搜索框直接输入即可，支持：<br/>") +
              I18n.tr("· 普通关键词：文件名、相机型号、OCR 文字；<br/>") +
              I18n.tr("· tag:旅行 —— 按标签搜索；层级标签用 / 分隔（如「旅行/北京」），输入父节点名（如 旅行）会匹配其所有子孙节点；<br/>") +
              I18n.tr("· person:王老师 —— 按人物搜索；未命名人物可用界面显示的编号（如 person:3 即「人物 3」）；<br/>") +
              I18n.tr("· date:2025-03-02 —— 某一天拍摄；<br/>") +
              I18n.tr("· dates:2025-01-01..2025-06-30 —— 日期范围；<br/>") +
              I18n.tr("· camera:sony —— 按相机品牌搜索；<br/>") +
              I18n.tr("· faces:2 —— 按人脸数量搜索；<br/>") +
              I18n.tr("· rating:4 —— 评分≥4 星；flag:pick —— 精选；flag:reject —— 排除；<br/>") +
              I18n.tr("· flag:archive / archived:yes —— 仅看已作废（语法保留 archive 字样）；archived:no —— 仅看未作废；<br/>") +
              I18n.tr("· color:red（或 color:红/黄/绿/蓝/紫）—— 按色标筛选；color:none —— 未打色标；<br/>") +
              I18n.tr("· clip:一张海边日落的照片 —— 中文语义搜索（默认开启「自动语义索引」：扫描入库后自动生成向量，在设置里打开开关也会立即为已有照片补跑；也可在工具中心手动「生成语义向量」）；<br/>") +
              I18n.tr("· ext:jpg —— 按文件类型搜索；<br/>") +
              I18n.tr("· 排除：-tag:草稿 —— 不要带此标签的；<br/>") +
              I18n.tr("· 组合：tag:旅行 person:王老师 —— 多个条件空格隔开；<br/>") +
              I18n.tr("· 输入时下方会弹出联想建议，点击即可搜索。<br/>") +
              I18n.tr("也可用菜单“<b>搜索 → 高级搜索…</b>”按标签/人物/旗标/类型/日期组合筛选；") +
              I18n.tr("搜索菜单还提供快捷入口：今天/本周拍摄、带文字、带人脸、精选照片、已评级(≥1★)、高评分(≥4★)。<br/><br/>")
        },
        { t: I18n.tr("五、评级与旗标"), h:
              I18n.tr("<b>五、评级、精选与排除</b><br/>") +
              I18n.tr("· 右侧详情点击星标 <b>1–5★</b> 给照片评级；点“精选”/“排除”按钮打旗标；<br/>") +
              I18n.tr("· 顶部筛选条（chip）：全部 / 精选 / 排除 / 已评级，点击即切换对应视图；<br/>") +
              I18n.tr("· 搜索菜单快捷：精选照片、已评级(≥1★)、高评分(≥4★)；<br/>") +
              I18n.tr("· 大图查看器内快捷键：<b>1–5</b> 评级、<b>0</b> 清除评级、<b>P</b> 精选、<b>X</b> 排除、<b>U</b> 取消旗标。<br/><br/>")
        },
        { t: I18n.tr("六、大图查看器"), h:
              I18n.tr("<b>六、大图查看器与幻灯片</b><br/>") +
              I18n.tr("· <b>点击图库中的照片</b>只在右侧信息面板显示详情，<b>不会弹出大图</b>；<br/>") +
              I18n.tr("· <b>点击右侧信息面板中的照片预览图</b>（或右键照片选“打开大图”）打开<b>大图查看器</b>（独立窗口）；<br/>") +
              I18n.tr("· <b>← / →</b> 切换上一张 / 下一张；<b>Esc</b> 关闭；打开与翻页默认「适应窗口」，可自由缩放；<br/>") +
              I18n.tr("· 点“幻灯片 ▶”按钮播放/暂停，自动轮播当前照片集；<br/>") +
              I18n.tr("· 查看器中同样可评级、精选/排除、指派人脸。<br/><br/>")
        },
        { t: I18n.tr("七、选择与右键"), h:
              I18n.tr("<b>七、选择、右键菜单与快捷键</b><br/>") +
              I18n.tr("· 选择：<b>Ctrl+点击</b> 多选；<b>Shift+点击</b> 范围选择；<b>Ctrl+A</b> 全选当前已加载；<b>Esc</b> 清空选择；")
              + I18n.tr("选中后底部批量条里点「<b>反选</b>」可翻转选中（取消已选、选中其余）；<br/>") +
              I18n.tr("· <b>分组视图</b>（工具栏开关，0.5.55）：全部照片视图下按<b>文件夹分组</b>显示，")
              + I18n.tr("点组头卡片可<b>折叠/展开</b>该组；与排序互相独立（开关状态会记住，默认关）；<br/>") +
              I18n.tr("· 选中后顶部出现<b>批量操作条</b>（已选 N 张）：批量打标签 / 导出所选 / 移出所选 / 清除选择；<br/>") +
              I18n.tr("· 右键任意照片弹出菜单：打开大图 / 查找语义相似照片 / 批量打标签 / 添加到相册 / 色标 /<br/>") +
              I18n.tr("  导出所选 / 移出所选 / 复制所选路径；<br/>") +
              I18n.tr("· <b>色标</b>：给照片打红/黄/绿/蓝/紫彩色标记（缩略图左上角圆点），可用 color: 语法筛选；<br/>") +
              I18n.tr("· <b>查找语义相似照片</b>：按语义内容找主题相近的照片（如同为海滩、同为猫；需先生成语义向量）；<br/>") +
              I18n.tr("· <b>相册</b>：左侧导航「相册」新建自己的分组，选中照片右键「添加到相册」；<br/>") +
              I18n.tr("  相册只存引用，不会复制/移动/删除任何照片文件，删除相册照片完全不受影响。<br/>") +
              I18n.tr("· 全局快捷键：<b>Ctrl+F</b> 聚焦搜索框、<b>Ctrl+A</b> 全选、<b>Esc</b> 清空选择。<br/><br/>")
        },
        { t: I18n.tr("八、详情与标签"), h:
              I18n.tr("<b>八、照片详情与标签</b><br/>") +
              I18n.tr("· 点击照片，右侧显示拍摄时间、相机、镜头、参数、尺寸、位置、人脸数、OCR 文字等；<br/>") +
              I18n.tr("· 在右侧“标签”输入框输入文字（如：家人）回车或点“加”，即可给照片打标签；<br/>") +
              I18n.tr("· 同一照片多张人脸可<b>逐脸区分</b>：信息面板的人脸裁剪列表 + 大图人脸框叠加 + 指派弹窗，") +
              I18n.tr("把每张脸单独指派到某个人物，不再整张照片一起移动；<br/>") +
              I18n.tr("· <b>低质量人脸清理</b>（工具中心）：列表支持<b>点击行勾选</b>多选，顶部「全选 / 反选」，") +
              I18n.tr("底部「隐藏选中 / 删除选中标签」只作用于勾选项（另有隐藏全部 / 删除全部）；<br/>") +
              I18n.tr("· 打过标签的照片可用 tag:标签名 快速找回；<br/>") +
              I18n.tr("· <b>人物页多选</b>：点顶栏「选择」进入多选，勾选多个人物后可批量合并 / 删除；多选期间右侧信息栏顶替为「已选人物」清单（头像 / 名称 / 照片数，勾选即时增减，点行上 ✕ 也可取消勾选），退出选择或离开人物页自动恢复；<br/>") +
              I18n.tr("· <b>疑似重复人物</b>（同一人被拆成多组）：人物页点「选择」勾选 <b>1 个人物</b>后点「查找疑似重复」按人查（快，后台进行，可关闭弹窗，完成后底部提示）；未勾选或勾选多个人物时该按钮不可用。合并方向：恰有一方改过名时并入该方并保留名称，否则并入照片数多的一方；只改归属标签、照片不动；<br/>") +
              I18n.tr("· <b>人脸搜图</b>：点顶部搜索框左侧的「人脸搜图」按钮（或菜单「搜索 → 上传人脸搜图…」），选一张含人脸的图片，按人脸相似度找出库内含同一人物的照片；图中有多张脸时会弹出人脸选择器，点选其中一张进行搜索；结果页可切换「按相似度」平铺或「按人物」分组（组内仍按相似度、每组可折叠）。<br/><br/>")
        },
        { t: I18n.tr("九、导出与备份"), h:
              I18n.tr("<b>九、导出、备份与移出</b><br/>") +
              I18n.tr("· <b>文件 → 导出所选</b>：把选中的照片复制到指定文件夹（原片不动）；<br/>") +
              I18n.tr("· <b>文件 → 移出管理</b>：把选中的照片<b>移出管理</b>（移到指定文件夹，并从<br/>") +
              I18n.tr("索引、搜索、归类、人脸/标签中彻底清除；不会删除文件，移动前会检查目标盘空间）；<br/>") +
              I18n.tr("· <b>文件 → 立即备份</b>：把数据库（含人脸、标签、事件）备份到程序 data/backups；<br/>") +
              I18n.tr("· <b>文件 → 备份到…</b>：选择任意目录备份数据库（生成 library_日期.db）；<br/>") +
              I18n.tr("· <b>文件 → 从备份恢复…</b>：选择备份文件还原数据库（恢复前自动再备份一份）；<br/>") +
              I18n.tr("· <b>文件 → 导出/导入元数据</b>：把人物、人脸归属、事件、标签导出/恢复为 .db 文件；<br/>") +
              I18n.tr("· <b>工具 → 导出全部元数据 CSV…</b>：导出照片清单 + EXIF + 标签 + 评级/旗标（UTF-8 BOM，Excel 友好）。<br/><br/>")
        },
        { t: I18n.tr("十、界面个性化"), h:
              I18n.tr("<b>十、界面与个性化</b><br/>") +
              I18n.tr("· 顶部菜单收纳了全部功能按钮，窗口再小也不会丢失入口；<br/>") +
              I18n.tr("· “配色”下拉框：选择主题颜色；“深色/浅色”按钮：切换明暗模式。<br/><br/>")
        },
        { t: I18n.tr("十一、工具中心"), h:
              I18n.tr("<b>十一、工具中心（智能分析）</b><br/>") +
              I18n.tr("菜单“<b>工具 → 工具中心…</b>”打开：<br/>") +
              I18n.tr("· <b>自动分析</b>：按 事件聚类 → 重复检测 → 人脸识别 → 文字识别 依次运行，可随时“停止”中断（已完成阶段保留），再继续；<br/>") +
              I18n.tr("· <b>后台任务不挡操作</b>：分析运行期间可正常浏览、筛选、评级；进度弹窗点「隐藏」仅收起提示，<b>不会中断任务</b>（状态栏仍显示进度）；")
              + I18n.tr("需要互斥的操作（再次分析/备份/导出/移出等）会提示“有任务正在运行，请稍候”并排队；<br/>") +
              I18n.tr("· <b>任务队列</b>：进度弹窗列出本次待运行的全部阶段（打勾项已完成 / ▶进行中 / ·待办），一眼看清共几项、当前第几项；<br/>") +
              I18n.tr("· <b>人脸识别</b>：为未处理的照片检测人脸并提取特征；<b>文字识别（OCR）</b>：识别照片中的文字；<br/>") +
              I18n.tr("· <b>感知哈希</b>：计算照片指纹，供“重复”视图查找相似照片；<b>事件聚类</b>：按拍摄时间重新归并事件；<br/>") +
              I18n.tr("· <b>人脸聚类</b>：把同一人的多张脸归并为一位“人物”；<b>批量打标签</b>：按路径/文件名关键词统一加标签；<br/>") +
              I18n.tr("· <b>自动打标签</b>：按<b>文件路径/文件名中的场景关键词</b>自动打标签") +
              I18n.tr("（如路径含“旅行”“海边”“发布会”即打对应标签；<b>不做画面内容识别</b>）；") +
              I18n.tr("<b>批量时间校正</b>：按小时偏移整体校正拍摄时间（先“预览受影响”再“执行偏移”）；<br/>") +
              I18n.tr("· <b>重建索引</b>：检查照片是否已在系统外被删除，发现后自动从搜索与归类中排除，避免出错或崩溃；<br/>") +
              I18n.tr("· <b>检查照片文件夹</b>：对每个已登记的扫描根与照片库根重新扫描——自动收录新增的照片，") +
              I18n.tr("并对比库内数据发现<b>被人工删除</b>或改动的照片（详情可用「完整性校验」查看）。") +
              I18n.tr("把照片复制进照片文件夹后点此按钮即可收录；配合定时任务可全自动；<br/>") +
              I18n.tr("· <b>每个按钮分析哪些照片</b>：工具中心「智能分析」分区内附有逐项说明；简单说「人脸识别 / 文字识别 / 感知哈希 / 生成语义向量」是<b>增量补算</b>，「事件聚类 / 人脸聚类 / 检测照片堆叠」是<b>全库重建</b>。<br/>") +
              I18n.tr("以上计算都在后台执行，完成后照片详情、搜索结果自动刷新。<br/><br/>") +
              I18n.tr("<b>照片库根目录、定时任务与常驻</b><br/>") +
              I18n.tr("· <b>照片库根目录</b>（设置 → 照片库根目录）：可添加多个文件夹作为照片库保存路径，列表显示每个根的剩余空间，★ 为默认根；<br/>") +
              I18n.tr("· <b>导入时复制照片到照片库根目录</b>（设置 → 照片库根目录 勾选）：开启后，导入/检查时不在任何照片库根目录下的照片会按") +
              I18n.tr("「源文件夹名/子路径」整体复制到根目录（<b>只复制照片文件</b>，非图片一律不复制；") +
              I18n.tr("源照片保持原样，已在库内的照片直接就地登记）；<b>某个根磁盘空间不足时，自动改用其他有空间的根</b>") +
              I18n.tr("（按文件大小预留 256MB 余量挑选）；<br/>") +
              I18n.tr("· <b>定时任务</b>：菜单栏「<b>定时任务</b>」独立设置——选择 关闭 / 仅一次 / 每日，") +
              I18n.tr("设定执行时间，勾选「检查照片文件夹」和/或「智能分析」，到点自动执行。") +
              I18n.tr("<b>执行方式二选一</b>：<b>程序内计时</b>（默认，需程序保持运行，配合开机启动+托盘）或 ") +
              I18n.tr("<b>系统任务计划</b>（Windows 任务计划 / 麒麟 systemd 用户定时器，关机不错过、到点自动唤起程序跑完即退，不常驻内存）。") +
              I18n.tr("一次性任务执行后自动关闭；错过的每日任务下次开会自动补跑；<br/>") +
              I18n.tr("· <b>开机自动启动</b>（设置 → 启动与常驻，默认关）：开机时自动运行本程序，") +
              I18n.tr("绿色便携无需安装、无需管理员权限；启用后若移动程序文件夹，请取消勾选再重新勾选；<br/>") +
              I18n.tr("· <b>关闭窗口时最小化到托盘</b>（设置 → 启动与常驻，<b>默认开</b>）：") +
              I18n.tr("点关闭按钮会隐藏到系统托盘继续后台运行，双击托盘图标恢复窗口，右键托盘图标可退出；") +
              I18n.tr("系统不支持托盘时该选项自动失效，窗口照常关闭。<br/>") +
              I18n.tr("配合「开机自动启动」+ 托盘常驻，定时任务即可在每次开机后持续生效。<br/>")
        },
        { t: I18n.tr("十二、常见问题"), h:
              I18n.tr("<b>十二、常见问题</b><br/>") +
              I18n.tr("Q：为什么打开后没有照片？<br/>") +
              I18n.tr("A：首次使用库是空的，点菜单“文件 → 添加照片文件夹…”选择照片文件夹即可<br/>") +
              I18n.tr("（就地登记索引，不复制、不移动原文件）。<br/>") +
              I18n.tr("Q：为什么照片的人脸/文字/重复检测是空的？<br/>") +
              I18n.tr("A：扫描入库时只生成缩略图与基本信息；点“工具 → 工具中心”运行自动分析或分别运行<br/>") +
              I18n.tr("人脸识别、文字识别、感知哈希即可补齐，完成后会自动聚类事件与人物。<br/>") +
              I18n.tr("Q：备份存在哪里？恢复怎么操作？<br/>") +
              I18n.tr("A：“立即备份”存在程序 data/backups；“备份到…”可存到任意目录。恢复用<br/>") +
              I18n.tr("“文件 → 从备份恢复…”（或工具中心里的“从备份恢复”），选择备份文件即可<br/>") +
              I18n.tr("还原（恢复前会自动再备份当前库）。<br/>") +
              I18n.tr("Q：如何校正相机时间偏差 / 批量改拍摄时间？<br/>") +
              I18n.tr("A：打开“工具 → 工具中心”，在“批量时间校正”输入偏移小时数（负值向前、正值向后），<br/>") +
              I18n.tr("先点“预览受影响”确认张数，再点“执行偏移”。<br/><br/>")
        },
        { t: I18n.tr("十三、快捷键"), h:
              I18n.tr("<b>十三、键盘快捷键</b><br/>") +
              I18n.tr("· <b>Ctrl+F</b>：定位到搜索框；<b>Ctrl+A</b>：全选已加载照片；<br/>") +
              I18n.tr("· <b>空格 / 回车</b>：打开选中照片的大图（大图内 ←→ 翻页，Esc 关闭）；<br/>") +
              I18n.tr("· <b>1~5 / 0</b>：大图内评级（0 清除）；<b>P / X / U</b>：精选 / 排除 / 清除旗标；<br/>") +
              I18n.tr("· <b>Delete / Backspace</b>：大图内排除 / 清除旗标（可逆，程序内不删除原图）；<br/>") +
              I18n.tr("· <b>F5</b>：刷新当前视图；<b>Ctrl+,</b>：打开设置；<b>Esc</b>：关闭弹窗。<br/><br/>")
        },
        { t: I18n.tr("十四、实用技巧"), h:
              I18n.tr("<b>十四、实用技巧</b><br/>") +
              I18n.tr("· <b>一行搜索找照片</b>：条件空格隔开任意组合——person:王老师 gps:杭州（某人某地）、") +
              I18n.tr("faces:>3（合影）、ext:raw（只看 RAW 底片）、烟花 -tag:草稿（减号=排除）；<br/>") +
              I18n.tr("· <b>忘了文件名？</b>用中文描述画面：clip:夕阳下的湖面——语义搜索按内容找图；<br/>") +
              I18n.tr("· <b>找截图/票据</b>：OCR 已识别图内文字，直接搜“发票”“编号”等词即可；<br/>") +
              I18n.tr("· <b>选片流水线</b>：大图内 P 精选 / X 排除 → 搜 flag:pick 细看打星 → 连拍自动归组每组挑一张 → ") +
              I18n.tr("全选批量导出（选格式与短边像素）；“已导出”页留有记录，客户再要图不用重找；<br/>") +
              I18n.tr("· <b>定时任务挂机</b>：菜单栏「定时任务」定时间、勾“检查照片文件夹+智能分析”，") +
              I18n.tr("执行方式选“系统任务计划”——早上打开，新照片已入库并分析完；<br/>") +
              I18n.tr("· <b>去重瘦身</b>：工具中心 → 感知哈希 → 重复页，每组留一张最好的，其余“移出”") +
              I18n.tr("（进回收站可恢复，原图永不删除）；<br/>") +
              I18n.tr("· <b>大库不乱</b>：旧照片批量“作废”让主页只看当下（archived:yes 可回看）；“事件”页按天回忆；") +
              I18n.tr("主题照片放进相册随时放映；<br/>") +
              I18n.tr("· <b>设置技巧</b>：同一人被拆成几组 → 调低人脸聚类阈值；不同人被并成一组 → 调高（改完重跑人脸聚类）；") +
              I18n.tr("睡前挂大库 → 分析并行度设为“全速”；勾选“导入时复制照片到照片库根目录”，手机照片一扫描自动按文件夹归档；<br/>") +
              I18n.tr("· <b>省心习惯</b>：升级软件前先备份；每月跑一次完整性校验。<br/><br/>")
        },
        { t: I18n.tr("十五、例外说明"), h:
              /* 0.6.32b：集中说明易被忽略的格式/分辨率例外（用户反馈：怕没注意到） */
              I18n.tr("<b>十五、例外与特别说明</b><br/>") +
              I18n.tr("以下情况与常规照片不同，请留意：<br/>") +
              I18n.tr("· <b>大图查看的预览分辨率</b>：普通照片（JPG/PNG/WebP 等）直接显示原文件；") +
              I18n.tr("相机 RAW（43 种，含 .tif/.tiff 容器装的 RAW）、HEIC/AVIF 等 Qt 不能直接解码的格式，") +
              I18n.tr("查看器显示的是<b>最长边 1920px 的解码预览图</b>（缓存于 data/previews/）——") +
              I18n.tr("<b>放大到 100% 看细节时，清晰度以预览图为限，并非传感器原始分辨率</b>；") +
              I18n.tr("库记录的宽高、搜索、导出仍基于原图数据，不受影响。<br/>") +
              I18n.tr("· <b>极冷门格式依赖 ImageMagick</b>：PhotoCD/FLIF/BPG/JBIG 等需系统装有 ImageMagick 才能识别（FITS 已由内置解析器直接支持，HDR/EXR 多数环境可原生解码），") +
              I18n.tr("未装时这些文件会被跳过。<br/>")
        }
    ]

    property int secIdx: 0

    /* 视觉优化（显示层拆分，字符串本体不动、I18n 仍按完整串查表）：
       去掉每章首个 <b>…</b> 标题行；「·」条目转 1、2、3 加粗序号；
       0.7.9b：拆成块数组（每个编号条目一张卡片，方便阅读）。
       块类型：item=编号条目卡片 / qa=问答卡片 / head=小节标题（无卡片）/ plain=普通行卡片 */
    readonly property string _secRaw: sections[secIdx].h
    readonly property var secBlocks: {
        var m = _secRaw.match(/^<b>[\s\S]*?<\/b>(?:<br\s*\/?>\s*)+/)
        var body = m ? _secRaw.substring(m[0].length) : _secRaw
        var parts = body.split(/<br\s*\/?>/i)
        var no = 0
        var blocks = []
        for (var i = 0; i < parts.length; i++) {
            var t = parts[i]
            var core = t.replace(/[\s&#160;]+/g, "")
            if (core.length === 0)
                continue
            var lead = t.replace(/^[\s&#160;]+/, "")
            var kind = "plain"
            if (lead.charAt(0) === "·") {
                kind = "item"
                no++
                t = t.replace("·", "<b>" + no + "、</b>")
            } else if (/^\s*\d+[\.、]/.test(t)) {
                /* 行首自带编号的行（如首章 1. 2. 3.）加粗序号 */
                kind = "item"
                t = t.replace(/^(\s*)(\d+[\.、])/, "$1<b>$2</b>")
            } else if (/^Q[:：]/.test(lead) || /^A[:：]/.test(lead)) {
                kind = "qa"
            } else if (/^<b>[\s\S]*<\/b>$/.test(lead)) {
                kind = "head"
            } else if (core.length <= 8 && lead.charAt(lead.length - 1) === "：") {
                kind = "head"   /* 「说明：」这类引导行 */
            } else if (blocks.length > 0) {
                /* 续行（问答的补充行、长条目的换行）并入上一块 */
                blocks[blocks.length - 1].html += "<br/>" + t
                continue
            }
            blocks.push({ k: kind, html: t })
        }
        /* 0.7.9c：首章第一块是空间速算公式——标记为公式卡（主色描边突出） */
        if (secIdx === 0 && blocks.length > 0 && blocks[0].k === "item")
            blocks[0].k = "formula"
        return blocks
    }

    contentItem: ColumnLayout {
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            Layout.leftMargin: Theme.spacingLarge
            Layout.rightMargin: Theme.spacingMedium
            spacing: Theme.spacingSmall

            PopupDragHandle { target: root; Layout.fillWidth: true; Layout.preferredHeight: 52 }

            /* 应用徽标：主色圆底 + 「?」 */
            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 17
                color: Qt.alpha(Theme.primary, 0.14)

                Text {
                    anchors.centerIn: parent
                    text: "?"
                    font.family: Theme.fontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: Theme.primary
                }
            }

            Item { Layout.preferredWidth: Theme.spacingSmall }
            Column {
                spacing: 2
                Text {
                    /* 0.7.3b：与帮助菜单「使用说明…」同名（此前菜单叫使用说明、
                       弹窗却叫帮助中心，名称不统一） */
                    text: I18n.tr("使用说明")
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    text: I18n.tr("功能说明与操作方法（离线本地处理，不联网）")
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textDim
                }
            }
            Item { Layout.fillWidth: true }
            PMButton {
                text: I18n.tr("关闭")
                onClicked: root.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.divider
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            /* 左：章节提纲 */
            Rectangle {
                Layout.preferredWidth: 176
                Layout.fillHeight: true
                color: Theme.dark ? Qt.darker(Theme.surface, 1.15) : Qt.lighter(Theme.surface, 1.04)

                ListView {
                    id: tocList
                    anchors.fill: parent
                    anchors.topMargin: Theme.spacingSmall
                    anchors.bottomMargin: Theme.spacingSmall
                    clip: true
                    model: root.sections
                    currentIndex: root.secIdx
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Item {
                        width: tocList.width
                        height: 34

                        /* 选中浅主色底 / 悬停底 */
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: Theme.radiusSmall
                            color: tocList.currentIndex === index
                                   ? Qt.alpha(Theme.primary, 0.14)
                                   : (rowMa.containsMouse ? Theme.hover : "transparent")
                        }

                        /* 选中态左侧主色竖条 */
                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 18
                            radius: 1.5
                            color: Theme.primary
                            visible: tocList.currentIndex === index
                        }

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 6
                            verticalAlignment: Text.AlignVCenter
                            text: root._tocTitle(modelData.t, index)
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: tocList.currentIndex === index ? Font.DemiBold : Font.Normal
                            color: tocList.currentIndex === index ? Theme.primary : Theme.text
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tocList.currentIndex = index
                                root.secIdx = index
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Theme.divider
                }
            }

            /* 右：当前章节正文（0.7.9b：每个编号条目一张卡片，纯文本行为普通卡片，
               小节标题行不加卡片；「·」条目显示层转序号，不含章标题/分隔线） */
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: bodyFlick
                    anchors.fill: parent
                    anchors.margins: Theme.spacingMedium
                    anchors.rightMargin: Theme.spacingTiny
                    clip: true
                    contentHeight: bodyCol.height + 36
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: PMScrollBar { policy: ScrollBar.AlwaysOn }

                    Column {
                        id: bodyCol
                        x: 0
                        y: 0
                        width: bodyFlick.width - 12
                        spacing: 8

                        Repeater {
                            model: root.secBlocks

                            /* 单 delegate 内含 head/card 两个兄弟节点按块类型切换可见性——
                               避免跨 Component 引用 delegate 属性的作用域陷阱 */
                            delegate: Item {
                                id: blk
                                required property var modelData
                                width: bodyCol.width
                                height: blk.modelData.k === "head"
                                        ? headT.implicitHeight + 6
                                        : card.implicitHeight

                                Text {
                                    id: headT
                                    visible: blk.modelData.k === "head"
                                    width: parent.width
                                    topPadding: 6
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                    textFormat: Text.RichText
                                    wrapMode: Text.Wrap
                                    text: blk.modelData.k === "head"
                                          ? blk.modelData.html : ""
                                }

                                Rectangle {
                                    id: card
                                    visible: blk.modelData.k !== "head"
                                    width: parent.width
                                    implicitHeight: cardText.implicitHeight + 24
                                    radius: Theme.radiusSmall
                                    /* 0.7.9c：公式卡主色描边 + 淡主色底，突出显示 */
                                    color: blk.modelData.k === "formula"
                                           ? Qt.alpha(Theme.primary, Theme.dark ? 0.14 : 0.07)
                                           : (Theme.dark ? Qt.lighter(Theme.surface, 1.06) : Theme.surface)
                                    border.color: blk.modelData.k === "formula"
                                                  ? Qt.alpha(Theme.primary, 0.55) : Theme.divider
                                    border.width: 1

                                    Text {
                                        id: cardText
                                        x: 14
                                        y: 12
                                        width: parent.width - 28
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        color: Theme.text
                                        lineHeight: 1.6
                                        wrapMode: Text.Wrap
                                        textFormat: Text.RichText
                                        text: blk.modelData.k !== "head"
                                              ? blk.modelData.html : ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    onSecIdxChanged: bodyFlick.contentY = 0
}
