using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.ServiceProcess;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace CallPopup
{
    public sealed class CallPopupWindowsService : ServiceBase
    {
        private const int HeartbeatSeconds = 60;
        private readonly JavaScriptSerializer serializer = new JavaScriptSerializer();
        private CancellationTokenSource cancellation;
        private Task worker;
        private HttpClient http;
        private AppSettings settings;
        private string lastError = "";

        public CallPopupWindowsService()
        {
            ServiceName = "FarzinCallPopupService";
            CanStop = true;
            CanPauseAndContinue = false;
            AutoLog = true;
        }

        protected override void OnStart(string[] args)
        {
            settings = SettingsManager.LoadService();
            if (String.IsNullOrWhiteSpace(settings.ApiBaseUrl) || String.IsNullOrWhiteSpace(settings.DeviceToken))
                throw new InvalidOperationException("Call Popup service configuration is missing or unreadable.");

            Uri apiUri;
            if (!Uri.TryCreate(settings.ApiBaseUrl, UriKind.Absolute, out apiUri) || apiUri.Scheme != Uri.UriSchemeHttps)
                throw new InvalidOperationException("Call Popup service requires a valid HTTPS API URL.");

            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            http = new HttpClient();
            http.Timeout = TimeSpan.FromSeconds(20);
            http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", settings.DeviceToken);
            http.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));

            cancellation = new CancellationTokenSource();
            worker = Task.Run(() => RunAsync(cancellation.Token));
        }

        protected override void OnStop()
        {
            if (cancellation != null)
            {
                cancellation.Cancel();
                if (worker != null) worker.Wait(TimeSpan.FromSeconds(10));
                cancellation.Dispose();
                cancellation = null;
            }
            if (http != null)
            {
                http.Dispose();
                http = null;
            }
        }

        private async Task RunAsync(CancellationToken token)
        {
            Uri heartbeatUri = new Uri(settings.ApiBaseUrl.TrimEnd('/') + "/heartbeat.php");
            while (!token.IsCancellationRequested)
            {
                try
                {
                    await SendHeartbeatAsync(heartbeatUri, token).ConfigureAwait(false);
                    lastError = "";
                }
                catch (OperationCanceledException)
                {
                    if (token.IsCancellationRequested) break;
                    lastError = "Heartbeat timed out.";
                }
                catch (Exception ex)
                {
                    lastError = ShortError(ex);
                }

                try { await Task.Delay(TimeSpan.FromSeconds(HeartbeatSeconds), token).ConfigureAwait(false); }
                catch (OperationCanceledException) { break; }
            }
        }

        private async Task SendHeartbeatAsync(Uri uri, CancellationToken token)
        {
            var payload = new Dictionary<string, object>
            {
                { "computer_name", Environment.MachineName },
                { "extension", settings.Extension ?? "" },
                { "version", typeof(CallPopupWindowsService).Assembly.GetName().Version.ToString() },
                { "ui_running", IsInteractiveClientRunning() },
                { "last_error", lastError }
            };
            string json = serializer.Serialize(payload);
            using (var content = new StringContent(json, Encoding.UTF8, "application/json"))
            using (var response = await http.PostAsync(uri, content, token).ConfigureAwait(false))
            {
                response.EnsureSuccessStatusCode();
            }
        }

        private static bool IsInteractiveClientRunning()
        {
            int serviceProcessId = Process.GetCurrentProcess().Id;
            Process[] processes;
            try { processes = Process.GetProcessesByName("CallPopup"); }
            catch (System.ComponentModel.Win32Exception) { return false; }
            foreach (Process process in processes)
            {
                using (process)
                {
                    try
                    {
                        if (process.Id != serviceProcessId && process.SessionId > 0) return true;
                    }
                    catch (InvalidOperationException) { }
                    catch (System.ComponentModel.Win32Exception) { }
                }
            }
            return false;
        }

        private static string ShortError(Exception ex)
        {
            string message = ex.GetType().Name + ": " + ex.Message;
            message = message.Replace('\r', ' ').Replace('\n', ' ').Trim();
            return message.Length > 200 ? message.Substring(0, 200) : message;
        }
    }
}
