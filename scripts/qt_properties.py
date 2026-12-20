"""Refresh the offline catalog with Python and PySide6. No runtime dependency."""
import json
from pathlib import Path

from PySide6 import QtCore, QtGui, QtWidgets

ROOT = Path(__file__).resolve().parents[1]
CLASSES = """
QWidget QDialog QMainWindow QPushButton QLabel QLineEdit QTextEdit QPlainTextEdit
QCheckBox QRadioButton QComboBox QListWidget QTableWidget QTreeWidget QProgressBar
QSlider QSpinBox QDateEdit QGroupBox QVBoxLayout QHBoxLayout QGridLayout QFormLayout
QSplitter QScrollArea QTabWidget QFrame QToolBar QToolButton QDoubleSpinBox QTimeEdit
QDateTimeEdit QStackedWidget QToolBox QScrollBar QDial QTreeView QTableView QListView
QTextBrowser QDockWidget QStatusBar QMenuBar QMenu QDialogButtonBox QCalendarWidget
""".split()


def catalog():
    bases, classes, enums = {}, {}, {}
    for name in CLASSES:
        m = getattr(QtWidgets, name).staticMetaObject
        chain = classes[name] = []
        while m and m.className() != 'QObject':
            base = m.className()
            chain.append(base)
            if base not in bases:
                props = bases[base] = {}
                for i in range(m.propertyOffset(), m.propertyCount()):
                    p = m.property(i)
                    if not (p.isWritable() and p.isDesignable()):
                        continue
                    typ = p.typeName()
                    props[p.name()] = typ
                    if p.isEnumType():
                        e = p.enumerator()
                        enums[typ] = [e.scope() + '::' + e.key(j) for j in range(e.keyCount())]
            m = m.superClass()
    bases['QWidget']['visible'] = 'bool'
    enums['QCursor'] = ['Qt::' + k for k in QtCore.Qt.CursorShape.__members__
                        if k not in ('LastCursor', 'BitmapCursor', 'CustomCursor')]
    keys = {t.__name__: list(t.__members__) for t in (
        QtWidgets.QSizePolicy.Policy, QtGui.QPalette.ColorRole,
        QtCore.QLocale.Language, QtCore.QLocale.Country)}
    return dict(version=QtCore.qVersion(), classes=classes, bases=bases, enums=enums, keys=keys)


if __name__ == '__main__':
    path = ROOT / 'lua' / 'qt-assistant' / 'core' / 'qt_properties.json'
    path.write_bytes((json.dumps(catalog(), indent=2, sort_keys=True) + '\n').encode())
