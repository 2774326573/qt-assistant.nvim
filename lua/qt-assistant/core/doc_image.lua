-- Local Qt figures, rendered with two RGB pixels per terminal cell.
-- ImageMagick writes a single binary PPM frame to stdout. No temporary images.
local M = {}
local api = vim.api
local ns = api.nvim_create_namespace("qt-doc-image")
local formats = { png="png", jpg="jpeg", jpeg="jpeg", gif="gif", webp="webp" }

local function frame(bytes)
    local w, h, start = (bytes or ""):match("^P6\n(%d+) (%d+)\n255\n()")
    w, h = tonumber(w), tonumber(h)
    if not w or w < 1 or h < 1 or #bytes - start + 1 ~= w*h*3 then return end
    return { w=w, h=h, data=bytes, start=start }
end

local function draw(buf, img, width, height, dx, dy)
    local w, h = math.min(width, img.w), math.min(height*2, img.h)
    img.x = math.max(0, math.min(img.w-w, (img.x or math.floor((img.w-w)/2)) + dx))
    img.y = math.max(0, math.min(img.h-h, (img.y or math.floor((img.h-h)/2)) + dy))
    local function rgb(x, y)
        local i = img.start + 3*((img.y+y)*img.w + img.x+x)
        local r, g, b = img.data:byte(i, i+2)
        return r*65536+g*256+b
    end
    local colors, count = {}, 0
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for y=0,h-1,2 do
        local chunks = {}
        for x=0,w-1 do
            local top, bottom = rgb(x,y), rgb(x,math.min(y+1,h-1))
            local pair = top*16777216 + bottom
            local group = colors[pair]
            if not group then
                count = count+1
                group = "QtFigure" .. count
                colors[pair] = group
                api.nvim_set_hl(ns, group, {fg=top, bg=bottom})
            end
            local prev = chunks[#chunks]
            if prev and prev[2] == group then prev[1] = prev[1] .. "▀"
            else chunks[#chunks+1] = {"▀", group} end
        end
        api.nvim_buf_set_extmark(buf, ns, math.floor((height-math.ceil(h/2))/2)+y/2, 0, {
            virt_text=chunks, virt_text_win_col=math.floor((width-w)/2), virt_text_pos="overlay",
        })
    end
end

function M.open(images, index, external)
    if #images == 0 then
        vim.notify("Qt助手: 本页没有可预览的本地插图，可按 gx 查看原文", vim.log.levels.INFO)
        return
    end
    if vim.fn.executable("magick") ~= 1 or vim.fn.strdisplaywidth("▀") ~= 1 then
        vim.notify("Qt助手: 终端预览需要 ImageMagick 和半块字符支持，回车可打开原图", vim.log.levels.INFO)
        return
    end
    local source, view = api.nvim_get_current_win(), vim.fn.winsaveview()
    local buf = api.nvim_create_buf(false,true)
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].modifiable = false
    vim.bo[buf].filetype = "qt_doc_image"
    local win, width, height, img, job
    local serial, zoom = 0, 1
    local function stop()
        serial = serial+1
        if job then pcall(job.kill,job,15); job = nil end
    end
    local function close()
        if win and api.nvim_win_is_valid(win) then api.nvim_win_close(win,true) end
        if api.nvim_get_current_win() == source then vim.fn.winrestview(view) end
    end
    local function render()
        stop()
        local request = serial
        local path = vim.uri_to_fname(images[index].url)
        local format = formats[path:lower():match("%.([a-z]+)$")]
        if not format then return end
        width = math.min(200, math.max(1,vim.o.columns-6))
        height = math.min(65, math.max(1,vim.o.lines-6))
        local opts = {
            relative="editor", style="minimal", border="rounded", width=width, height=height,
            row=math.floor((vim.o.lines-height-2)/2), col=math.floor((vim.o.columns-width-2)/2),
            title=(" %d/%d · %dx · %s "):format(index,#images,zoom,vim.fs.basename(path)), title_pos="center",
            footer=width >= 65 and " n/p 切图  +/- 缩放  hjkl 平移  0 适应  gx 原图  q 关闭 "
                or " n/p 切图  +/- 缩放  q 关闭 ", footer_pos="center",
        }
        if win then api.nvim_win_set_config(win,opts)
        else
            win = api.nvim_open_win(buf,true,opts)
            api.nvim_win_set_hl_ns(win,ns)
            vim.wo[win].wrap = false
        end
        img = nil
        vim.b[buf].qt_image_ready = false
        local lines = {}
        for i=1,height do lines[i] = "" end
        lines[1] = "正在加载插图…"
        local function replace()
            vim.bo[buf].modifiable = true
            api.nvim_buf_set_lines(buf,0,-1,false,lines)
            vim.bo[buf].modifiable = false
        end
        api.nvim_buf_clear_namespace(buf,ns,0,-1)
        replace()
        local size = ("%dx%d"):format(width*zoom,height*2*zoom)
        local argv = {"magick","-limit","thread","2",format..":"..path.."[0]",
            "-background","white","-alpha","remove","-alpha","off","-resize",size,
            "+dither","-colors","48","-depth","8","-strip","ppm:-"}
        job = vim.system(argv,{timeout=8000},vim.schedule_wrap(function(res)
            if serial ~= request or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf then return end
            job = nil
            img = res.code == 0 and frame(res.stdout) or nil
            lines[1] = img and "" or "无法预览，按 gx 打开原图"
            replace()
            if img then draw(buf,img,width,height,0,0); vim.b[buf].qt_image_ready = true end
        end))
    end
    local function map(key, fn) vim.keymap.set("n",key,fn,{buffer=buf,silent=true,nowait=true}) end
    local function step(delta)
        index = (index-1+delta)%#images+1
        zoom = 1
        render()
    end
    local function scale(value)
        value = math.min(8,math.max(1,value))
        if value ~= zoom then zoom = value; render() end
    end
    map("n",function() step(1) end)
    map("p",function() step(-1) end)
    map("+",function() scale(zoom*2) end)
    map("=",function() scale(zoom*2) end)
    map("-",function() scale(zoom/2) end)
    map("0",function() scale(1) end)
    for key, delta in pairs({h={-8,0},j={0,6},k={0,-6},l={8,0}}) do
        map(key,function() if img then draw(buf,img,width,height,unpack(delta)) end end)
    end
    map("gx",function() external(images[index].url) end)
    map("q",close)
    map("<Esc>",close)
    local resize = api.nvim_create_autocmd("VimResized",{callback=function()
        if not win or not api.nvim_win_is_valid(win) then return true end
        render()
    end})
    api.nvim_create_autocmd("BufWipeout",{buffer=buf,once=true,callback=function()
        stop()
        pcall(api.nvim_del_autocmd,resize)
    end})
    render()
end

return M
