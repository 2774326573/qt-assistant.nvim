-- Synthetic document and PPM response. No image viewer, Qt or ImageMagick required.
local api = vim.api
local source = api.nvim_get_current_win()
local select_ui, open, system, executable = vim.ui.select, vim.ui.open, vim.system, vim.fn.executable
local function key(k)
    api.nvim_feedkeys(api.nvim_replace_termcodes(k, true, false, true), 'mx', false)
end
local function run()
    local lines = {
        '# Foo Class', '## Public Functions', '```cpp', '# Not a section', '```',
        '### void Foo::run()', 'Text', '[图 · First]', '[图 · Second]', '## Last',
        '### visible : bool', '- void setVisible(bool visible)',
    }
    local page = {
        lines = lines, anchors = {run=6, last=10, ['visible-prop']=11}, url = 'file:///foo.html',
        links = {{8,0,#lines[8],'file:///first.png'}, {9,0,#lines[9],'file:///second.png'},
                 {12,7,17,'#visible-prop'}},
    }
    local opened, choices
    vim.ui.open = function(url) opened = url end
    vim.ui.select = function(items, opts, choose)
        choices = vim.tbl_map(opts.format_item, items)
        choose(items[3])
    end
    vim.fn.executable = function(name)
        if name == 'magick' then return 1 end
        return executable(name)
    end
    local jobs = {}
    vim.system = function(argv, _, cb)
        assert(argv[1]:find('magick', 1, true))
        jobs[#jobs+1] = {argv=argv, cb=cb}
        return {kill=function() end}
    end
    require('qt-assistant.core.doc_reader').open({name='Foo',path='foo.html'}, function(_, cb) cb(page) end)
    local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
    key('gs')
    assert(choices and #choices==5 and choices[3]:find('Foo::run',1,true), 'invalid page index')
    assert(choices[5]:find('setVisible()',1,true), 'property setter missing from index')
    assert(vim.fn.line('.')==6, 'section jump failed')
    key('gx')
    assert(opened=='file:///foo.html#run')
    key('<C-o>')
    assert(vim.fn.line('.')==1)
    key(']]')
    key(']]')
    assert(vim.fn.line('.')==6, 'code comment appeared in section list')
    key('gi')
    assert(api.nvim_get_current_win()~=win and #jobs==1, 'image preview missing')
    key('n')
    assert(#jobs==2 and table.concat(jobs[2].argv,' '):find('second.png',1,true))
    local function respond(job, color)
        job.cb({code=0,stdout='P6\n4 4\n255\n'..color:rep(16)})
    end
    respond(jobs[2], '\255\0\0')
    respond(jobs[1], '\0\0\255')
    assert(vim.wait(900,function() return vim.b.qt_image_ready end))
    local title = api.nvim_win_get_config(0).title[1][1]
    assert(title:find('2/2',1,true), 'an older image replaced the current one')
    key('gx')
    assert(opened=='file:///second.png')
    key('+')
    assert(#jobs==3)
    -- A terminal resize can scroll the document behind the figure.
    api.nvim_win_set_cursor(win, {10,0})
    key('q')
    respond(jobs[3], '\0\0\0')
    vim.wait(30, function() return false end)
    assert(api.nvim_get_current_win()==win and api.nvim_get_current_buf()==buf and vim.fn.line('.')==6)
    key('q')
    assert(api.nvim_get_current_win()==source)
end
local ok, err = xpcall(run, debug.traceback)
vim.ui.select, vim.ui.open, vim.system, vim.fn.executable = select_ui, open, system, executable
assert(ok, err)
