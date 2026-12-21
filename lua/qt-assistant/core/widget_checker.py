"""Qt renderer for the checkerboard paint profile recognized by the source scanner."""
from PySide6.QtCore import Qt, QRect
from PySide6.QtGui import QColor, QFont, QFontMetrics, QPainter, QPixmap
from PySide6.QtWidgets import QWidget, QSizePolicy


def rate_color(text, dark):
    try:
        rate = float(text.strip().replace("%", ""))
    except ValueError:
        return "#e2e8f0" if dark else "#263b59"
    for threshold, light, night in (
        (90, "#16a34a", "#4ade80"), (80, "#2563eb", "#60a5fa"),
        (60, "#d97706", "#fbbf24"), (50, "#dc2626", "#f87171"),
    ):
        if rate >= threshold:
            return night if dark else light
    return "#b91c1c" if dark else "#991b1b"


class CheckerCanvas(QWidget):
    def __init__(self, spec, props):
        super().__init__()
        self.spec, self.values = spec, props
        self.dark = props.get("dark") == "true"
        self.compact = props.get("compactOverlay") == "true"
        self.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)
        self.setMinimumSize(*( (140, 80) if self.compact else (240, 140) ))
        self.setAttribute(Qt.WA_OpaquePaintEvent)
        names = spec.get("logos") or []
        path = (spec.get("files") or {}).get(names[self.dark]) if len(names) == 2 else None
        self.logo = QPixmap(path, "PNG") if path else QPixmap()
        self.scaled = QPixmap()
        self.tile = QPixmap(2*spec["cell"], 2*spec["cell"])
        self.tile.fill(QColor(spec["light"][self.dark]))
        with QPainter(self.tile) as paint:
            side = spec["cell"]
            for offset in (0, side):
                paint.fillRect(offset, offset, side, side, QColor(spec["shade"][self.dark]))

    def resizeEvent(self, event):
        super().resizeEvent(event)
        if not self.logo.isNull():
            width = min(260, max(120, self.width()//3))
            self.scaled = self.logo.scaled(width, max(1, self.height()//3),
                                           Qt.KeepAspectRatio, Qt.SmoothTransformation)

    def paintEvent(self, event):
        size = self.screen().availableSize()
        if size.width() < 1280:
            profile = (12, 16, 8, .78)
        elif size.width() < 1600 or size.height() < 860:
            profile = (14, 18, 9, .85)
        else:
            profile = (20, 24, 14, 1.0)
        with QPainter(self) as paint:
            paint.drawTiledPixmap(event.rect(), self.tile, event.rect().topLeft())
            top = max(0, (self.height() - self.scaled.height() - 42)//2)
            if not self.scaled.isNull():
                paint.setOpacity(.9)
                paint.drawPixmap((self.width()-self.scaled.width())//2, top, self.scaled)
                paint.setOpacity(1)
            font = QFont("Microsoft YaHei", int(13*profile[3]+.5), QFont.Bold)
            paint.setFont(font)
            colors = self.spec.get("text_color", ["#6b7280", "#94a3b8"])
            paint.setPen(QColor(colors[self.dark]))
            paint.drawText(QRect(0, top+self.scaled.height()+10, self.width(), 32),
                           Qt.AlignCenter, self.values.get("message", self.spec["message"]))
            if self.compact:
                self.overlay(paint, profile)

    def overlay(self, paint, profile):
        data, night = self.values, self.dark
        width = self.width()
        step = max(13, int(20*min(1, width/420, self.height()/240)+.5))
        px, line, margin = (int(v*step/20+.5) for v in profile[:3])
        font = QFont("Microsoft YaHei")
        font.setPixelSize(max(10, px))
        font.setBold(True)
        line = max(line, font.pixelSize()+3)
        margin = max(4, margin)
        metrics = QFontMetrics(font)
        base = "#e2e8f0" if night else "#1f2937"
        rate = data.get("yield", "-")
        rows = [
            ("OK: " + data.get("ok", "-"), "#4ade80" if night else "#16a34a"),
            ("NG: " + data.get("ng", "-"), "#f87171" if night else "#dc2626"),
            ("总数: " + data.get("total", "-"), "#fbbf24" if night else "#d97706"),
            ("良率: " + rate, rate_color(rate, night)),
        ]
        block = max(metrics.horizontalAdvance(text) for text,_ in rows)
        status = data.get("status", "")
        available = max(40, width-2*margin-block-20-(metrics.horizontalAdvance(status)+8 if status else 0))
        identity = metrics.elidedText(data.get("identity",""), Qt.ElideRight, available)
        paint.setRenderHint(QPainter.Antialiasing)
        paint.setFont(font)
        align = Qt.AlignLeft | Qt.AlignVCenter
        paint.setPen(QColor(base))
        paint.drawText(QRect(margin,margin,available,line), align, identity)
        status_color = QColor(data.get("statusColor",""))
        paint.setPen(status_color if status_color.isValid() else QColor(base))
        paint.drawText(QRect(margin+metrics.horizontalAdvance(identity)+8,margin,
                             metrics.horizontalAdvance(status)+8,line), align, status)
        top = margin+line+self.spec.get("gap",2)
        for i,(text,color) in enumerate(rows):
            paint.setPen(QColor(color))
            paint.drawText(QRect(width-margin-block,top+i*line,block,line), align, text)
        badge = data.get("badge") or "未检测"
        color = QColor(data.get("badgeColor",""))
        foreground = "#ffffff"
        if not color.isValid():
            foreground = "#cbd5e1" if night else "#334155"
            color = QColor("#334155" if night else "#cbd5e1")
        font.setPixelSize(font.pixelSize()+self.spec.get("delta",2))
        paint.setFont(font)
        fm = QFontMetrics(font)
        box = QRect(margin,top,fm.horizontalAdvance(badge)+int(14*profile[3]+.5),
                    fm.height()+int(6*profile[3]+.5))
        paint.setPen(Qt.NoPen)
        paint.setBrush(color)
        paint.drawRoundedRect(box,5,5)
        paint.setPen(QColor(foreground))
        paint.drawText(box,Qt.AlignCenter,badge)
