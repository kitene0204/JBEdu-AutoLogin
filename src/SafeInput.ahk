; ============================================================
;  로그인 창에만 안전하게 비밀번호 입력하기 (AutoHotkey v1.1)
;  - 로그인 창을 맨 위에 올리고, 마우스를 창 제목 부분으로 옮겨 클릭
;  - 입력하는 몇 초 동안 사용자의 마우스 클릭과 키보드를 잠깐 막음
;  - 한 글자마다 로그인 창이 앞에 있는지 확인하고, 아니면 즉시 중단
;  반환값: "OK" 또는 멈춘 이유. tabbed 는 Tab 을 한 번이라도 보냈는지
;  이 파일은 스크립트의 맨 끝에서 #Include 해야 합니다. (단축키 정의 포함)
; ============================================================
SafeLogin(win, pw, tabs, ByRef tabbed)
{
    global SafeTyping
    tabbed := false
    WinGet, hwnd, ID, %win%
    if !hwnd
        return "로그인 창이 없음"
    target := "ahk_id " hwnd
    WinGet, targetProc, ProcessName, %target%
    WinGet, exStyle, ExStyle, %target%
    wasTop := exStyle & 0x8

    ; Ctrl+Alt+Del 은 막히지 않음. 20초가 지나면 키보드 막기는 저절로 풀림
    keys := InputHook("I L0 T20")
    keys.VisibleText := false
    keys.VisibleNonText := false

    WinSet, AlwaysOnTop, On, %target%
    result := SafeLoginSteps(target, targetProc, pw, tabs, tabbed, keys)

    SafeTyping := false
    keys.Stop()
    if !wasTop
        WinSet, AlwaysOnTop, Off, %target%
    return result
}

SafeLoginSteps(target, targetProc, pw, tabs, ByRef tabbed, keys)
{
    global SafeTyping
    WinActivate, %target%
    WinWaitActive, %target%, , 5
    if ErrorLevel
        return "로그인 창을 앞으로 가져오지 못함"

    ; 마우스를 로그인 창 제목 부분으로 옮김
    CoordMode, Mouse, Screen
    WinGetPos, x, y, w, , %target%
    cx := x + w // 2
    cy := y + 12
    SafeTyping := true
    keys.Start()
    Loop, 3
    {
        MouseMove, %cx%, %cy%, 5
        Sleep, 300
        MouseGetPos, , , underHwnd
        WinGet, underProc, ProcessName, ahk_id %underHwnd%
        if (underProc = targetProc)
            break
        WinActivate, %target%
        Sleep, 500
    }
    if (underProc != targetProc)
        return "다른 창이 로그인 창을 가리고 있음"
    Click
    Sleep, 300

    Loop, %tabs%
    {
        if !WinActive(target)
            return "Tab 이동 중 다른 창이 앞으로 나옴"
        Send, {Tab}
        tabbed := true
        Sleep, 60
    }
    Sleep, 500

    Loop, Parse, pw
    {
        Critical, On
        if !WinActive(target)
        {
            Critical, Off
            return "입력 중 다른 창이 앞으로 나옴"
        }
        SendRaw, % A_LoopField
        Critical, Off
        Sleep, 40
    }
    Sleep, 400

    if !WinActive(target)
        return "Enter 직전에 다른 창이 앞으로 나옴"
    Send, {Enter}
    return "OK"
}

; 입력하는 동안에만 마우스 클릭을 막음
#If SafeTyping
*LButton::return
*RButton::return
*MButton::return
#If
