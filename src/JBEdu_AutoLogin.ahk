; ============================================================
;  JBEdu 자동 로그인 (배포용)
;  - JBEdu 메신저+를 실행하고 비밀번호를 대신 입력해 줍니다.
;  - 비밀번호는 Windows DPAPI로 암호화해 저장합니다.
;    (이 컴퓨터의 같은 Windows 계정에서만 풀 수 있음)
;  - 처음 실행하거나 Shift를 누른 채 실행하면 설정 창이 열립니다.
;  AutoHotkey v1.1 (Unicode)
;
;  ★ 이 파일에 비밀번호를 적지 마세요. ★
;    JBEdu_AutoLogin.exe 를 실행하면 뜨는 설정 창에 입력하면 됩니다.
; ============================================================
;@Ahk2Exe-SetMainIcon icon.ico
;@Ahk2Exe-SetName JBEdu 자동 로그인
;@Ahk2Exe-SetDescription JBEdu 자동 로그인
;@Ahk2Exe-SetVersion 1.0.0
;@Ahk2Exe-SetCopyright 배포용 (비밀번호 미포함)

#NoEnv
#SingleInstance Off
SetWorkingDir %A_ScriptDir%

global AppName      := "JBEdu 자동 로그인"
global CfgDir       := A_AppData "\JBEdu_AutoLogin"
global CfgFile      := CfgDir "\settings.ini"
global InstallDir   := A_AppData "\JBEdu_AutoLogin\app"
global InstallExe   := InstallDir "\JBEdu_AutoLogin.exe"
global StartupLnk   := A_Startup "\JBEdu 자동 로그인.lnk"
global MenuLnk      := A_Programs "\JBEdu 자동 로그인.lnk"
global MenuSetLnk   := A_Programs "\JBEdu 자동 로그인 설정.lnk"
global DefLauncher  := "C:\Program Files (x86)\JBEdu Messenger+\Launcher.exe"
global LoginTitle   := "JBEdu Messenger+"
global MessengerExe := "AtMessengerMobileEdition.exe"
global WakeTask     := "JBEdu 자동 로그인 절전해제 (" A_UserName ")"

; ---------- 시작 ----------
mode := ""
for _, a in A_Args
{
    if (a = "/setup")
        mode := "setup"
    else if (a = "/wake")
        mode := "wake"
    else if (a = "/selftest")
        mode := "selftest"
}

if (mode = "selftest")
{
    SelfTest(A_Args[2])
    ExitApp
}

cfg := LoadConfig()
if (mode = "wake")
{
    ; 절전·잠금 해제 때 실행: 설정이 없으면 조용히 끝냄
    if (cfg.enc != "" && OnlyOneRun())
        DoWake()
    ExitApp
}
if (mode = "setup" || GetKeyState("Shift", "P") || cfg.enc = "")
{
    ShowSettings(cfg.enc = "")
    return
}

if OnlyOneRun()
    DoLogin()
ExitApp

