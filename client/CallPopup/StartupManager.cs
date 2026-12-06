using System;
using System.Reflection;
using Microsoft.Win32;

namespace CallPopup
{
    public static class StartupManager
    {
        private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
        private const string ValueName = "FarzinCallPopup";

        public static void SetEnabled(bool enabled)
        {
            using (RegistryKey key = Registry.CurrentUser.OpenSubKey(RunKey, true) ?? Registry.CurrentUser.CreateSubKey(RunKey))
            {
                if (key == null) return;
                if (enabled)
                {
                    string path = Assembly.GetExecutingAssembly().Location;
                    key.SetValue(ValueName, "\"" + path + "\"", RegistryValueKind.String);
                }
                else key.DeleteValue(ValueName, false);
            }
        }
    }
}
