// The owner keeps a Windows session-local handle open for the whole game.
// A second launch must not even construct another Vulkan device.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <string>

static BOOL CALLBACK activate(HWND window, LPARAM pid) {
    DWORD owner=0;
    GetWindowThreadProcessId(window, &owner);
    if (pid!=owner || !IsWindowVisible(window) || GetWindow(window,GW_OWNER)) return TRUE;
    if (IsIconic(window)) ShowWindowAsync(window,SW_RESTORE);
    SetForegroundWindow(window);
    FlashWindow(window,TRUE);
    return FALSE;
}
static int fail(const wchar_t *reason) {
    MessageBoxW(nullptr,reason,L"像素战争模拟器",MB_OK|MB_ICONERROR);
    return 1;
}
int WINAPI wWinMain(HINSTANCE,HINSTANCE,LPWSTR args,int) {
    SECURITY_ATTRIBUTES inherit{sizeof(SECURITY_ATTRIBUTES),nullptr,TRUE};
    // The game inherits this mapping. Even an interrupted launcher cannot
    // release its slot until the engine process itself has closed.
    HANDLE handle=CreateFileMappingW(INVALID_HANDLE_VALUE,&inherit,PAGE_READWRITE,0,sizeof(LONG),
                                     L"Local\\PixelWarSimulator.Window.4.C8B7F102");
    DWORD status=GetLastError();
    if (!handle) return fail(L"无法检查运行中的游戏，请稍后重试。");
    auto id=static_cast<LONG*>(MapViewOfFile(handle,FILE_MAP_ALL_ACCESS,0,0,sizeof(LONG)));
    if (!id) return fail(L"启动检查失败，请重新启动游戏。");
    if (status==ERROR_ALREADY_EXISTS) {
        DWORD pid=static_cast<DWORD>(InterlockedCompareExchange(id,0,0));
        if (pid && !*args) EnumWindows(activate,static_cast<LPARAM>(pid));
        UnmapViewOfFile(id);
        CloseHandle(handle);
        return ERROR_ALREADY_EXISTS;
    }
    wchar_t module[32768];
    DWORD len=GetModuleFileNameW(nullptr,module,32768);
    if (!len || len>=32768) return fail(L"请将游戏解压到更短的路径。");
    std::wstring dir(module,len);
    dir.resize(dir.find_last_of(L"\\/")+1);
    dir+=L"engine";
    std::wstring game=dir+L"\\PixelWar.exe";
    bool plain=!*args;
    bool safe=plain && (GetAsyncKeyState(VK_SHIFT)&0x8000);
    std::wstring cmd=L"\""+game+L"\" ";
    if (safe) cmd+=L"--windowed --resolution 1280x720 --max-fps 60 -- --gentle";
    else cmd+=args;
    STARTUPINFOW si{};
    si.cb=sizeof(si);
    PROCESS_INFORMATION pi{};
    if (!CreateProcessW(game.c_str(),cmd.data(),nullptr,nullptr,TRUE,0,nullptr,dir.c_str(),&si,&pi))
        return fail(L"无法打开游戏。请完整解压文件夹，保留 engine 子目录。");
    InterlockedExchange(id,static_cast<LONG>(pi.dwProcessId));
    CloseHandle(pi.hThread);
    WaitForSingleObject(pi.hProcess,INFINITE);
    DWORD code=1;
    GetExitCodeProcess(pi.hProcess,&code);
    CloseHandle(pi.hProcess);
    if (code && plain) {
        MessageBoxW(nullptr,safe ? L"游戏意外关闭。请查看用户目录中的运行日志。" :
            L"游戏意外关闭。下次可按住 Shift 再打开游戏，以窗口模式和流畅画质尝试恢复。",
            L"像素战争模拟器",MB_OK|MB_ICONWARNING);
    }
    UnmapViewOfFile(id);
    CloseHandle(handle);
    return static_cast<int>(code);
}
