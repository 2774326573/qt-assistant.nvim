"""Offscreen integration check. Accepts a widget_window.model JSON snapshot on stdin."""
import sys
import json
import os
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "windows" if sys.platform=="win32" else "offscreen"
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lua" / "qt-assistant" / "core"))
from widget_window import W, Window, STYLE, Qt
from PySide6.QtTest import QTest

app = W.QApplication([])
app.setStyle("Fusion")
app.setStyleSheet(STYLE)
window = Window(json.loads(sys.stdin.buffer.readline()))
window.setAttribute(Qt.WA_DontShowOnScreen)
window.show()
app.processEvents()
by = {n["name"]:i for i,n in window.nodes.items()}
tiles = [window.objects[by[f"tile[{i}]"]] for i in range(4)]
assert all(t.isVisible() and t.width()>0 for t in tiles)
assert all(a.x()+a.width()<=b.x() for a,b in zip(tiles,tiles[1:]))
i = by["value[0]"]
QTest.mouseClick(window.objects[i], Qt.LeftButton)
assert window.current == i
window.key.setCurrentText("text")
window.value.setText("98.6")
window.apply()
app.processEvents()
assert window.objects[i].text() == "98.6"
assert window.objects[by["value[1]"]].text() != "98.6"
window.reset()
app.processEvents()
assert window.objects[i].text() != "98.6"
if any(n.get("paint") for n in window.nodes.values()):
    from widget_checker import CheckerCanvas
    pane = next(i for i,n in window.nodes.items() if n.get("paint"))
    window.select(pane)
    app.processEvents()
    canvas = window.objects[pane]
    assert isinstance(canvas, CheckerCanvas)
    spec = window.nodes[pane]["paint"]
    assert canvas.values["message"] == spec["message"]
    assert not canvas.dark
    def verify(dark):
        app.processEvents()
        canvas = window.objects[pane]
        picture = canvas.grab().toImage()
        assert canvas.dark == dark
        assert picture.pixelColor(6,6).name() == spec["shade"][dark]
        assert picture.pixelColor(spec["cell"]+6,6).name() == spec["light"][dark]
        if spec.get("files"):
            assert not canvas.scaled.isNull()
            assert canvas.scaled.height() <= canvas.height()//3
    verify(False)
    window.dark.click()
    window.compact.click()
    verify(True)
    assert window.objects[pane].compact
    window.select(by["value[1]"])
    window.key.setCurrentText("text")
    window.value.setText("123")
    window.apply()
    app.processEvents()
    window.select(pane)
    assert window.objects[pane].values["ok"] == "123"
    window.key.setCurrentText("badge")
    window.value.setText("OK")
    window.apply()
    app.processEvents()
    assert window.objects[pane].values["badge"] == "OK"
    window.reset()
    verify(False)
    assert not window.objects[pane].compact
    print("Checker painting, theme, overlay, live update and reset passed")
window.close()
print("Native layout, selection, edit isolation and reset passed")
