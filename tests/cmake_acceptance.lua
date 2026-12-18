-- Requires CMake, CPack, C++ and Qt5 development files on an isolated test machine.
-- Invoke: nvim --headless -n -i NONE -u tests/minimal_init.lua -l tests/cmake_acceptance.lua NEW_DIR
local f=vim.fn
local root=assert(arg[1]); assert(f.mkdir(root,'p')==1)
f.writefile({
 'cmake_minimum_required(VERSION 3.16)', 'project(QtSmoke VERSION 1.0 LANGUAGES CXX)',
 'find_package(Qt5 REQUIRED COMPONENTS Core)', 'add_executable(QtSmoke main.cpp)',
 'target_link_libraries(QtSmoke PRIVATE Qt5::Core)', 'install(TARGETS QtSmoke RUNTIME DESTINATION bin)',
 'set(CPACK_GENERATOR "TGZ")', 'include(CPack)',
},root..'/CMakeLists.txt')
f.writefile({'#include <QCoreApplication>', '#include <QTimer>', '#include <cstdio>',
'int main(int argc, char** argv) {', ' QCoreApplication a(argc, argv);',
' std::puts("real Qt fixture started"); std::fflush(stdout);',
' QTimer::singleShot(10000, &a, &QCoreApplication::quit); return a.exec(); }'},root..'/main.cpp')
local qt=require('qt-assistant')
qt.setup({project_root=root,auto_update_cmake=true,enable_default_keymaps=false, docs={auto_bootstrap=false}})
local bm=require('qt-assistant.core.build_manager')
local o=require('qt-assistant.core.run_output')
local finished = 0
local notify = vim.notify
vim.notify = function(msg, ...)
    if msg:find('Build completed successfully!', 1, true) then finished=finished+1 end
    return notify(msg, ...)
end
local last_exe
local function wait_for(label,cond,ms) assert(vim.wait(ms or 13000,cond,20),label) end
for i,mode in ipairs({'Debug','Release'}) do
 vim.cmd('QtBuild '..mode)
 wait_for('build '..mode,function()
     local e=bm.find_project_executable(mode)
     return finished>=i and e and bm.artifact_matches_mode(e,mode,root,'cmake')
        and f.getfsize(e)>0
 end,33000)
 assert(require('qt-assistant.core.build_mode').get(root)==mode)
 vim.wait(400)
 local exe=assert(bm.find_project_executable(mode)); last_exe=exe
 assert(bm.artifact_matches_mode(exe,mode,root,'cmake'))
 vim.cmd.QtRun()
 wait_for('run '..mode,function() return o.status().phase=='running' end)
 local prev=assert(o.status().pid)
 vim.cmd.QtRestart()
 wait_for('restart '..mode,function() local s=o.status();return s.phase=='running' and s.pid~=prev end)
 vim.cmd.QtStop()
 wait_for('stop '..mode,function() return o.status().phase=='stopped' end)
end
vim.cmd('QtInstall '..root..'/installed')
wait_for('install',function() return f.filereadable(root..'/installed/bin/QtSmoke')==1 end)
vim.cmd.QtPackage()
wait_for('CPack',function() return #f.glob(root..'/**/QtSmoke-*.tar.gz',false,true)>0 end)
vim.cmd.QtClean()
wait_for('clean',function() return f.filereadable(last_exe)==0 end)
print('CMake Debug/Release, QtRun, QtRestart, QtStop, QtInstall, CPack and QtClean passed')
