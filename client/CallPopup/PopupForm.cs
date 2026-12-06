using System;
using System.Drawing;
using System.Windows.Forms;

namespace CallPopup
{
    public sealed class PopupForm : Form
    {
        private readonly Label titleLabel;
        private readonly Label messageLabel;
        private readonly Timer timer;

        public PopupForm(string title, string message)
        {
            RightToLeft = RightToLeft.Yes;
            RightToLeftLayout = true;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            StartPosition = FormStartPosition.Manual;
            MaximizeBox = false;
            MinimizeBox = false;
            TopMost = true;
            ShowInTaskbar = false;
            Padding = new Padding(18);
            Width = 430;
            AutoSize = true;
            AutoSizeMode = AutoSizeMode.GrowAndShrink;
            KeyPreview = true;

            var panel = new TableLayoutPanel { AutoSize = true, ColumnCount = 1, Dock = DockStyle.Fill };
            titleLabel = new Label { AutoSize = true, Font = new Font("Tahoma", 12, FontStyle.Bold), Margin = new Padding(0, 0, 0, 12) };
            messageLabel = new Label { AutoSize = true, Font = new Font("Tahoma", 11), MaximumSize = new Size(380, 0) };
            var close = new Button { Text = "بستن", AutoSize = true, Margin = new Padding(0, 16, 0, 0) };
            close.Click += (s, e) => Close();
            panel.Controls.Add(titleLabel);
            panel.Controls.Add(messageLabel);
            panel.Controls.Add(close);
            Controls.Add(panel);
            AcceptButton = close;
            CancelButton = close;
            KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape || e.KeyCode == Keys.Enter) Close(); };

            timer = new Timer { Interval = 12000 };
            timer.Tick += (s, e) => Close();
            UpdateMessage(title, message);
        }

        public void UpdateMessage(string title, string message)
        {
            titleLabel.Text = title ?? "تماس";
            messageLabel.Text = message ?? "";
            timer.Stop();
            timer.Start();
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Screen screen = Screen.PrimaryScreen ?? Screen.FromPoint(Cursor.Position);
            Rectangle workArea = screen.WorkingArea;
            const int margin = 16;
            int x = Math.Max(workArea.Left + margin, workArea.Right - Width - margin);
            int y = Math.Max(workArea.Top + margin, workArea.Bottom - Height - margin);
            Location = new Point(x, y);
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            timer.Stop();
            timer.Dispose();
            base.OnFormClosed(e);
        }
    }
}
