using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;

namespace CallPopup
{
    public static class SettingsManager
    {
        private static readonly byte[] Entropy = Encoding.UTF8.GetBytes("Farzin.CallPopup.Settings.v2");
        private static string ConfigPath
        {
            get
            {
                string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Farzin", "CallPopup");
                return Path.Combine(folder, "config.json");
            }
        }

        private static string MachineConfigPath
        {
            get
            {
                string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "Farzin", "CallPopup");
                return Path.Combine(folder, "config.json");
            }
        }

        public static AppSettings Load()
        {
            AppSettings machineSettings = LoadFromPath(MachineConfigPath, DataProtectionScope.LocalMachine, true);
            if (machineSettings != null) return machineSettings;
            AppSettings userSettings = LoadFromPath(ConfigPath, DataProtectionScope.CurrentUser, false);
            return userSettings ?? new AppSettings();
        }

        public static AppSettings LoadService()
        {
            return LoadFromPath(MachineConfigPath, DataProtectionScope.LocalMachine, true) ?? new AppSettings();
        }

        private static AppSettings LoadFromPath(string path, DataProtectionScope scope, bool machineManaged)
        {
            try
            {
                if (!File.Exists(path)) return null;
                var serializer = new JavaScriptSerializer();
                var data = serializer.Deserialize<Dictionary<string, object>>(File.ReadAllText(path, Encoding.UTF8));
                if (data == null) return null;
                string protectedToken = Get(data, "deviceTokenProtected");
                string token = "";
                if (!String.IsNullOrEmpty(protectedToken))
                {
                    byte[] clear = ProtectedData.Unprotect(Convert.FromBase64String(protectedToken), Entropy, scope);
                    try { token = Encoding.UTF8.GetString(clear); }
                    finally { Array.Clear(clear, 0, clear.Length); }
                }
                return new AppSettings
                {
                    ApiBaseUrl = Get(data, "apiBaseUrl"),
                    Extension = Get(data, "extension"),
                    DeviceToken = token,
                    StartWithWindows = !data.ContainsKey("startWithWindows") || Convert.ToBoolean(data["startWithWindows"]),
                    MachineManaged = machineManaged
                };
            }
            catch
            {
                return null;
            }
        }

        public static void Save(AppSettings settings)
        {
            if (File.Exists(MachineConfigPath)) throw new InvalidOperationException("Call Popup is managed centrally on this computer.");
            string folder = Path.GetDirectoryName(ConfigPath);
            Directory.CreateDirectory(folder);
            byte[] protectedBytes = ProtectedData.Protect(Encoding.UTF8.GetBytes(settings.DeviceToken ?? ""), Entropy, DataProtectionScope.CurrentUser);
            var data = new Dictionary<string, string>
            {
                { "apiBaseUrl", (settings.ApiBaseUrl ?? "").Trim().TrimEnd('/') + "/" },
                { "extension", (settings.Extension ?? "").Trim() },
                { "deviceTokenProtected", Convert.ToBase64String(protectedBytes) },
                { "startWithWindows", settings.StartWithWindows.ToString().ToLowerInvariant() }
            };
            string json = new JavaScriptSerializer().Serialize(data);
            string temp = ConfigPath + ".tmp";
            File.WriteAllText(temp, json, new UTF8Encoding(false));
            if (File.Exists(ConfigPath)) File.Replace(temp, ConfigPath, null);
            else File.Move(temp, ConfigPath);
            StartupManager.SetEnabled(settings.StartWithWindows);
        }

        private static string Get(Dictionary<string, object> data, string key)
        {
            object value;
            return data.TryGetValue(key, out value) && value != null ? Convert.ToString(value) : "";
        }
    }
}
