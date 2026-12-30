// The owner keeps a Windows session-local handle open for the whole game.
// A second launch must not even construct another Vulkan device.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <cstdio>
#include <string>

// Inspect only a fresh default log. The player may still have a previous crash
// on disk if this launch failed before Godot opened its log.
static bool deviceLost(const std::wstring& path, const FILETIME& started) {
    HANDLE log=CreateFileW(path.c_str(),GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE,nullptr,
                           OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
    if (log==INVALID_HANDLE_VALUE) return false;
    FILETIME written{};
    LARGE_INTEGER length{},offset{};
    std::string tail(65536,'\0');
    DWORD bytes=0;
    if (GetFileTime(log,nullptr,nullptr,&written) && CompareFileTime(&written,&started)>=0 &&
        GetFileSizeEx(log,&length)) {
        if (length.QuadPart>65536) offset.QuadPart=length.QuadPart-65536;
        if (SetFilePointerEx(log,offset,nullptr,FILE_BEGIN) &&
            !ReadFile(log,tail.data(),static_cast<DWORD>(tail.size()),&bytes,nullptr))
            bytes=0;
    }
    CloseHandle(log);
    tail.resize(bytes);
    return tail.find("Vulkan device was lost")!=std::string::npos ||
           tail.find("VK_ERROR_DEVICE_LOST")!=std::string::npos ||
           tail.find("at: on_device_lost (")!=std::string::npos;
}

// Keep the last abnormal exit locally. Never collect command lines or save data.
static void recordFailure(const std::wstring& folder, DWORD code, bool lost, bool safe) {
    SYSTEMTIME utc{};
    GetSystemTime(&utc);
    char report[256];
    int n=sprintf_s(report,
        "%04u-%02u-%02uT%02u:%02u:%02uZ version=4.2.0 exit=0x%08lX vulkan_loss_marker=%d gentle=%d\r\n",
        utc.wYear,utc.wMonth,utc.wDay,utc.wHour,utc.wMinute,utc.wSecond,code,lost,safe);
    HANDLE file=CreateFileW((folder+L"last-exit.log").c_str(),GENERIC_WRITE,FILE_SHARE_READ,
                            nullptr,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if (file!=INVALID_HANDLE_VALUE) {
        DWORD bytes;
        if (n>0) WriteFile(file,report,static_cast<DWORD>(n),&bytes,nullptr);
        CloseHandle(file);
    }
}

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
int WINAPI wWinMain(_In_ HINSTANCE, _In_opt_ HINSTANCE, _In_ LPWSTR args, _In_ int) {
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
    std::wstring module(32768,L'\0');
    DWORD len=GetModuleFileNameW(nullptr,module.data(),32768);
    if (!len || len>=32768) return fail(L"请将游戏解压到更短的路径。");
    std::wstring dir=module.substr(0,len);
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
    FILETIME started{};
    GetSystemTimeAsFileTime(&started);
    if (!CreateProcessW(game.c_str(),cmd.data(),nullptr,nullptr,TRUE,0,nullptr,dir.c_str(),&si,&pi)) {
        UnmapViewOfFile(id);
        CloseHandle(handle);
        return fail(L"无法打开游戏。请完整解压文件夹，保留 engine 子目录。");
    }
    InterlockedExchange(id,static_cast<LONG>(pi.dwProcessId));
    CloseHandle(pi.hThread);
    WaitForSingleObject(pi.hProcess,INFINITE);
    DWORD code=1;
    GetExitCodeProcess(pi.hProcess,&code);
    CloseHandle(pi.hProcess);
    if (plain) {
        std::wstring appdata(32768,L'\0');
        DWORD size=GetEnvironmentVariableW(L"APPDATA",appdata.data(),32768);
        std::wstring logs;
        if (size && size<32768) logs=appdata.substr(0,size)+L"\\PixelWarSimulator\\logs\\";
        bool lost=!logs.empty() && deviceLost(logs+L"godot.log",started);
        if (code || lost) {
            if (!logs.empty()) recordFailure(logs,code,lost,safe);
            std::wstring message=lost ? L"显卡连接中断，游戏已关闭。" : L"游戏意外关闭。";
            if (!safe) message+=L"\n按住 Shift 再打开，可尝试窗口模式和流畅画质。";
            if (!logs.empty()) message+=L"\n运行日志位于 "+logs;
            MessageBoxW(nullptr,message.c_str(),L"像素战争模拟器",MB_OK|MB_ICONWARNING);
            if (!code) code=1;
        }
    }
    UnmapViewOfFile(id);
    CloseHandle(handle);
    return static_cast<int>(code);
}
