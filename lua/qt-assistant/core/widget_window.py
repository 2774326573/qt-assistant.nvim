"""Native Qt preview of a declarative, in-memory widget snapshot."""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

# -I disables automatic script-directory imports. Use only the installed plugin directory.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from widget_checker import CheckerCanvas

from PySide6 import QtWidgets as W
from PySide6.QtCore import Qt, QEvent, QTimer, QRect
from PySide6.QtGui import QColor, QPainter, QPen, QShortcut, QKeySequence

STYLE = """
QWidget { color:#dce5f5; background:#131924; font: 14px "Microsoft YaHei UI"; }
QFrame#header, QFrame#details {background:#1b2332; border:1px solid #303d51;}
QLabel {background:transparent;}
QLabel#heading {font-weight:600; font-size:17px;}
QLabel#note {color:#96abc6; font-size:12px;}
QLabel#badge {background:#193d3c; color:#80e7cc; padding:5px 10px; border-radius:5px;}
QScrollArea, QScrollArea > QWidget > QWidget {border:none;}
QLineEdit, QComboBox, QSpinBox, QDoubleSpinBox, QTextEdit, QPlainTextEdit, QAbstractItemView {
  background:#101723; border:1px solid #394b64; border-radius:5px; padding:6px;
  selection-background-color:#256c99;}
QPushButton,QToolButton {background:#29384e; border:1px solid #405371; border-radius:5px; padding:6px 12px;}
QPushButton:hover,QToolButton:hover {background:#374f6c;}
QPushButton#primary {background:#58d7bf; color:#092c30; border:none; font-weight:600;}
QWidget#surface {background:#192233; border-radius:10px;}
QFrame#layoutHost {background:transparent;}
QFrame#card {background:#202c40; border:1px solid #364661; border-radius:7px;}
QFrame#card > QLabel {background:transparent;}
QLabel#metric {font-size:19px; font-weight:600; color:#7de3ce;}
QLabel#placeholder {background:#101929; border:1px dashed #405674; color:#93a9c9; border-radius:6px;}
QWidget:disabled {color:#8090a9;}
QSplitter::handle {background:#303d51;}
QHeaderView::section {background:#26334a; color:#b8cce6; padding:4px; border:none;}
QTableWidget {padding:0px; gridline-color:#26334a;}
QTableWidget QTableCornerButton::section {background:#26334a;}
QScrollBar {background:#111927; width:10px; height:10px;}
QScrollBar::handle {background:#44566c; border-radius:4px; min-height:20px;}
"""

def number(value, default=0, upper=1600):
    match = re.fullmatch(r"(?:[\w:]+\( *)?(\d{1,6})\)?", str(value).strip())
    return min(int(match[1]), upper) if match else default


def label(text, style=""):
    result = W.QLabel()
    result.setTextFormat(Qt.PlainText)
    result.setText(text)
    result.setObjectName(style)
    return result


def button(text, slot):
    result = W.QPushButton(text)
    result.clicked.connect(slot)
    return result


def emit(**event):
    print(json.dumps(event, ensure_ascii=True), flush=True)


class Outline(W.QWidget):
    def __init__(self, parent):
        super().__init__(parent)
        self.setAttribute(Qt.WA_TransparentForMouseEvents)
        self.setAttribute(Qt.WA_NoSystemBackground)

    def paintEvent(self, event):
        painter = QPainter(self)
        painter.setPen(QPen(QColor("#60e6ce"), 2))
        painter.drawRoundedRect(self.rect().adjusted(1, 1, -1, -1), 5, 5)
        painter.end()


