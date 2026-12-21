-- Run with -l tests/catalog_acceptance.lua DIR. Native tools validate the generated fixtures.
local dir=assert(arg[1])
local fn,api=vim.fn,vim.api
local function put(name, data)
    fn.mkdir(vim.fs.dirname(name),'p')
    assert(fn.writefile(data,name)==0,name)
end
local function read(name) return table.concat(fn.readfile(name),'\n') end
vim.notify=function() end
local qt=require('qt-assistant')
local widgets=require('qt-assistant.core.widgets')
local cls=require('qt-assistant.core.class')
local a,b=widgets.test_catalog()
vim.list_extend(a,b)
local root={'<?xml version="1.0" encoding="UTF-8"?>','<ui version="4.0">',' <class>Fixture</class>',
    ' <widget class="QWidget" name="Fixture">','  <!-- comment','       spanning lines -->',
    '  <layout class="QVBoxLayout" name="baseLayout">','  </layout>',' </widget>','</ui>'}
local cpp={
    '#include <QWidget>', '#include <QApplication>', '#include <QVBoxLayout>',
    'class Fixture : public QWidget {',
    'public:',
    ' explicit Fixture(QWidget *parent=nullptr);',
    '};',
    'Fixture::Fixture(QWidget *parent) : QWidget(parent) {',
    '    auto *baseLayout = new QVBoxLayout(this);',
    '}',
    'int main(int argc, char **argv) { QApplication app(argc, argv); Fixture f; return 0; }',
}
local target, mode
vim.ui.select=function(items, opts, callback)
    local p=opts.prompt or ''
    local function pick(test)
        for i,x in ipairs(items) do if test(x) then return callback(x,i) end end
        error('Choice missing: '..p..' / '..target)
    end
    if p:match('^选择生成方式') then return pick(function(x) return x.mode==mode end) end
    if p:match('^1/5') then return pick(function(x) return x.kind==target end) end
    if p:match('^3/5') then return pick(function(x) return x.item and (x.item.name=='baseLayout' or x.item.path=='baseLayout') end) end
    if p:match('^4/5') then return pick(function(x) return x.key=='skip' end) end
    if p:match('^5/5') then return pick(function(x) return x.key=='confirm' end) end
    if p:find('是否启用',1,true) or p:find('是否可见',1,true) then return callback(items[2],2) end
    return callback(items[1],1)
end
vim.ui.input=function(opts, callback)
    local val={
        ['名称']='inserted', ['显示文本']='A & <B> "Q"', ['提示']='A & <B> "Q" \\ tail',
        ['宽度']='120', ['高度']='40',
    }
    for pattern,v in pairs(val) do if opts.prompt:find(pattern,1,true) then return callback(v) end end
    return callback('')
end
for _,entry in ipairs(a) do
    target=entry.kind
    for _,m in ipairs({'ui','cpp'}) do
        mode=m
        local path=dir..'/'..m..'/'..target..(mode=='ui' and '.ui' or '.cpp')
        put(path,mode=='ui' and root or cpp)
        vim.cmd.edit(vim.fn.fnameescape(path))
        vim.cmd.QtInsertWidget({bang=true})
        assert(vim.bo.modified,'command left the file unchanged: '..path)
        vim.cmd.write()
        local output=read(path)
        if mode=='ui' then
            local items=widgets.collect_tree(output)
            assert(items[3] and items[3].kind==target and items[3].depth==2, target)
            if not target:match('Layout$') then
                assert(output:find('A &amp; &lt;B&gt;',1,true),target)
                assert(output:find('<bool>false</bool>',1,true),target)
            end
        else
            assert(output:find('new '..target..'(',1,true),target)
            assert(output:find('baseLayout->add',1,true),target)
            if not target:match('Layout$') then
                assert(output:find('->setEnabled(false)',1,true),target)
            end
        end
    end
end
local project=dir..'/classes'
put(project..'/CMakeLists.txt',{'cmake_minimum_required(VERSION 3.16)','project(ClassFixture LANGUAGES CXX)',
 'set(CMAKE_AUTOMOC ON)','set(CMAKE_AUTOUIC ON)','find_package(Qt5 REQUIRED COMPONENTS Widgets)',
 'add_library(ClassFixture STATIC main.cpp)','target_link_libraries(ClassFixture PRIVATE Qt5::Widgets)'})
