using System;
using System.Drawing;
using System.Text.RegularExpressions;
using System.Windows.Forms;

namespace CallPopup
{
    public sealed class SettingsForm : Form
    {
        private readonly TextBox txtUrl = new TextBox();
        private readonly TextBox txtExtension = new TextBox();
        private readonly TextBox txtToken = new TextBox();
        private readonly CheckBox chkStartup = new CheckBox();
        private readonly Label lblError = new Label();
        private readonly Button saveButton = new Button();
        private bool machineManaged;

        public SettingsForm()
        {
            Text = "تنظیمات Call Popup";
            RightToLeft = RightToLeft.Yes;
            RightToLeftLayout = true;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            StartPosition = FormStartPosition.CenterScreen;
            MaximizeBox = false;
            MinimizeBox = false;
            AutoSize = true;
            AutoSizeMode = AutoSizeMode.GrowAndShrink;
            Padding = new Padding(18);

            var panel = new TableLayoutPanel { AutoSize = true, ColumnCount = 1, RowCount = 0, Dock = DockStyle.Fill };
            panel.Controls.Add(new Label { Text = "آدرس API پنل Issabel (HTTPS):", AutoSize = true });
            txtUrl.Width = 430;
            panel.Controls.Add(txtUrl);
            panel.Controls.Add(new Label { Text = "داخلی تخصیص‌یافته:", AutoSize = true, Margin = new Padding(0, 12, 0, 4) });
            txtExtension.Width = 430;
            panel.Controls.Add(txtExtension);
            panel.Controls.Add(new Label { Text = "کلید دستگاه (از پنل Issabel):", AutoSize = true, Margin = new Padding(0, 12, 0, 4) });
            txtToken.Width = 430;
            txtToken.UseSystemPasswordChar = true;
            panel.Controls.Add(txtToken);
            panel.Controls.Add(new Label { Text = "نمونه: https://pbx.example.com/modules/call_popup/api/", AutoSize = true, ForeColor = Color.DimGray, Margin = new Padding(0, 5, 0, 0) });
            chkStartup.Text = "اجرای خودکار Call Popup پس از ورود به ویندوز";
            chkStartup.AutoSize = true;
            chkStartup.Checked = true;
            panel.Controls.Add(chkStartup);
            lblError.AutoSize = true;
            lblError.ForeColor = Color.DarkRed;
            panel.Controls.Add(lblError);

            var buttons = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.LeftToRight, Margin = new Padding(0, 12, 0, 0) };
            saveButton.Text = "ذخیره";
            saveButton.AutoSize = true;
            var cancel = new Button { Text = "بستن", AutoSize = true };
            saveButton.Click += Save;
            cancel.Click += (s, e) => Close();
            buttons.Controls.Add(saveButton);
            buttons.Controls.Add(cancel);
            panel.Controls.Add(buttons);
            Controls.Add(panel);
            AcceptButton = saveButton;
            CancelButton = cancel;

            var settings = SettingsManager.Load();
            txtUrl.Text = settings.ApiBaseUrl;
            txtExtension.Text = settings.Extension;
            txtToken.Text = settings.DeviceToken;
            chkStartup.Checked = settings.StartWithWindows;
            machineManaged = settings.MachineManaged;
            if (machineManaged)
            {
                txtUrl.ReadOnly = true;
                txtExtension.ReadOnly = true;
                txtToken.ReadOnly = true;
                chkStartup.Enabled = false;
                saveButton.Enabled = false;
                lblError.ForeColor = Color.DarkSlateBlue;
                lblError.Text = "تنظیمات این کامپیوتر با اسکریپت مرکزی مدیریت می‌شود.";
            }
        }

        private void Save(object sender, EventArgs e)
        {
            if (machineManaged) return;
            Uri uri;
            if (!Uri.TryCreate(txtUrl.Text.Trim(), UriKind.Absolute, out uri) || uri.Scheme != Uri.UriSchemeHttps)
            {
                lblError.Text = "آدرس باید HTTPS معتبر باشد.";
                return;
            }
            string extension = txtExtension.Text.Trim();
            if (extension.Length == 0 || extension.Length > 64)
            {
                lblError.Text = "داخلی معتبر وارد کنید.";
                return;
            }
            string token = txtToken.Text.Trim();
            if (!Regex.IsMatch(token, "^[a-fA-F0-9]{64}$"))
            {
                lblError.Text = "کلید دستگاه باید همان کلید ۶۴ کاراکتری پنل باشد.";
                return;
            }
            SettingsManager.Save(new AppSettings { ApiBaseUrl = uri.ToString(), Extension = extension, DeviceToken = token, StartWithWindows = chkStartup.Checked });
            DialogResult = DialogResult.OK;
            Close();
        }
    }
}
