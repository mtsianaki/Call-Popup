using System;
using System.Collections;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace CallPopup
{
    public sealed class PopupEvent
    {
        public int Id;
        public string CallId;
        public string Status;
        public string Extension;
        public string ExtensionName;
        public string CallerNumber;
        public string CallerName;
        public string QueueName;
        public string QueueLabel;
    }

    public sealed class ApiPoller : IDisposable
    {
        private readonly AppSettings settings;
        private readonly CancellationTokenSource cancellation = new CancellationTokenSource();
        private readonly HttpClient http;
        private readonly JavaScriptSerializer serializer = new JavaScriptSerializer();
        private Task runner;
        private string currentStatus = "";

        public event Action<PopupEvent> EventReceived;
        public event Action<string> StatusChanged;

        public ApiPoller(AppSettings appSettings)
        {
            settings = appSettings;
            var handler = new HttpClientHandler { AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate };
            http = new HttpClient(handler);
            http.Timeout = TimeSpan.FromSeconds(20);
            http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", settings.DeviceToken);
            http.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        }

        public void Start()
        {
            runner = Task.Run((Func<Task>)RunAsync);
            runner.ContinueWith(_ => cancellation.Dispose(), TaskScheduler.Default);
        }

        private async Task RunAsync()
        {
            string root = settings.ApiBaseUrl.TrimEnd('/') + "/";
            Uri pollUri = new Uri(root + "poll.php");
            Uri ackUri = new Uri(root + "ack.php");
            SetStatus("در حال اتصال به پنل Issabel");
            while (!cancellation.IsCancellationRequested)
            {
                try
                {
                    using (var response = await http.GetAsync(pollUri, cancellation.Token).ConfigureAwait(false))
                    {
                        if (response.StatusCode == HttpStatusCode.Unauthorized || response.StatusCode == HttpStatusCode.Forbidden)
                        {
                            SetStatus("کلید دستگاه یا IP با پنل تطبیق ندارد");
                            await Task.Delay(5000, cancellation.Token).ConfigureAwait(false);
                            continue;
                        }
                        response.EnsureSuccessStatusCode();
                        string json = await response.Content.ReadAsStringAsync().ConfigureAwait(false);
                        IDictionary<string, object> rootObject = serializer.DeserializeObject(json) as IDictionary<string, object>;
                        if (rootObject != null && rootObject.ContainsKey("extension"))
                        {
                            string serverExtension = Convert.ToString(rootObject["extension"]);
                            if (!String.IsNullOrWhiteSpace(settings.Extension) && !String.Equals(serverExtension, settings.Extension, StringComparison.OrdinalIgnoreCase))
                            {
                                SetStatus("کلید دستگاه به داخلی دیگری تخصیص دارد");
                                await Task.Delay(5000, cancellation.Token).ConfigureAwait(false);
                                continue;
                            }
                        }
                        if (rootObject != null && rootObject.ContainsKey("events"))
                        {
                            IEnumerable values = rootObject["events"] as IEnumerable;
                            if (values != null)
                            {
                                foreach (object value in values)
                                {
                                    IDictionary<string, object> item = value as IDictionary<string, object>;
                                    if (item == null) continue;
                                    PopupEvent popupEvent = ReadEvent(item);
                                    if (popupEvent.Id <= 0) continue;
                                    var handler = EventReceived;
                                    if (handler != null) handler(popupEvent);
                                    await AcknowledgeAsync(ackUri, popupEvent.Id, cancellation.Token).ConfigureAwait(false);
                                }
                            }
                        }
                        SetStatus("متصل به Issabel — داخلی " + settings.Extension);
                    }
                    await Task.Delay(1500, cancellation.Token).ConfigureAwait(false);
                }
                catch (TaskCanceledException)
                {
                    if (!cancellation.IsCancellationRequested) SetStatus("پاسخی از پنل دریافت نشد؛ تلاش مجدد");
                }
                catch (Exception)
                {
                    SetStatus("ارتباط با پنل قطع است؛ تلاش مجدد");
                    try { await Task.Delay(3000, cancellation.Token).ConfigureAwait(false); }
                    catch (TaskCanceledException) { }
                }
            }
        }

        private async Task AcknowledgeAsync(Uri uri, int id, CancellationToken token)
        {
            string json = serializer.Serialize(new Dictionary<string, int> { { "id", id } });
            using (var content = new StringContent(json, Encoding.UTF8, "application/json"))
            using (var response = await http.PostAsync(uri, content, token).ConfigureAwait(false))
            {
                response.EnsureSuccessStatusCode();
            }
        }

        private static PopupEvent ReadEvent(IDictionary<string, object> item)
        {
            return new PopupEvent
            {
                Id = Convert.ToInt32(Get(item, "id", 0)),
                CallId = Get(item, "call_id", ""),
                Extension = Get(item, "extension", ""),
                ExtensionName = Get(item, "extension_name", ""),
                Status = Get(item, "status", ""),
                CallerNumber = Get(item, "caller_number", ""),
                CallerName = Get(item, "caller_name", ""),
                QueueName = Get(item, "queue_name", ""),
                QueueLabel = Get(item, "queue_label", "")
            };
        }

        private static string Get(IDictionary<string, object> item, string key, object fallback)
        {
            object value;
            return item.TryGetValue(key, out value) && value != null ? Convert.ToString(value) : Convert.ToString(fallback);
        }

        private void SetStatus(string status)
        {
            if (currentStatus == status) return;
            currentStatus = status;
            var handler = StatusChanged;
            if (handler != null) handler(status);
        }

        public void Dispose()
        {
            cancellation.Cancel();
            http.Dispose();
        }
    }
}
