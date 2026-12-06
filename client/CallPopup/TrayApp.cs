using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;

namespace CallPopup
{
    public sealed class TrayApp : ApplicationContext
    {
        private readonly NotifyIcon trayIcon;
        private readonly Form dispatchForm;
        private readonly Dictionary<string, PopupForm> popups = new Dictionary<string, PopupForm>(StringComparer.OrdinalIgnoreCase);
        private ApiPoller poller;

        public TrayApp()
        {
            dispatchForm = new Form { ShowInTaskbar = false, FormBorderStyle = FormBorderStyle.None, Opacity = 0, Width = 1, Height = 1 };
            dispatchForm.Show();
            trayIcon = new NotifyIcon { Icon = SystemIcons.Information, Visible = true, Text = "Call Popup — در حال راه‌اندازی" };
            var menu = new ContextMenuStrip();
            menu.Items.Add("تنظیمات", null, OnSettings);
            menu.Items.Add("تست نمایش اعلان", null, OnTestPopup);
            menu.Items.Add("خروج", null, OnExit);
            trayIcon.ContextMenuStrip = menu;
            StartClient();
        }

        private void StartClient()
        {
            StopClient();
            AppSettings settings = SettingsManager.Load();
            if (String.IsNullOrWhiteSpace(settings.ApiBaseUrl) || String.IsNullOrWhiteSpace(settings.DeviceToken))
            {
                SetTrayText("Call Popup — تنظیمات لازم است");
                return;
            }
            poller = new ApiPoller(settings);
            poller.EventReceived += OnEventReceived;
            poller.StatusChanged += OnStatusChanged;
            poller.Start();
        }

        private void StopClient()
        {
            if (poller == null) return;
            poller.EventReceived -= OnEventReceived;
            poller.StatusChanged -= OnStatusChanged;
            poller.Dispose();
            poller = null;
        }

        private void OnEventReceived(PopupEvent popupEvent)
        {
            if (dispatchForm.IsDisposed || !dispatchForm.IsHandleCreated) return;
            try { dispatchForm.BeginInvoke(new Action(delegate { ShowEvent(popupEvent); })); }
            catch (InvalidOperationException) { }
        }

        private void OnStatusChanged(string status)
        {
            if (dispatchForm.IsDisposed || !dispatchForm.IsHandleCreated) return;
            try { dispatchForm.BeginInvoke(new Action(delegate { SetTrayText("Call Popup — " + status); })); }
            catch (InvalidOperationException) { }
        }

        private void SetTrayText(string text)
        {
            if (text.Length > 63) text = text.Substring(0, 63);
            trayIcon.Text = text;
        }

        private void ShowEvent(PopupEvent item)
        {
            string key = String.IsNullOrWhiteSpace(item.CallId) ? "event-" + item.Id : item.CallId;
            string title;
            string body;
            BuildMessage(item, out title, out body);
            PopupForm form;
            if (popups.TryGetValue(key, out form) && !form.IsDisposed)
            {
                form.UpdateMessage(title, body);
                form.Activate();
                return;
            }
            form = new PopupForm(title, body);
            popups[key] = form;
            form.FormClosed += delegate { popups.Remove(key); };
            form.Show();
        }

        private static void BuildMessage(PopupEvent item, out string title, out string body)
        {
            string caller = String.IsNullOrWhiteSpace(item.CallerName) ? "نامشخص" : item.CallerName.Trim();
            if (!String.IsNullOrWhiteSpace(item.CallerNumber) && !String.Equals(caller, item.CallerNumber, StringComparison.OrdinalIgnoreCase))
                caller += " — " + item.CallerNumber.Trim();
            else if (!String.IsNullOrWhiteSpace(item.CallerNumber))
                caller = item.CallerNumber.Trim();
            string extName = String.IsNullOrWhiteSpace(item.ExtensionName) ? item.Extension : item.ExtensionName;
            string queue = String.IsNullOrWhiteSpace(item.QueueLabel) ? item.QueueName : item.QueueLabel;
            title = "تماس برای " + extName + " (داخلی " + item.Extension + ")";
            switch ((item.Status ?? "").ToLowerInvariant())
            {
                case "ringing":
                    body = "تماس در حال زنگ خوردن است.\nتماس‌گیرنده: " + caller;
                    break;
                case "busy_queue_join":
                    body = caller + " پس از فشردن ۱ در صف بیزی اسیستانت و منتظر پاسخ شماست.";
                    break;
                case "busy_queue_abandoned":
                    body = caller + " هنگام انتظار در صف بیزی اسیستانت تماس را قطع کرد.";
                    break;
                case "busy_queue_timeout":
                    body = caller + " تا پایان مهلت در صف بیزی اسیستانت منتظر ماند و پاسخی دریافت نکرد.";
                    break;
                case "busy_no_key":
                    body = caller + " در زمان پخش پیام اشغال، کلید ۱ را نزد و وارد صف نشد.";
                    break;
                case "busy_caller_hangup":
                    body = caller + " هنگام پخش پیام اشغال تماس را قطع کرد.";
                    break;
                case "queue_join":
                    body = caller + " در صف «" + (String.IsNullOrWhiteSpace(queue) ? item.QueueName : queue) + "» منتظر پاسخ است.";
                    break;
                case "queue_abandoned":
                    body = caller + " هنگام انتظار در صف «" + (String.IsNullOrWhiteSpace(queue) ? item.QueueName : queue) + "» تماس را قطع کرد.";
                    break;
                case "missed_busy":
                    body = caller + " هنگام تماس با شما با وضعیت اشغال روبه‌رو شد.";
                    break;
                case "missed_no_answer":
                    body = caller + " با شما تماس گرفت، اما تماس پاسخ داده نشد.";
                    break;
                case "queue_timeout":
                    body = caller + " تا پایان مهلت در صف منتظر ماند و پاسخی دریافت نکرد.";
                    break;
                default:
                    body = "تماس‌گیرنده: " + caller + "\nوضعیت: " + item.Status;
                    break;
            }
        }

        private void OnSettings(object sender, EventArgs e)
        {
            using (var form = new SettingsForm())
            {
                if (form.ShowDialog() == DialogResult.OK) StartClient();
            }
        }

        private void OnTestPopup(object sender, EventArgs e)
        {
            ShowEvent(new PopupEvent
            {
                Id = 0,
                CallId = "test-" + Guid.NewGuid().ToString("N"),
                Extension = SettingsManager.Load().Extension,
                ExtensionName = "داخلی شما",
                CallerName = "اعلان آزمایشی",
                CallerNumber = "",
                Status = "ringing"
            });
        }

        private void OnExit(object sender, EventArgs e)
        {
            StopClient();
            foreach (var popup in new List<PopupForm>(popups.Values)) if (!popup.IsDisposed) popup.Close();
            trayIcon.Visible = false;
            trayIcon.Dispose();
            dispatchForm.Close();
            ExitThread();
        }
    }
}
