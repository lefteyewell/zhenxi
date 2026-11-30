# -*- coding: utf-8 -*-
"""生成应用图标：精修相机母版（1024px）→ 多尺寸 PNG + 多尺寸 .ico。

- 母版用 QPainter 离屏绘制（与 main.py 运行时回退图标同一意象：蓝底圆角机身+镜头+取景器），
  精修点：顶部玻璃高光、镜头三环（白圈/亮环/深芯+芯部高光点）、机身描边。
- 输出：
    photo_manager/resources/app.ico                    （Windows exe 嵌入 + 窗口图标）
    photo_manager/resources/icons/photo-manager-N.png  （Linux .desktop / 托盘）
- 幂等：重跑覆盖。仅构建期使用，运行时不依赖本脚本。
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image
from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QColor, QGuiApplication, QLinearGradient, QPainter,
                           QPainterPath, QPen, QRadialGradient)
from PySide6.QtWidgets import QApplication

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "photo_manager" / "resources"
ICON_DIR = RES / "icons"
SIZES = (16, 24, 32, 48, 64, 128, 256)
MASTER = 1024  # 母版边长（所有几何按 64 网格设计后 ×16）


def _draw_camera(p: QPainter, s: float) -> None:
    """在边长 s 的画布上绘制精修相机。所有坐标按 64 网格设计，k = s/64。"""
    k = s / 64.0

    # 机身：圆角矩形 + 垂直渐变
    body = QRectF(2.0 * k, 10.0 * k, 60.0 * k, 46.0 * k)
    grad = QLinearGradient(body.topLeft(), body.bottomLeft())
    grad.setColorAt(0.0, QColor("#6FA9FF"))
    grad.setColorAt(0.5, QColor("#3F74E8"))
    grad.setColorAt(1.0, QColor("#2A55C7"))
    path = QPainterPath()
    path.addRoundedRect(body, 10.0 * k, 10.0 * k)
    p.setPen(QPen(QColor("#1E3E96"), 1.4 * k))          # 深色描边增加轮廓感
    p.setBrush(grad)
    p.drawPath(path)

    # 顶部玻璃高光：上半部白色渐隐（透明→20%）
    glass_rect = QRectF(3.4 * k, 11.4 * k, 57.2 * k, 20.0 * k)
    glass = QPainterPath()
    glass.addRoundedRect(glass_rect, 8.6 * k, 8.6 * k)
    hg = QLinearGradient(glass_rect.topLeft(), glass_rect.bottomLeft())
    hg.setColorAt(0.0, QColor(255, 255, 255, 70))
    hg.setColorAt(1.0, QColor(255, 255, 255, 0))
    p.setPen(Qt.NoPen)
    p.setBrush(hg)
    p.drawPath(glass)

    # 取景器凸起
    p.setPen(QPen(QColor("#1E3E96"), 1.2 * k))
    p.setBrush(QColor("#4E86F2"))
    p.drawRoundedRect(QRectF(24.0 * k, 4.0 * k, 16.0 * k, 9.0 * k),
                      3.0 * k, 3.0 * k)

    # 镜头：白外圈 → 亮蓝中环 → 深蓝芯（径向渐变）→ 芯部高光点
    cx, cy = 32.0 * k, 33.0 * k
    p.setBrush(QColor("#FFFFFF"))
    p.setPen(QPen(QColor(30, 62, 150, 60), 0.8 * k))
    p.drawEllipse(QPointF(cx, cy), 15.0 * k, 15.0 * k)
    p.setBrush(QColor("#8CBCFF"))
    p.setPen(Qt.NoPen)
    p.drawEllipse(QPointF(cx, cy), 11.6 * k, 11.6 * k)
    core = QRadialGradient(QPointF(cx - 2.6 * k, cy - 2.6 * k), 9.2 * k)
    core.setColorAt(0.0, QColor("#3E6FD9"))
    core.setColorAt(1.0, QColor("#16295F"))
    p.setBrush(core)
    p.drawEllipse(QPointF(cx, cy), 8.6 * k, 8.6 * k)
    p.setBrush(QColor(255, 255, 255, 200))
    p.drawEllipse(QPointF(cx - 2.8 * k, cy - 2.8 * k), 2.1 * k, 2.1 * k)

    # 快门指示灯（机身右上角，小巧点缀）
    p.setBrush(QColor("#FFD75E"))
    p.drawEllipse(QPointF(52.0 * k, 16.5 * k), 2.2 * k, 2.2 * k)


def render_master() -> Image.Image:
    app = QApplication.instance() or QApplication(["--platform", "offscreen"])
    from PySide6.QtGui import QPixmap
    pm = QPixmap(MASTER, MASTER)
    pm.fill(QColor(0, 0, 0, 0))
    p = QPainter(pm)
    p.setRenderHint(QPainter.Antialiasing)
    p.setRenderHint(QPainter.SmoothPixmapTransform)
    _draw_camera(p, float(MASTER))
    p.end()
    # 母版仅经内存转交 PIL，不落盘（避免 100KB 母版混入随包资源）
    from PySide6.QtCore import QBuffer
    buf = QBuffer()
    buf.open(QBuffer.ReadWrite)
    pm.save(buf, "PNG")
    import io
    return Image.open(io.BytesIO(bytes(buf.data())))


def main() -> None:
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    master = render_master()

    pngs = []
    for size in SIZES:
        img = master.resize((size, size), Image.LANCZOS)
        out = ICON_DIR / f"photo-manager-{size}.png"
        img.save(out, "PNG")
        pngs.append(img)

    # 多尺寸 .ico：基准用最大帧（Pillow 要求 base ≥ 各 append 帧才能全量写入）
    ico_frames = [Image.open(ICON_DIR / f"photo-manager-{s}.png") for s in SIZES]
    ico_path = RES / "app.ico"
    ico_frames[-1].save(ico_path, format="ICO",
                        append_images=ico_frames[:-1],
                        sizes=[(s, s) for s in SIZES])
    print("ICON_OK", ico_path, ico_path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
