param([string]$QtDir=$env:QTDIR)
$ErrorActionPreference='Stop'
$base=Split-Path -Parent $PSScriptRoot
$install=Split-Path -Parent (Get-Command xmake).Source
$rows = & xmake lua -c "for _,m in ipairs({'project.project','project.rule','base.task','project.target','project.option','package.package','language.language','tool.toolchain'}) do local mod=import('core.'..m,{anonymous=true});if mod.apis then for k,v in pairs(mod.apis()) do for _,a in ipairs(v) do print(k..'|'..(type(a)=='table' and a[1] or a)) end end end end;for lib,t in pairs({os=os,io=io,path=path,hash=hash,table=table,string=string}) do for k,v in pairs(t) do if type(v)=='function' and not k:startswith('_') then print('api|'..lib..'.'..k) end end end"
if($LASTEXITCODE -or $rows.Count -lt 100){throw 'Xmake API query failed'}
$rows+=foreach($line in Get-Content "$install/core/base/interpreter.lua"){
    if($line -match '^\s*instance:api_register\(nil,\s*"(\w+)"'){ "builtin|$($Matches[1])" }
}
$rows+=foreach($line in Get-Content "$install/core/base/task.lua"){
    if($line -match '^\s*,?\s*"(task\.\w+)"'){ "task|$($Matches[1])" }
}
$rows+=foreach($scope in 'target','rule','package','option','task','toolchain'){
    "scope|$scope"
    "end|$($scope)_end"
}
$rows+=foreach($line in Get-Content "$install/core/project/target.lua"){
    if($line -match '^function _instance:([a-z]\w*)\(([^)]*)\)'){ "method|target:$($Matches[1])|$($Matches[2])" }
}
$rows+=foreach($file in Get-ChildItem "$install/core/sandbox/modules" -Filter *.lua){
    if($file.BaseName -match '^(import|inherit|includes|try|catch|finally|raise|is_\w+|[cdvw]?printf?|find_packages?|assert)$'){ "sandbox|$($file.BaseName)" }
}
function Write-Index($file,$data){
    $out=@($data | Sort-Object -Unique -CaseSensitive)
    [IO.File]::WriteAllLines((Join-Path $base "docs/$file"),$out,[Text.UTF8Encoding]::new($false))
    Write-Host "$file $($out.Count)"
}
Write-Index xmake-api.txt $rows
if($QtDir){
    $qt=foreach($file in Get-ChildItem "$QtDir/lib/cmake" -Recurse -Filter *.cmake){
        foreach($line in Get-Content $file.FullName){
            if($line -match '^\s*(?:function|macro)\s*\(\s*(qt[56]?_\w+)\s*([^)]*)\)'){
                "qt|$($Matches[1])|$($Matches[2].Trim())"
            }
        }
    }
    if($qt){Write-Index qt-api.txt $qt}
}
