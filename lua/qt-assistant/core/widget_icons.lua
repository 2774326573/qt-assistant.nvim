-- Nerd Font glyph, portable label, and a colorscheme-provided highlight.
local icons = {
    QMainWindow = { "", "窗", "Title" },
    QDialog = { "", "框", "Title" },
    QWidget = { "", "容", "Type" },
    QFrame = { "", "框", "Type" },
    QGroupBox = { "", "组", "Type" },
    QToolBar = { "", "工", "DiagnosticWarn" },
    QMenuBar = { "", "菜", "DiagnosticWarn" },
    QMenu = { "", "菜", "DiagnosticWarn" },
    QStatusBar = { "", "态", "DiagnosticWarn" },
    QAction = { "", "动", "DiagnosticWarn" },
    QGridLayout = { "", "网", "DiagnosticInfo" },
    QVBoxLayout = { "", "纵", "DiagnosticInfo" },
    QHBoxLayout = { "", "横", "DiagnosticInfo" },
    QFormLayout = { "", "表", "DiagnosticInfo" },
    QSplitter = { "", "分", "Type" },
    QTabWidget = { "", "页", "Type" },
    QScrollArea = { "", "滚", "Type" },
    QSpacerItem = { "", "隔", "Comment" },
    QPushButton = { "", "钮", "Function" },
    QLabel = { "", "签", "String" },
    QLineEdit = { "", "输", "Special" },
    QTextEdit = { "", "文", "Special" },
    QCheckBox = { "", "选", "Special" },
    QRadioButton = { "", "单", "Special" },
    QComboBox = { "", "下", "Special" },
    QListWidget = { "", "列", "Type" },
    QTreeWidget = { "", "树", "Type" },
    QTableWidget = { "", "表", "Type" },
    QSlider = { "", "滑", "Special" },
    QProgressBar = { "", "进", "Special" },
    QSpinBox = { "", "数", "Special" },
    QDateEdit = { "", "日", "Special" },
}
icons.QTextBrowser = icons.QTextEdit
icons.QPlainTextEdit = icons.QTextEdit
icons.QToolButton = icons.QPushButton
icons.QListView = icons.QListWidget
icons.QTreeView = icons.QTreeWidget
icons.QTableView = icons.QTableWidget
local center = { "", "中", "Title" }
local custom = { "", "件", "Type" }

local M = {}
function M.get(kind, role)
    local spec = role == "中心控件" and center or icons[kind] or custom
    local enabled = vim.g.qt_assistant_icons
    if enabled == nil then
        enabled = vim.g.have_nerd_font
    end
    if enabled == false or enabled == 0 then
        return spec[2], spec[3]
    end
    return spec[1], spec[3]
end
return M
