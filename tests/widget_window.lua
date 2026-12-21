-- Run from plugin root with nvim --headless -u NONE -i NONE -n --cmd "set rtp^=." -l tests/widget_window.lua
local window = require("qt-assistant.core.widget_window")
local model = window.model({cpp="sample.cpp", header=[[
class Surface : public QWidget {
    void paintEvent(QPaintEvent *e) override {
        QPainter p(this);
        const QColor light = night ? QColor(10,20,30) : QColor(230,240,250);
        const QColor shade = night ? QColor(31,41,51) : QColor(211,221,231);
        constexpr int kCell = 12;
        p.fillRect(rect(),light);
        for (int row=0; row*kCell<height(); ++row) {
            for (int x=(row % 2)*kCell; x<width(); x+=2*kCell)
                p.drawRect(x,row*kCell,kCell,kCell);
        }
        p.drawText(rect(),Qt::AlignCenter,QStringLiteral("Sample"));
        if (compact) paint_compact_overlay(p);
    }
};
]], source=[[
auto* preview = new Surface(false,this);
auto* row = new QHBoxLayout(this);
for (int i=0; i<4; ++i) {
    auto* tile = new QWidget(this);
    auto* box = new QVBoxLayout(tile);
    auto* value = new QLabel("-",tile);
    values[i] = value;
    box->addWidget(value);
    row->addWidget(tile);
}
values[0]->setText(metrics.current);
values[1]->setText(stats.ok);
]]})
assert(model.nodes[1].paint.cell==12 and model.nodes[1].paint.message=="Sample")
local exe = vim.fn.has("win32")==1 and "py" or "python3"
local r = vim.system({exe,"-I","-B","tests/widget_window.py"},{stdin=vim.json.encode(model)}):wait(10000)
assert(r.code==0,r.stderr)
assert(r.stdout:find("98.6",1,true) and r.stdout:find("reset",1,true))
print(r.stdout)