; ============================================================
;  로그인
; ============================================================
DoLogin()
{
    cfg := LoadConfig()

    if !FileExist(cfg.launcher)
    {
        MsgBox, 48, %AppName%, % "JBEdu 메신저 실행 파일을 찾지 못했습니다.`n`n" cfg.launcher "`n`n설정 창에서 위치를 지정해 주세요."
        ShowSettings(false)
        WinWaitClose, ahk_id %SetHwnd%
        return
    }

    if IsLoggedIn()
    {
        WinActivate, ahk_class @Messenger7_MainWnd
        TrayTip, %AppName%, 이미 로그인되어 있습니다., 3
        Sleep, 3000
        return
    }

    pw := DpapiDecrypt(cfg.enc)
    if (pw = "")
    {
        MsgBox, 48, %AppName%, 저장된 비밀번호를 읽을 수 없습니다.`n(다른 컴퓨터나 다른 Windows 계정에서 저장한 경우)`n`n설정 창에서 비밀번호를 다시 입력해 주세요.
        ShowSettings(false)
        WinWaitClose, ahk_id %SetHwnd%
        return
    }

    SplitPath, % cfg.launcher, , launcherDir
    Run, % """" cfg.launcher """", %launcherDir%

    ; 로그인 창이 뜰 때까지 기다리기
    SetTitleMatchMode, 3
    loginWin := LoginTitle " ahk_exe " MessengerExe
    WinWait, %loginWin%, , % cfg.timeout
    if ErrorLevel
    {
        pw := ""
        TrayTip, %AppName%, 메신저 로그인 창을 찾지 못해 자동 로그인을 멈췄습니다., 5
        Sleep, 5000
        return
    }

    ; 이미 로그인된 메신저라면 퀵 메뉴가 나타날 시간을 줌
    Sleep, % (cfg.delay < 5000 ? 5000 : cfg.delay)

    ; 안전장치: 그사이 로그인이 끝났으면 입력하지 않음
    if IsLoggedIn()
    {
        pw := ""
        return
    }

    TrayTip, %AppName%, 마우스를 메신저 창으로 옮겨 로그인합니다. 잠깐만 기다려 주세요., 3
    result := SafeLogin(loginWin, pw, cfg.tabs, tabbed)
    pw := ""
    if (result != "OK")
        MsgBox, 48, %AppName%, % "자동 로그인을 멈췄습니다.`n(" result ")`n`n메신저에서 직접 로그인하거나, 메신저를 닫고 다시 실행해 주세요."
}

; 화면에 퀵 메뉴가 보이면 '이미 로그인됨'으로 봄
IsLoggedIn()
{
    prevHidden := A_DetectHiddenWindows
    prevMode := A_TitleMatchMode
    DetectHiddenWindows, Off
    SetTitleMatchMode, 3
    found := WinExist("@Messenger7 Quick Menu ahk_exe " MessengerExe) ? true : false
    DetectHiddenWindows, %prevHidden%
    SetTitleMatchMode, %prevMode%
    return found
}

; 로그인 동작은 한 번에 하나만
OnlyOneRun()
{
    static handle := 0
    handle := DllCall("CreateMutex", "Ptr", 0, "Int", 0, "Str", "Local\JBEdu_AutoLogin_Run", "Ptr")
    return (A_LastError != 183)
}

; ============================================================
;  절전·잠금 해제 때: 약 3분 동안 지켜보다가 로그아웃되어 있으면 로그인
; ============================================================
DoWake()
{
    cfg := LoadConfig()
    if !FileExist(cfg.launcher)
        return
    SetTitleMatchMode, 3
    loginWin := LoginTitle " ahk_exe " MessengerExe
    SplitPath, % cfg.launcher, , launcherDir
    Sleep, 15000
    endAt := A_TickCount + 180000
    launched := false
    while (A_TickCount < endAt)
    {
        if !IsLoggedIn()
        {
            if !launched
            {
                Run, % """" cfg.launcher """", %launcherDir%
                launched := true
                Sleep, 5000
                continue
            }
            if WinExist(loginWin)
            {
                Sleep, 3000
                if !IsLoggedIn()
                {
                    pw := DpapiDecrypt(cfg.enc)
                    if (pw = "")
                        return
                    result := SafeLogin(loginWin, pw, cfg.tabs, tabbed)
                    pw := ""
                    ; Tab 을 이미 보냈으면 칸 위치가 달라졌으므로 다시 입력하지 않음
                    if (result = "OK" || tabbed)
                        return
                }
            }
        }
        Sleep, 5000
    }
}

; ============================================================
;  절전·잠금 해제 때 실행되도록 작업 스케줄러에 등록 / 해제
; ============================================================
SetWakeTask(enable, exe)
{
    RunWait, % "schtasks.exe /Query /TN """ WakeTask """", , Hide UseErrorLevel
    exists := (ErrorLevel = 0)
    if !enable
    {
        if exists
        {
            RunWait, % "schtasks.exe /Delete /TN """ WakeTask """ /F", , Hide UseErrorLevel
            return (ErrorLevel = 0)
        }
        return true
    }
    EnvGet, domain, USERDOMAIN
    user := XmlText(domain "\" A_UserName)
    query := "<QueryList><Query Id=""0"" Path=""System""><Select Path=""System"">*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]</Select></Query></QueryList>"
    xml := "<?xml version=""1.0"" encoding=""UTF-16""?>`n"
    xml .= "<Task version=""1.2"" xmlns=""http://schemas.microsoft.com/windows/2004/02/mit/task"">`n"
    xml .= "<Triggers>`n"
    xml .= "<EventTrigger><Enabled>true</Enabled><Subscription>" XmlText(query) "</Subscription></EventTrigger>`n"
    xml .= "<SessionStateChangeTrigger><Enabled>true</Enabled><StateChange>SessionUnlock</StateChange><UserId>" user "</UserId></SessionStateChangeTrigger>`n"
    xml .= "</Triggers>`n"
    xml .= "<Principals><Principal id=""Author""><UserId>" user "</UserId><LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>`n"
    xml .= "<Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><ExecutionTimeLimit>PT5M</ExecutionTimeLimit><Priority>4</Priority></Settings>`n"
    xml .= "<Actions Context=""Author""><Exec><Command>" XmlText(exe) "</Command><Arguments>/wake</Arguments></Exec></Actions>`n"
    xml .= "</Task>`n"
    file := A_Temp "\jbedu_wake_task.xml"
    FileDelete, %file%
    FileAppend, %xml%, %file%, UTF-16
    RunWait, % "schtasks.exe /Create /TN """ WakeTask """ /XML """ file """ /F", , Hide UseErrorLevel
    ok := (ErrorLevel = 0)
    FileDelete, %file%
    return ok
}

XmlText(s)
{
    StringReplace, s, s, &, &amp;, All
    StringReplace, s, s, <, &lt;, All
    StringReplace, s, s, >, &gt;, All
    return s
}

; ============================================================
;  설정 파일
; ============================================================
LoadConfig()
{
    IniRead, enc, %CfgFile%, Login, Password, %A_Space%
    IniRead, tabs, %CfgFile%, Login, TabCount, 9
    IniRead, launcher, %CfgFile%, Login, Launcher, %DefLauncher%
    IniRead, delay, %CfgFile%, Login, DelayMs, 2000
    IniRead, timeout, %CfgFile%, Login, TimeoutSec, 60
    IniRead, wake, %CfgFile%, Login, WakeLogin, 1
    if tabs is not integer
        tabs := 9
    if delay is not integer
        delay := 2000
    if timeout is not integer
        timeout := 60
    return {enc: Trim(enc), tabs: tabs, launcher: launcher, delay: delay, timeout: timeout, wake: (wake = 0 ? 0 : 1)}
}

; ============================================================
;  설정 창
; ============================================================
ShowSettings(firstRun)
{
    global
    local cfg, chkStartup, chkMenu, chkWake
    cfg := LoadConfig()

    Gui, Set:New, -MinimizeBox +HwndSetHwnd, %AppName% 설정
    Gui, Set:Font, s10, Malgun Gothic
    Gui, Set:Margin, 16, 14

    if (firstRun)
        Gui, Set:Add, Text, w340 cNavy, 처음 사용하시는군요! 먼저 JBEdu 메신저에서 본인 인증서를 불러와 두고, 인증서 비밀번호를 입력한 뒤 저장을 눌러 주세요.

    Gui, Set:Add, Text, xm, 내 인증서 비밀번호 (인증서는 본인 것을 불러와 두세요)
    Gui, Set:Add, Edit, xm w340 vSetPw Password
    Gui, Set:Font, s9 cGray
    Gui, Set:Add, Text, xm w340, % (cfg.enc != "" ? "비워 두면 지금 저장된 비밀번호를 그대로 씁니다." : "비밀번호는 이 컴퓨터의 내 Windows 계정에서만 풀리도록 암호화되어 저장됩니다.")
    Gui, Set:Font, s10 cDefault

    Gui, Set:Add, Text, xm y+14, 비밀번호 칸까지 Tab 키 누르는 횟수 (보통 9)
    Gui, Set:Add, Edit, xm w70 Number vSetTabs, % cfg.tabs
    Gui, Set:Add, UpDown, Range1-30, % cfg.tabs

    Gui, Set:Add, Text, xm y+14, JBEdu 메신저 실행 파일 위치
    Gui, Set:Add, Edit, xm w270 r1 vSetLauncher, % cfg.launcher
    Gui, Set:Add, Button, x+6 yp-1 w64 gSetBrowse, 찾기...

    chkStartup := (FileExist(StartupLnk) || firstRun) ? 1 : 0
    chkMenu := (FileExist(MenuLnk) || firstRun) ? 1 : 0
    Gui, Set:Add, Checkbox, % "xm y+16 vSetStartup Checked" chkStartup, 컴퓨터를 켜면 자동으로 로그인하기
    chkWake := cfg.wake
    Gui, Set:Add, Checkbox, % "xm vSetWake Checked" chkWake, 절전·잠금 해제 때도 자동으로 로그인하기
    Gui, Set:Add, Checkbox, % "xm vSetMenu Checked" chkMenu, 시작 메뉴에 바로가기 만들기 (작업표시줄 고정용)

    Gui, Set:Add, Button, xm y+18 w108 Default gSetSave, 저장
    Gui, Set:Add, Button, x+8 w108 gSetTest, 지금 로그인
    Gui, Set:Add, Button, x+8 w108 gSetRemove, 모두 지우기
    Gui, Set:Show, AutoSize
}

; ---------- 설정 창 버튼 ----------
SetBrowse:
    Gui, Set:+OwnDialogs
    FileSelectFile, picked, 3, C:\Program Files (x86)\JBEdu Messenger+, JBEdu 메신저 실행 파일 선택 (Launcher.exe), 실행 파일 (*.exe)
    if (picked != "")
        GuiControl, Set:, SetLauncher, %picked%
    return

SetSave:
    if SaveSettings()
    {
        Gui, Set:Destroy
        MsgBox, 64, %AppName%, 저장했습니다.`n`n다음부터는 아이콘을 누르면 바로 로그인합니다.`n(설정을 바꾸려면 Shift를 누른 채 실행하거나 '설정' 바로가기를 쓰세요.)
        ExitApp
    }
    return

SetTest:
    if SaveSettings()
    {
        Gui, Set:Destroy
        DoLogin()
        ExitApp
    }
    return

SetRemove:
    Gui, Set:+OwnDialogs
    MsgBox, 36, %AppName%, 저장된 비밀번호와 설정, 바로가기를 모두 지울까요?`n(프로그램 파일 자체는 남습니다.)
    IfMsgBox, No
        return
    SetWakeTask(false, "")
    FileDelete, %StartupLnk%
    FileDelete, %MenuLnk%
    FileDelete, %MenuSetLnk%
    FileDelete, %CfgFile%
    MsgBox, 64, %AppName%, 모두 지웠습니다.
    ExitApp

SetGuiClose:
SetGuiEscape:
    Gui, Set:Destroy
    ExitApp

SaveSettings()
{
    global SetPw, SetTabs, SetLauncher, SetStartup, SetMenu, SetWake
    Gui, Set:Submit, NoHide
    Gui, Set:+OwnDialogs
    cfg := LoadConfig()

    if (SetPw = "" && cfg.enc = "")
    {
        MsgBox, 48, %AppName%, 비밀번호를 입력해 주세요.
        return false
    }
    if !FileExist(SetLauncher)
    {
        MsgBox, 48, %AppName%, 메신저 실행 파일을 찾을 수 없습니다.`n'찾기...'로 Launcher.exe를 골라 주세요.
        return false
    }

    FileCreateDir, %CfgDir%
    if (SetPw != "")
    {
        enc := DpapiEncrypt(SetPw)
        SetPw := ""
        GuiControl, Set:, SetPw
        if (enc = "")
        {
            MsgBox, 16, %AppName%, 비밀번호를 암호화하지 못했습니다.
            return false
        }
        IniWrite, %enc%, %CfgFile%, Login, Password
    }
    IniWrite, %SetTabs%, %CfgFile%, Login, TabCount
    IniWrite, %SetLauncher%, %CfgFile%, Login, Launcher

    ; 바로가기가 가리킬 exe: 다운로드 폴더 등에서 실행해도 고정된 위치로 복사해 둠
    target := A_ScriptFullPath
    if (A_IsCompiled && A_ScriptFullPath != InstallExe)
    {
        FileCreateDir, %InstallDir%
        FileCopy, %A_ScriptFullPath%, %InstallExe%, 1
        if !ErrorLevel
            target := InstallExe
        else if FileExist(InstallExe)
        {
            MsgBox, 48, %AppName%, 자동 로그인이 실행 중이라 프로그램을 바꾸지 못했습니다.`n3분 뒤에 다시 저장해 주세요.
            return false
        }
    }
    else if (A_IsCompiled)
        target := A_ScriptFullPath
    SplitPath, target, , targetDir

    if SetStartup
        FileCreateShortcut, %target%, %StartupLnk%, %targetDir%, , JBEdu 메신저 자동 로그인
    else
        FileDelete, %StartupLnk%

    if SetMenu
    {
        FileCreateShortcut, %target%, %MenuLnk%, %targetDir%, , JBEdu 메신저 자동 로그인
        FileCreateShortcut, %target%, %MenuSetLnk%, %targetDir%, /setup, JBEdu 자동 로그인 설정 바꾸기
    }
    else
    {
        FileDelete, %MenuLnk%
        FileDelete, %MenuSetLnk%
    }

    IniWrite, % (SetWake ? 1 : 0), %CfgFile%, Login, WakeLogin
    if !SetWakeTask(SetWake, target)
        MsgBox, 48, %AppName%, 절전 해제 자동 로그인 설정을 바꾸지 못했습니다.`n(학교 PC 정책으로 막혀 있을 수 있습니다.) 다른 설정은 저장했습니다.
    return true
}

; ============================================================
;  DPAPI 암호화 / 복호화 (현재 Windows 사용자 계정 기준)
; ============================================================
DpapiEncrypt(plain)
{
    if (plain = "")
        return ""
    bytes := StrPut(plain, "UTF-16") * 2
    VarSetCapacity(src, bytes, 0)
    StrPut(plain, &src, "UTF-16")
    VarSetCapacity(inBlob, A_PtrSize * 2, 0)
    NumPut(bytes, inBlob, 0, "UInt")
    NumPut(&src, inBlob, A_PtrSize, "Ptr")
    VarSetCapacity(outBlob, A_PtrSize * 2, 0)
    ok := DllCall("crypt32\CryptProtectData", "Ptr", &inBlob, "WStr", "JBEdu_AutoLogin", "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0x1, "Ptr", &outBlob)
    WipeMem(&src, bytes)
    if !ok
        return ""
    cb := NumGet(outBlob, 0, "UInt")
    pb := NumGet(outBlob, A_PtrSize, "Ptr")
    b64 := BytesToBase64(pb, cb)
    DllCall("LocalFree", "Ptr", pb)
    return b64
}

DpapiDecrypt(b64)
{
    if (b64 = "")
        return ""
    size := Base64ToBytes(b64, buf)
    if !size
        return ""
    VarSetCapacity(inBlob, A_PtrSize * 2, 0)
    NumPut(size, inBlob, 0, "UInt")
    NumPut(&buf, inBlob, A_PtrSize, "Ptr")
    VarSetCapacity(outBlob, A_PtrSize * 2, 0)
    if !DllCall("crypt32\CryptUnprotectData", "Ptr", &inBlob, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0x1, "Ptr", &outBlob)
        return ""
    cb := NumGet(outBlob, 0, "UInt")
    pb := NumGet(outBlob, A_PtrSize, "Ptr")
    plain := StrGet(pb, cb // 2, "UTF-16")
    plain := RTrim(plain, Chr(0))
    WipeMem(pb, cb)
    DllCall("LocalFree", "Ptr", pb)
    return plain
}

WipeMem(ptr, size)
{
    Loop, %size%
        NumPut(0, ptr + A_Index - 1, 0, "UChar")
}

BytesToBase64(ptr, size)
{
    flags := 0x40000001  ; CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF
    chars := 0
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", ptr, "UInt", size, "UInt", flags, "Ptr", 0, "UInt*", chars)
    VarSetCapacity(out, chars * 2, 0)
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", ptr, "UInt", size, "UInt", flags, "Str", out, "UInt*", chars)
    return out
}

Base64ToBytes(b64, ByRef buf)
{
    size := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 0x1, "Ptr", 0, "UInt*", size, "Ptr", 0, "Ptr", 0)
        return 0
    VarSetCapacity(buf, size, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 0x1, "Ptr", &buf, "UInt*", size, "Ptr", 0, "Ptr", 0)
        return 0
    return size
}

; ============================================================
;  자체 점검 (개발용): 암호화 왕복과 로그인 상태 감지 결과를 파일로 씀
; ============================================================
SelfTest(outFile)
{
    sample := "Test#가나다!@ 123"
    enc := DpapiEncrypt(sample)
    dec := DpapiDecrypt(enc)
    res := "roundtrip=" (dec == sample ? "OK" : "FAIL") "`n"
    res .= "enc_contains_plain=" (InStr(enc, sample) ? "YES" : "NO") "`n"
    res .= "enc_len=" StrLen(enc) "`n"
    res .= "bad_input_decrypt_empty=" (DpapiDecrypt("AAAA") = "" ? "OK" : "FAIL") "`n"
    res .= "logged_in_detected=" (IsLoggedIn() ? "YES" : "NO") "`n"
    res .= "ptr_size=" A_PtrSize "`n"
    FileDelete, %outFile%
    FileAppend, %res%, %outFile%, UTF-8
}

#Include %A_ScriptDir%\SafeInput.ahk
