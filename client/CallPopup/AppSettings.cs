namespace CallPopup
{
    public sealed class AppSettings
    {
        public string ApiBaseUrl { get; set; }
        public string Extension { get; set; }
        public string DeviceToken { get; set; }
        public bool StartWithWindows { get; set; }
        public bool MachineManaged { get; set; }

        public AppSettings()
        {
            ApiBaseUrl = "";
            Extension = "";
            DeviceToken = "";
            StartWithWindows = true;
            MachineManaged = false;
        }
    }
}
