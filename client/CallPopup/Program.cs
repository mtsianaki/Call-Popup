using System;
using System.Threading;
using System.Windows.Forms;
using System.ServiceProcess;

namespace CallPopup
{
    internal static class Program
    {
        [STAThread]
        private static void Main(string[] args)
        {
            if (args != null && args.Length == 1 && String.Equals(args[0], "--service", StringComparison.OrdinalIgnoreCase))
            {
                ServiceBase.Run(new CallPopupWindowsService());
                return;
            }

            bool created;
            using (var mutex = new Mutex(true, "Farzin.CallPopup.SingleInstance", out created))
            {
                if (!created) return;
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new TrayApp());
                GC.KeepAlive(mutex);
            }
        }
    }
}
