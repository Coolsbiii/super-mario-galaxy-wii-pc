# Super Mario Galaxy launcher: connected controllers through SDL3.
#
# The game's console already owns SDL3 (SDL3.dll ships beside the game in play\). This loads
# the same DLL with LoadLibrary and asks it for the pads plugged in now, so the launcher's
# list is the list the game itself will see. The C# is C# 5 so Windows PowerShell 5.1's
# Add-Type compiler takes it.

$script:PadListSource = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class SdlPadLister {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  private static extern IntPtr LoadLibraryW(string path);
  [DllImport("kernel32.dll", CharSet = CharSet.Ansi, SetLastError = true)]
  private static extern IntPtr GetProcAddress(IntPtr module, string name);

  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate byte InitFn(uint flags);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate void QuitFn();
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr GetGamepadsFn(out int count);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr OpenGamepadFn(uint id);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr NameFn(IntPtr gamepad);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr SerialFn(IntPtr gamepad);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int TypeFn(IntPtr gamepad);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate void CloseFn(IntPtr gamepad);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate void FreeFn(IntPtr ptr);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr ErrorFn();
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate byte SetHintFn(string name, string value);

  private static T Fn<T>(IntPtr module, string name) where T : class {
    IntPtr p = GetProcAddress(module, name);
    if (p == IntPtr.Zero) return null;
    return (T)(object)Marshal.GetDelegateForFunctionPointer(p, typeof(T));
  }

  private static string Str(IntPtr p) {
    if (p == IntPtr.Zero) return "";
    int len = 0;
    while (len < 4096 && Marshal.ReadByte(p, len) != 0) len++;
    if (len == 0) return "";
    byte[] bytes = new byte[len];
    Marshal.Copy(p, bytes, 0, len);
    return Encoding.UTF8.GetString(bytes);
  }

  private static string Clean(string s) {
    if (s == null) return "";
    return s.Replace("\t", " ").Replace("\r", " ").Replace("\n", " ").Trim();
  }

  public static string[] List(string dllPath) {
    List<string> lines = new List<string>();
    IntPtr module = LoadLibraryW(dllPath);
    if (module == IntPtr.Zero) {
      lines.Add("error\tCould not load SDL3.dll (error " + Marshal.GetLastWin32Error() + ")");
      return lines.ToArray();
    }
    InitFn init = Fn<InitFn>(module, "SDL_Init");
    QuitFn quit = Fn<QuitFn>(module, "SDL_Quit");
    GetGamepadsFn getGamepads = Fn<GetGamepadsFn>(module, "SDL_GetGamepads");
    OpenGamepadFn open = Fn<OpenGamepadFn>(module, "SDL_OpenGamepad");
    NameFn nameFn = Fn<NameFn>(module, "SDL_GetGamepadName");
    SerialFn serialFn = Fn<SerialFn>(module, "SDL_GetGamepadSerial");
    TypeFn typeFn = Fn<TypeFn>(module, "SDL_GetGamepadType");
    CloseFn close = Fn<CloseFn>(module, "SDL_CloseGamepad");
    FreeFn free = Fn<FreeFn>(module, "SDL_free");
    ErrorFn getError = Fn<ErrorFn>(module, "SDL_GetError");
    SetHintFn setHint = Fn<SetHintFn>(module, "SDL_SetHint");
    if (init == null || quit == null || getGamepads == null || open == null || nameFn == null ||
        serialFn == null || typeFn == null || close == null || free == null) {
      lines.Add("error\tSDL3.dll has no gamepad functions");
      return lines.ToArray();
    }
    // The same hints pads.c sets, so Switch and Joy-Con pads show up the way the game sees them.
    if (setHint != null) {
      setHint("SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", "1");
      setHint("SDL_JOYSTICK_HIDAPI", "1");
      setHint("SDL_JOYSTICK_HIDAPI_SWITCH", "1");
      setHint("SDL_JOYSTICK_HIDAPI_SWITCH2", "1");
      setHint("SDL_JOYSTICK_HIDAPI_JOY_CONS", "1");
      setHint("SDL_JOYSTICK_HIDAPI_COMBINE_JOY_CONS", "1");
      setHint("SDL_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS", "0");
    }
    if (init(0x00002000u) == 0) {
      string message = getError != null ? Str(getError()) : "unknown error";
      lines.Add("error\tSDL could not start: " + message);
      return lines.ToArray();
    }
    try {
      int count = 0;
      IntPtr list = getGamepads(out count);
      lines.Add("ok\t" + count.ToString());
      if (list != IntPtr.Zero) {
        for (int i = 0; i < count; i++) {
          uint id = (uint)Marshal.ReadInt32(list, i * 4);
          IntPtr gamepad = open(id);
          if (gamepad == IntPtr.Zero) continue;
          string name = Clean(Str(nameFn(gamepad)));
          string serial = Clean(Str(serialFn(gamepad)));
          int type = typeFn(gamepad);
          close(gamepad);
          if (name.Length == 0) name = "Controller";
          lines.Add("pad\t" + name + "\t" + serial + "\t" + type.ToString());
        }
        free(list);
      }
    } finally {
      quit();
    }
    return lines.ToArray();
  }
}
'@

function Get-ConnectedPads([string]$folder) {
  $result = @{ ok = $false; error = ''; pads = @() }
  $dll = Join-Path $folder 'SDL3.dll'
  if (-not (Test-Path -LiteralPath $dll)) {
    $result.error = 'SDL3.dll was not found in this folder'
    return $result
  }
  if (-not ('SdlPadLister' -as [type])) {
    Add-Type -TypeDefinition $script:PadListSource -Language CSharp
  }
  try {
    $lines = [SdlPadLister]::List($dll)
  } catch {
    $result.error = $_.Exception.Message
    return $result
  }
  $pads = New-Object 'System.Collections.Generic.List[object]'
  foreach ($line in $lines) {
    $cols = @($line -split "`t")
    if ($cols.Count -gt 0 -and $cols[0] -eq 'error') {
      $result.error = (($cols | Select-Object -Skip 1) -join ' ').Trim()
      return $result
    }
    if ($cols.Count -gt 0 -and $cols[0] -eq 'ok') { $result.ok = $true }
    if ($cols.Count -ge 4 -and $cols[0] -eq 'pad') {
      $type = 0
      [void][int]::TryParse($cols[3], [ref]$type)
      $typeName = 'Controller'
      if ($type -ge 0 -and $type -lt $script:PadTypeNames.Count) { $typeName = $script:PadTypeNames[$type] }
      $name = $cols[1]
      if (-not $name) { $name = 'Controller' }
      $pads.Add(@{ name = $name; serial = $cols[2]; type = $type; typeName = $typeName })
    }
  }
  $result.pads = $pads.ToArray()
  return $result
}