class Window(W.QMainWindow):
    def __init__(self, model):
        super().__init__()
        self.setWindowTitle("Qt 助手 · " + model["title"])
        screen = W.QApplication.primaryScreen().availableGeometry()
        self.resize(min(1250,screen.width()-40), min(820,screen.height()-80))
        self.nodes = {n["id"]: n for n in model["nodes"]}
        self.children = defaultdict(list)
        self.objects = {}
        self.current = None
        self.outline = None
        self.idle = QTimer(self)
        self.idle.setSingleShot(True)
        self.idle.timeout.connect(self.close)
        self.idle.start(30 * 60_000)
        QTimer.singleShot(120 * 60_000, self, self.close)
        for n in self.nodes.values():
            self.children[n.get("parent")].append(n)
            for field in ("props", "bindings", "overrides"):
                n[field] = n.get(field) or {}
            state = n["overrides"]
            n["edits"] = state.get("edits") or {}
            n["variables"] = state.get("variables") or {}

        root = W.QWidget()
        self.setCentralWidget(root)
        page = W.QVBoxLayout(root)
        page.setContentsMargins(12, 12, 12, 12)
        top = W.QFrame()
        top.setObjectName("header")
        bar = W.QHBoxLayout(top)
        bar.addWidget(label("布局预览", "heading"))
        bar.addSpacing(10)
        bar.addWidget(label(model["title"]))
        bar.addStretch()
        bar.addWidget(label(f'{len(self.nodes)} 个节点', "note"))
        bar.addWidget(label("仅会话模拟", "badge"))
        bar.addWidget(button("关闭", self.close))
        page.addWidget(top)
        split = W.QSplitter()
        page.addWidget(split, 1)
        self.scroll = W.QScrollArea()
        self.scroll.setWidgetResizable(True)
        split.addWidget(self.scroll)
        side = W.QFrame()
        side.setObjectName("details")
        side.setMinimumWidth(288)
        panel = W.QVBoxLayout(side)
        panel.setContentsMargins(16, 18, 16, 16)
        panel.setSpacing(8)
        panel.addWidget(label("控件属性", "heading"))
        self.selector = W.QComboBox()
        self.selector.setSizeAdjustPolicy(W.QComboBox.AdjustToMinimumContentsLengthWithIcon)
        for n in self.nodes.values():
            self.selector.addItem(n["name"], n["id"])
        self.selector.currentIndexChanged.connect(lambda _: self.select(self.selector.currentData()))
        panel.addWidget(self.selector)
        self.meta = label("", "note")
        self.meta.setWordWrap(True)
        panel.addWidget(self.meta)
        self.paint_options = W.QWidget()
        toggles = W.QHBoxLayout(self.paint_options)
        toggles.setContentsMargins(0, 0, 0, 0)
        self.dark = W.QCheckBox("深色棋盘")
        self.compact = W.QCheckBox("紧凑叠加层")
        toggles.addWidget(self.dark)
        toggles.addWidget(self.compact)
        self.dark.clicked.connect(lambda on: self.toggle("dark",on))
        self.compact.clicked.connect(lambda on: self.toggle("compactOverlay",on))
        panel.addWidget(self.paint_options)
        self.table = W.QTableWidget(0, 2)
        self.table.setHorizontalHeaderLabels(["属性", "当前值"])
        self.table.verticalHeader().hide()
        self.table.horizontalHeader().setFixedHeight(30)
        self.table.setMinimumHeight(90)
        self.table.horizontalHeader().setStretchLastSection(True)
        self.table.setSelectionBehavior(W.QAbstractItemView.SelectRows)
        self.table.setEditTriggers(W.QAbstractItemView.NoEditTriggers)
        self.table.cellClicked.connect(lambda row, _: self.key.setCurrentText(self.table.item(row, 0).text()))
        panel.addWidget(self.table, 1)
        self.key = W.QComboBox()
        self.key.setEditable(True)
        self.key.currentTextChanged.connect(self.field)
        self.value = W.QLineEdit()
        self.value.returnPressed.connect(self.apply)
        panel.addWidget(self.key)
        self.binding = label("", "note")
        self.binding.setWordWrap(True)
        panel.addWidget(self.binding)
        panel.addWidget(self.value)
        row = W.QHBoxLayout()
        self.save = button("应用预览", self.apply)
        self.save.setObjectName("primary")
        row.addWidget(self.save)
        row.addWidget(button("还原", self.reset))
        panel.addLayout(row)
        self.hint = label("选择画布中的控件查看属性", "note")
        self.hint.setWordWrap(True)
        panel.addWidget(self.hint)
        panel.addWidget(button("定位源码", lambda: emit(action="locate", id=self.current)))
        inspector = W.QScrollArea()
        inspector.setWidgetResizable(True)
        inspector.setWidget(side)
        inspector.setMinimumWidth(304)
        split.addWidget(inspector)
        split.setSizes([875, 335])
        split.setChildrenCollapsible(False)
        self.build()
        self.select(next((i for i,n in self.nodes.items() if n["instance"] and "text" in n["props"]), next(iter(self.nodes))))
        W.QApplication.instance().installEventFilter(self)
        QShortcut(QKeySequence("Esc"), self, activated=self.close)

    def eventFilter(self, obj, event):
        if event.type() in (QEvent.KeyPress, QEvent.MouseButtonPress, QEvent.Wheel):
            self.idle.start()
        if event.type() == QEvent.MouseButtonPress and isinstance(obj, W.QWidget):
            while obj:
                node = obj.property("previewId")
                if node:
                    self.select(node)
                    if isinstance(obj, W.QTabWidget):
                        return False
                    return True
                obj = obj.parentWidget()
        if event.type() == QEvent.Resize and obj is self.objects.get(self.current) and self.outline:
            self.outline.setGeometry(obj.rect())
        return False

    def props(self, n):
        p = dict(n["props"])
        if n.get("paint") and n["paint"].get("overlay"):
            fields = {}
            for other in self.nodes.values():
                if other.get("paint"):
                    continue
                prop = self.props(other)
                text = prop.get("text","")
                fields[other["name"]] = text
                expr = other["bindings"].get("text","")
                if expr.startswith(("stats.","_stats.")):
                    p[expr.split(".")[-1]] = text
            title = fields.get("_header","")
            template = fields.get("_templateValue","")
            p["identity"] = title + ("　模板：" + template if template and template != "-" else "")
            p["status"] = fields.get("_cameraState","")
            if all(p.get(k,"").isdecimal() and len(p[k]) < 12 for k in ("ok","ng")):
                p["total"] = str(int(p["ok"])+int(p["ng"]))
        for key, expr in n["bindings"].items():
            if expr in n["variables"]:
                p[key] = n["variables"][expr]
            elif key == "text" and ("[动态]" in p.get(key, "") or p.get(key) == expr):
                p[key] = p.get(key, "").split(" → ")[0] if " → " in p.get(key, "") else "—"
        p.update(n["edits"])
        return p

    def build(self):
        old = self.scroll.takeWidget()
        if old:
            old.deleteLater()
        self.objects.clear()
        self.outline = None
        surface = W.QWidget()
        surface.setObjectName("surface")
        layout = W.QVBoxLayout(surface)
        layout.setContentsMargins(12, 12, 12, 12)
        for n in self.children[None]:
            layout.addWidget(self.make(n))
        self.scroll.setWidget(surface)

    def make(self, n):
        kind = n.get("base") or n["kind"]
        children = self.children[n["id"]]
        p = self.props(n)
        text = str(p.get("text", p.get("title", "")))
        if (n.get("paint") or {}).get("type") == "checker":
            w = CheckerCanvas(n["paint"], p)
        elif kind in ("QTabWidget", "QStackedWidget", "QToolBox") and children:
            w = W.QTabWidget()
            for child in children:
                w.addTab(self.make(child), child["props"].get("title",child["name"]))
        elif children and not kind.endswith("Layout") and all(
                re.fullmatch(r"-?\d+,-?\d+ \d+x\d+", c["props"].get("geometry","")) for c in children):
            w = W.QFrame()
            for child in children:
                x,y,width,height = map(int,re.findall(r"-?\d+",child["props"]["geometry"]))
                widget = self.make(child)
                widget.setParent(w)
                box = QRect(max(0,min(x,4096)),max(0,min(y,4096)),min(width,4096),min(height,4096))
                widget.setGeometry(box)
                w.setMinimumSize(max(w.minimumWidth(),box.right()+1),max(w.minimumHeight(),box.bottom()+1))
        elif children or kind.endswith("Layout"):
            w = W.QGroupBox(text) if kind == "QGroupBox" else W.QFrame()
            if kind.endswith("Layout"):
                w.setObjectName("layoutHost")
            if n["instance"] and not kind.endswith("Layout"):
                w.setObjectName("card")
            grid = kind in ("QGridLayout", "QFormLayout")
            horizontal = kind in ("QHBoxLayout","QToolBar","QMenuBar","QSplitter","QBoxLayout")
            layout = (W.QGridLayout if grid else W.QHBoxLayout if horizontal else W.QVBoxLayout)(w)
            pad = 8 if w.objectName()=="card" else 0
            if isinstance(w, W.QGroupBox):
                pad = 12
            margins = str(p.get("contentsMargins","")).split(",")
            layout.setContentsMargins(*([number(v,pad,80) for v in margins] if len(margins)==4 else [pad]*4))
            layout.setSpacing(number(p.get("spacing"),6,80))
            if children and all(c["instance"] for c in children) and horizontal:
                layout.setSpacing(max(6,layout.spacing()))
            for i,child in enumerate(children):
                widget = self.make(child)
                if grid:
                    layout.addWidget(widget,number(child.get("row"),i,512),number(child.get("col"),0,512),
                                     max(1,number(child.get("rs"),1,64)),max(1,number(child.get("cs"),1,64)))
                else:
                    layout.addWidget(widget)
        elif kind == "QLabel":
            w = label(text or ("—" if n["dynamic"] else ""))
            if n["instance"] and n["bindings"].get("text"):
                w.setObjectName("metric")
            w.setWordWrap(p.get("wordWrap")=="true")
        elif kind in ("QPushButton","QToolButton","QRadioButton","QCheckBox","QAction"):
            w = {"QCheckBox":W.QCheckBox,"QRadioButton":W.QRadioButton,
                 "QToolButton":W.QToolButton}.get(kind,W.QPushButton)()
            w.setText(text or ("图片" if "icon" in p else n["name"]))
            w.setChecked(p.get("checked")=="true")
        elif kind in ("QLineEdit","QTextEdit","QPlainTextEdit"):
            w = getattr(W,kind)()
            if kind == "QLineEdit":
                w.setText(text)
            else:
                w.setPlainText(p.get("plainText",text))
            w.setReadOnly(True)
            w.setPlaceholderText(p.get("placeholderText",""))
        elif kind in ("QComboBox","QListWidget","QTreeWidget","QTableWidget","QSpinBox","QDoubleSpinBox",
                      "QDateEdit","QTimeEdit","QDateTimeEdit","QProgressBar","QDial","QSlider","QScrollBar"):
            w = getattr(W,kind)()
            if hasattr(w,"setValue"):
                w.setValue(number(p.get("value")))
            if hasattr(w,"setOrientation"):
                w.setOrientation(Qt.Vertical if "Vertical" in p.get("orientation","") else Qt.Horizontal)
            if hasattr(w,"addItems"):
                w.addItems(str(p.get("items",text)).splitlines())
        elif kind == "QSpacerItem":
            w = W.QWidget()
            w.setSizePolicy(W.QSizePolicy.Expanding, W.QSizePolicy.Expanding)
        else:
            w = label(n["kind"] + "  ·  " + n["name"], "placeholder")
            w.setAlignment(Qt.AlignCenter)
            w.setSizePolicy(W.QSizePolicy.Expanding, W.QSizePolicy.Expanding)
            w.setMinimumSize(120,96)
        if isinstance(w,(W.QLabel,W.QLineEdit,W.QProgressBar,W.QAbstractSpinBox)) and "alignment" in p:
            flags = Qt.AlignmentFlag(0)
            for flag in re.findall(r"Align\w+", p["alignment"]):
                flags |= getattr(Qt.AlignmentFlag,flag,Qt.AlignmentFlag(0))
            if flags:
                w.setAlignment(flags)
        for attr in ("minimumWidth","minimumHeight","maximumWidth","maximumHeight","fixedWidth","fixedHeight"):
            size = number(p.get(attr),0)
            if size:
                getattr(w,"set"+attr[0].upper()+attr[1:])(size)
        for attr in ("minimumSize","maximumSize","fixedSize"):
            match = re.fullmatch(r"(\d{1,4})x(\d{1,4})",str(p.get(attr,"")))
            if match:
                getattr(w,"set"+attr[0].upper()+attr[1:])(*[min(int(v),1600) for v in match.groups()])
        w.setToolTip(p.get("toolTip") or n["name"] + " · " + n["kind"])
        w.setEnabled(p.get("enabled")!="false")
        if p.get("visible")=="false":
            w.hide()
        w.setProperty("previewId",n["id"])
        self.objects[n["id"]] = w
        return w

    def select(self, idx):
        if idx not in self.nodes:
            return
        self.current = idx
        self.selector.blockSignals(True)
        self.selector.setCurrentIndex(self.selector.findData(idx))
        self.selector.blockSignals(False)
        n = self.nodes[idx]
        p = self.props(n)
        self.meta.setText(f'{n["kind"]}   ·   {n["source"]}   ·   第 {n["line"]} 行')
        self.hint.setText("只影响当前实例，关闭 Neovim 后还原。" if n["instance"] else
                          "可模拟已识别的变量。自定义控件使用占位预览。")
        profile = n.get("paint") or {}
        self.paint_options.setVisible(bool(profile))
        self.dark.setChecked(p.get("dark")=="true")
        self.compact.setVisible(bool(profile.get("overlay")))
        self.compact.setChecked(p.get("compactOverlay")=="true")
        if profile:
            self.hint.setText("根据 paintEvent 模拟绘制。可编辑提示、状态、判定和统计值。")
        if self.outline:
            self.outline.hide()
            self.outline.deleteLater()
        w = self.objects[idx]
        self.outline = Outline(w)
        self.outline.setGeometry(w.rect())
        self.outline.show()
        self.outline.raise_()
        if w.isVisible():
            self.scroll.ensureWidgetVisible(w)
        keys = sorted(set(p) | set(n["bindings"]),key=lambda k:(k!="text",k))
        self.table.setRowCount(len(keys))
        for i,k in enumerate(keys):
            for j,s in enumerate((k,str(p.get(k,"")))):
                item = W.QTableWidgetItem(s)
                item.setToolTip(s)
                self.table.setItem(i,j,item)
        self.key.blockSignals(True)
        self.key.clear()
        self.key.addItems(keys + [k for k in ("text","alignment","visible","enabled","toolTip","minimumWidth","minimumHeight")
                                  if k not in keys])
        self.key.blockSignals(False)
        if profile:
            self.key.setCurrentText("message")
        self.field(self.key.currentText())

    def field(self, key):
        n = self.nodes[self.current]
        expr = n["bindings"].get(key)
        self.binding.setText(("模拟值 · " + expr[:100]) if expr else "属性预览值")
        self.value.setText(str(self.props(n).get(key,"")))
        allowed = bool(key and (n["instance"] or expr))
        self.value.setEnabled(allowed)
        self.save.setEnabled(allowed)

    def toggle(self, key, on):
        self.key.setCurrentText(key)
        self.value.setText("true" if on else "false")
        self.apply()

    def apply(self):
        n = self.nodes[self.current]
        key = self.key.currentText()
        expr = n["bindings"].get(key)
        if not key or not (n["instance"] or expr):
            return
        value = self.value.text()
        if key in {"visible","enabled","checked","wordWrap","dark","compactOverlay"} and value not in {"true","false"}:
            self.hint.setText("布尔属性请输入 true 或 false")
            return
        if expr:
            n["variables"][expr] = value
            n["edits"].pop(key,None)
        else:
            n["edits"][key] = value
        emit(action="set",id=self.current,key=key,value=value,variable=bool(expr))
        self.build()
        self.select(self.current)
        self.key.setCurrentText(key)

    def reset(self):
        n = self.nodes[self.current]
        n["edits"].clear()
        n["variables"].clear()
        emit(action="reset",id=self.current)
        self.build()
        self.select(self.current)


if __name__ == "__main__":
    data = json.loads(sys.stdin.buffer.readline())
    app = W.QApplication([])
    app.setStyle("Fusion")
    app.setStyleSheet(STYLE)
    window = Window(data)
    window.show()
    window.raise_()
    window.activateWindow()
    sys.exit(app.exec())