put(project..'/main.cpp',{'void fixture() {}'})
qt.setup({project_root=project,auto_update_cmake=true, docs={auto_bootstrap=false}})
for i,kind in ipairs(cls.get_supported_class_types()) do
    local name='Fixture'..i
    vim.cmd('QtCreateClass '..name..' '..kind)
    local head=fn.glob(project..'/include/**/fixture'..i..'.h',false,true)
    assert(#head==1,'missing header '..kind)
    local source=fn.glob(project..'/src/**/fixture'..i..'.cpp',false,true)
    assert(#source==(kind=='header' and 0 or 1),'wrong source count '..kind)
end
assert(not cls.create_qt_class('class','plain'))
assert(not cls.create_qt_class('../Other','header'))
local standalone=project..'/ui/source_form.ui'
put(standalone,root)
assert(qt.create_class_from_ui(standalone,'FromFixture'))
assert(read(project..'/src/ui/fromFixture.cpp'):find('#include "ui_source_form.h"',1,true))
print(('%d UI insertions + %d C++ insertions + %d class/header templates and one existing form passed')
    :format(#a,#a,#cls.get_supported_class_types()))

local manager=dir..'/manager/Manager.ui'
local panel_cpp=dir..'/manager/Manager.cpp'
put(manager,{
    '<ui version="4.0"><class>Manager</class>',
    '<widget class="QWidget" name="Manager">',
    ' <layout class="QVBoxLayout" name="outer">',
    '  <item>',
    '   <widget class="QPushButton" name="originalButton">',
    '    <property name="text">',
    '     <string>Original</string>',
    '    </property>',
    '   </widget>',
    '  </item>',
    '  <item>',
    '   <layout class="QHBoxLayout" name="inner">',
    '   </layout>',
    '  </item>',
    ' </layout>',
    '</widget></ui>',
})
put(panel_cpp, {'void Manager::setup() {','    ui->setupUi(this);','    ui->originalButton->show();','}'})
vim.cmd.edit(fn.fnameescape(manager))
local form_buf=api.nvim_get_current_buf()
vim.cmd.QtWidgetTree()
local manager_buf=api.nvim_get_current_buf()
assert(manager_buf~=form_buf)
local function action(key,name)
    local lines=api.nvim_buf_get_lines(manager_buf,0,-1,false)
    local pos
    for i,line in ipairs(lines) do if line:find('#'..name..' ',1,true) then pos=i;break end end
    assert(pos,'missing manager row '..name)
    api.nvim_win_set_cursor(0,{pos,0})
    for _,map in ipairs(api.nvim_buf_get_keymap(manager_buf,'n')) do
        if map.lhs==key then return assert(map.callback)() end
    end
    error('Key unavailable '..key)
end
vim.ui.input=function(_, cb) cb('renamedButton') end
action('r','originalButton')
local function xml() return table.concat(api.nvim_buf_get_lines(form_buf,0,-1,false),'\n') end
assert(xml():find('name="renamedButton"',1,true))
assert(table.concat(api.nvim_buf_get_lines(fn.bufnr(panel_cpp),0,-1,false),'\n'):find('ui->renamedButton',1,true))
action('c','renamedButton')
action('c','renamedButton')
assert(xml():find('name="renamedButton_copy2"',1,true))
vim.ui.select=function(items,_,cb)
    for i,x in ipairs(items) do if x.name=='inner' then return cb(x,i) end end
    error('No destination inner')
end
action('m','renamedButton_copy')
local moved
for _,item in ipairs(widgets.collect_tree(xml())) do
    if item.name=='renamedButton_copy' then moved=item end
end
assert(moved and moved.path:find('inner',1,true) and xml():find('<string>Original</string>',1,true))
action('d','renamedButton_copy2')
assert(not xml():find('renamedButton_copy2',1,true))
vim.ui.select=function(items,_,cb)
    for i,x in ipairs(items) do if x.name=='text' then return cb(x,i) end end
end
vim.ui.input=function(_,cb) cb('42 & <ready>') end
action('e','renamedButton_copy')
assert(vim.bo.filetype=='qt_property_editor')
for i,line in ipairs(api.nvim_buf_get_lines(0,0,-1,false)) do
    if line:match(" text +│") then
        api.nvim_win_set_cursor(0,{i,0})
        api.nvim_feedkeys(api.nvim_replace_termcodes('<CR>s',true,false,true),'mx',false)
        break
    end
end
assert(xml():find('<string>42 &amp; &lt;ready&gt;</string>',1,true))
api.nvim_buf_call(form_buf,function() vim.cmd.write() end)
print('Widget manager: rename/references, repeat copy, move, delete, property editing passed')

vim.ui.input=function(_, cb) cb('PromptWidget') end
vim.cmd.QtNewWidget()
assert(fn.filereadable(project .. '/include/ui/promptWidget.h')==1)
assert(read(project .. '/include/ui/promptWidget.h'):find('public QWidget',1,true))
local sentry=read(project .. '/include/ui/promptWidget.h')
local saved_confirm=vim.fn.confirm
vim.fn.confirm=function() return 0 end
assert(not cls.create_qt_class('PromptWidget','widget'))
vim.fn.confirm=saved_confirm
assert(read(project .. '/include/ui/promptWidget.h')==sentry)
print('QtNewWidget prompt and cancelled duplicate passed')
