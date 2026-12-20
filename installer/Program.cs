// Tidespeed installer / uninstaller.
// Single-file C# WinForms app targeting .NET Framework 4.8 so it runs on a
// stock Windows 10/11 without any extra runtime. The payload (the app's
// Release folder) is embedded as a zip resource named "payload.zip".
//
// Build (see .github/workflows/build.yml):
//   csc.exe /target:winexe /platform:anycpu /optimize+
//     /resource:payload.zip,payload.zip
//     /win32icon:..\ui\flutter\assets\icon\icon.ico
//     /reference:System.IO.Compression.dll
//     /reference:System.IO.Compression.FileSystem.dll
//     Program.cs
//
// Run with /uninstall to act as the uninstaller (a copy of this exe is
// placed in the install folder as uninstall.exe).

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Tidespeed セットアップ")]
[assembly: AssemblyProduct("Tidespeed")]
[assembly: AssemblyCompany("seasea1010")]

namespace TidespeedInstaller
{
    internal static class Program
    {
        // Replaced by the build workflow with the release version.
        internal const string Version = "__VERSION__";
        internal const string AppName = "Tidespeed";
        internal const string ExeName = "tidespeed.exe";
        internal const string Publisher = "seasea1010";
        internal const string UninstallKeyPath =
            @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Tidespeed";

        internal static string DisplayVersion
        {
            get { return Version.StartsWith("__") ? "開発版" : Version; }
        }

        [STAThread]
        private static int Main(string[] args)
        {
            bool uninstall = false;
            foreach (string arg in args)
            {
                if (string.Equals(arg, "/uninstall", StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(arg, "-uninstall", StringComparison.OrdinalIgnoreCase))
                {
                    uninstall = true;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new InstallerForm(uninstall));
            return 0;
        }
    }

    // ---------------------------------------------------------------- theme

    internal sealed class Theme
    {
        public bool Dark;
        public Color Background;
        public Color Card;
        public Color CardBorder;
        public Color Text;
        public Color Muted;
        public Color InputBackground;
        public Color TrackBackground;

        public static readonly Color Navy = Color.FromArgb(0x0B, 0x2E, 0x3F);
        public static readonly Color Cyan = Color.FromArgb(0x2E, 0xC5, 0xD3);
        public static readonly Color CyanDark = Color.FromArgb(0x14, 0x6B, 0x7D);

        public static Theme FromSystem()
        {
            bool dark = false;
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(
                    @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                {
                    if (key != null)
                    {
                        object value = key.GetValue("AppsUseLightTheme");
                        if (value is int && (int)value == 0) dark = true;
                    }
                }
            }
            catch { /* fall through to light */ }

            Theme t = new Theme();
            t.Dark = dark;
            if (dark)
            {
                t.Background = Color.FromArgb(0x1B, 0x1B, 0x1F);
                t.Card = Color.FromArgb(0x26, 0x26, 0x2C);
                t.CardBorder = Color.FromArgb(0x3A, 0x3A, 0x42);
                t.Text = Color.FromArgb(0xF2, 0xF2, 0xF4);
                t.Muted = Color.FromArgb(0xA8, 0xA8, 0xB3);
                t.InputBackground = Color.FromArgb(0x1F, 0x1F, 0x24);
                t.TrackBackground = Color.FromArgb(0x33, 0x33, 0x3A);
            }
            else
            {
                t.Background = Color.FromArgb(0xF4, 0xF6, 0xF7);
                t.Card = Color.White;
                t.CardBorder = Color.FromArgb(0xDE, 0xE3, 0xE6);
                t.Text = Color.FromArgb(0x16, 0x22, 0x28);
                t.Muted = Color.FromArgb(0x5C, 0x6B, 0x73);
                t.InputBackground = Color.White;
                t.TrackBackground = Color.FromArgb(0xE2, 0xE8, 0xEB);
            }
            return t;
        }
    }

    internal static class Ui
    {
        public static Font Font(float size, bool bold)
        {
            string[] families = { "Segoe UI Variable Text", "Yu Gothic UI", "Segoe UI", "Meiryo" };
            foreach (string family in families)
            {
                try
                {
                    Font f = new Font(family, size, bold ? FontStyle.Bold : FontStyle.Regular);
                    if (string.Equals(f.FontFamily.Name, family, StringComparison.OrdinalIgnoreCase))
                        return f;
                    f.Dispose();
                }
                catch { }
            }
            return new Font(FontFamily.GenericSansSerif, size,
                bold ? FontStyle.Bold : FontStyle.Regular);
        }

        public static GraphicsPath RoundedRect(RectangleF rect, float radius)
        {
            GraphicsPath path = new GraphicsPath();
            float d = radius * 2f;
            path.AddArc(rect.X, rect.Y, d, d, 180, 90);
            path.AddArc(rect.Right - d, rect.Y, d, d, 270, 90);
            path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0, 90);
            path.AddArc(rect.X, rect.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }

        public static double EaseOutCubic(double t)
        {
            double u = 1.0 - t;
            return 1.0 - u * u * u;
        }
    }

    // ------------------------------------------------------------- controls

    internal sealed class CardPanel : Panel
    {
        private readonly Theme _theme;
        public CardPanel(Theme theme)
        {
            _theme = theme;
            DoubleBuffered = true;
            BackColor = Color.Transparent;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            RectangleF rect = new RectangleF(0.5f, 0.5f, Width - 1f, Height - 1f);
            using (GraphicsPath path = Ui.RoundedRect(rect, 10f))
            using (SolidBrush fill = new SolidBrush(_theme.Card))
            using (Pen border = new Pen(_theme.CardBorder))
            {
                e.Graphics.FillPath(fill, path);
                e.Graphics.DrawPath(border, path);
            }
            base.OnPaint(e);
        }
    }

    internal sealed class FluentButton : Control
    {
        private readonly Theme _theme;
        private bool _hover;
        private bool _pressed;
        public bool Primary;
        public bool Danger;

        public FluentButton(Theme theme, string text, bool primary)
        {
            _theme = theme;
            Text = text;
            Primary = primary;
            Height = 38;
            Width = 128;
            Cursor = Cursors.Hand;
            DoubleBuffered = true;
            Font = Ui.Font(10f, primary);
            SetStyle(ControlStyles.Selectable, true);
            TabStop = true;
        }

        protected override void OnMouseEnter(EventArgs e) { _hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { _hover = false; _pressed = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { _pressed = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { _pressed = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Enter || e.KeyCode == Keys.Space)
            {
                OnClick(EventArgs.Empty);
                e.Handled = true;
            }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            e.Graphics.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;

            Color fill;
            Color fore;
            Color border;
            if (!Enabled)
            {
                fill = _theme.TrackBackground;
                fore = _theme.Muted;
                border = _theme.CardBorder;
            }
            else if (Primary)
            {
                fill = _pressed ? Theme.CyanDark : (_hover ? Color.FromArgb(0x3E, 0xCF, 0xDD) : Theme.Cyan);
                fore = Color.FromArgb(0x06, 0x2A, 0x33);
                border = fill;
            }
            else if (Danger)
            {
                fill = _pressed ? Color.FromArgb(0xB0, 0x2A, 0x2A)
                     : (_hover ? Color.FromArgb(0xD6, 0x3A, 0x3A) : Color.FromArgb(0xC4, 0x33, 0x33));
                fore = Color.White;
                border = fill;
            }
            else
            {
                fill = _pressed ? _theme.TrackBackground
                     : (_hover ? (_theme.Dark ? Color.FromArgb(0x30, 0x30, 0x37) : Color.FromArgb(0xEE, 0xF2, 0xF3)) : _theme.Card);
                fore = _theme.Text;
                border = _theme.CardBorder;
            }

            RectangleF rect = new RectangleF(0.5f, 0.5f, Width - 1f, Height - 1f);
            using (GraphicsPath path = Ui.RoundedRect(rect, 7f))
            using (SolidBrush brush = new SolidBrush(fill))
            using (Pen pen = new Pen(border))
            {
                e.Graphics.FillPath(brush, path);
                e.Graphics.DrawPath(pen, path);
            }

            if (Focused && Enabled)
            {
                RectangleF focus = new RectangleF(3.5f, 3.5f, Width - 7f, Height - 7f);
                using (GraphicsPath path = Ui.RoundedRect(focus, 5f))
                using (Pen pen = new Pen(Theme.CyanDark))
                {
                    pen.DashStyle = DashStyle.Dot;
                    e.Graphics.DrawPath(pen, path);
                }
            }

            TextRenderer.DrawText(e.Graphics, Text, Font,
                new Rectangle(0, 0, Width, Height), fore,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                TextFormatFlags.SingleLine);
        }
    }

    internal sealed class FluentCheckBox : Control
    {
        private readonly Theme _theme;
        private bool _checked;
        public event EventHandler CheckedChanged;

        public FluentCheckBox(Theme theme, string text, bool initial)
        {
            _theme = theme;
            Text = text;
            _checked = initial;
            Height = 30;
            Cursor = Cursors.Hand;
            DoubleBuffered = true;
            Font = Ui.Font(10f, false);
            TabStop = true;
        }

        public bool Checked
        {
            get { return _checked; }
            set
            {
                if (_checked == value) return;
                _checked = value;
                Invalidate();
                EventHandler handler = CheckedChanged;
                if (handler != null) handler(this, EventArgs.Empty);
            }
        }

        protected override void OnClick(EventArgs e)
        {
            if (Enabled) Checked = !_checked;
            base.OnClick(e);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space)
            {
                if (Enabled) Checked = !_checked;
                e.Handled = true;
            }
            base.OnKeyDown(e);
        }

        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            int box = 20;
            int y = (Height - box) / 2;
            RectangleF rect = new RectangleF(0.5f, y + 0.5f, box - 1f, box - 1f);
            using (GraphicsPath path = Ui.RoundedRect(rect, 5f))
            {
                if (_checked && Enabled)
                {
                    using (SolidBrush brush = new SolidBrush(Theme.Cyan))
                        e.Graphics.FillPath(brush, path);
                }
                else
                {
                    using (SolidBrush brush = new SolidBrush(_theme.InputBackground))
                    using (Pen pen = new Pen(_theme.Muted))
                    {
                        e.Graphics.FillPath(brush, path);
                        e.Graphics.DrawPath(pen, path);
                    }
                }
            }

            if (_checked)
            {
                using (Pen pen = new Pen(Enabled ? Color.FromArgb(0x06, 0x2A, 0x33) : _theme.Muted, 2.2f))
                {
                    pen.StartCap = LineCap.Round;
                    pen.EndCap = LineCap.Round;
                    e.Graphics.DrawLines(pen, new[]
                    {
                        new PointF(4.5f, y + 10.5f),
                        new PointF(8.5f, y + 14.5f),
                        new PointF(15.5f, y + 5.5f)
                    });
                }
            }

            if (Focused && Enabled)
            {
                using (Pen pen = new Pen(Theme.CyanDark))
                {
                    pen.DashStyle = DashStyle.Dot;
                    e.Graphics.DrawRectangle(pen, 0, y, box, box);
                }
            }

            TextRenderer.DrawText(e.Graphics, Text, Font,
                new Rectangle(box + 10, 0, Width - box - 10, Height),
                Enabled ? _theme.Text : _theme.Muted,
                TextFormatFlags.Left | TextFormatFlags.VerticalCenter |
                TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
        }
    }

    internal sealed class FluentProgressBar : Control
    {
        private readonly Theme _theme;
        private readonly System.Windows.Forms.Timer _timer;
        private double _target;   // 0..1
        private double _shown;    // animated value
        private double _pulse;    // indeterminate sweep phase

        public FluentProgressBar(Theme theme)
        {
            _theme = theme;
            Height = 8;
            DoubleBuffered = true;
            _timer = new System.Windows.Forms.Timer();
            _timer.Interval = 16;
            _timer.Tick += OnTick;
            _timer.Start();
        }

        public void SetProgress(double value)
        {
            if (value < 0) value = 0;
            if (value > 1) value = 1;
            _target = value;
        }

        private void OnTick(object sender, EventArgs e)
        {
            double diff = _target - _shown;
            if (Math.Abs(diff) > 0.0005)
            {
                _shown += diff * 0.14;
                if (Math.Abs(_target - _shown) <= 0.0005) _shown = _target;
                Invalidate();
            }
            else if (_target < 1.0 && _target <= 0.0)
            {
                // Waiting for the first byte: gentle sweep so it never
                // looks frozen.
                _pulse += 0.012;
                if (_pulse > 1.4) _pulse = -0.4;
                Invalidate();
            }
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) _timer.Dispose();
            base.Dispose(disposing);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            RectangleF track = new RectangleF(0, 0, Width, Height);
            using (GraphicsPath path = Ui.RoundedRect(track, Height / 2f))
            using (SolidBrush brush = new SolidBrush(_theme.TrackBackground))
            {
                e.Graphics.FillPath(brush, path);
            }

            float fillWidth = (float)(Width * _shown);
            if (fillWidth > 0.5f)
            {
                if (fillWidth < Height) fillWidth = Height;
                RectangleF fill = new RectangleF(0, 0, fillWidth, Height);
                using (GraphicsPath path = Ui.RoundedRect(fill, Height / 2f))
                using (SolidBrush brush = new SolidBrush(Theme.Cyan))
                {
                    e.Graphics.FillPath(brush, path);
                }
            }
            else if (_target <= 0.0)
            {
                float sweepWidth = Width * 0.28f;
                float x = (float)(_pulse * Width);
                RectangleF sweep = new RectangleF(x, 0, sweepWidth, Height);
                using (GraphicsPath clip = Ui.RoundedRect(track, Height / 2f))
                {
                    Region old = e.Graphics.Clip;
                    e.Graphics.SetClip(clip);
                    using (GraphicsPath path = Ui.RoundedRect(sweep, Height / 2f))
                    using (SolidBrush brush = new SolidBrush(Theme.Cyan))
                    {
                        e.Graphics.FillPath(brush, path);
                    }
                    e.Graphics.Clip = old;
                }
            }
        }
    }

    // Step list for the progress page: done steps get a check, the active
    // step gets a rotating arc, upcoming steps stay quiet.
    internal sealed class StepIndicator : Control
    {
        private readonly Theme _theme;
        private readonly System.Windows.Forms.Timer _timer;
        private string[] _steps = new string[0];
        private int _current;
        private float _spin;

        public StepIndicator(Theme theme)
        {
            _theme = theme;
            DoubleBuffered = true;
            Font = Ui.Font(10f, false);
            _timer = new System.Windows.Forms.Timer();
            _timer.Interval = 40;
            _timer.Tick += delegate
            {
                _spin += 14f;
                if (_spin >= 360f) _spin -= 360f;
                if (_current < _steps.Length) Invalidate();
            };
            _timer.Start();
        }

        public void SetSteps(string[] steps)
        {
            _steps = steps != null ? steps : new string[0];
            _current = 0;
            Height = Math.Max(1, _steps.Length) * 30;
            Invalidate();
        }

        // index == steps.Length means everything is done.
        public void SetCurrent(int index)
        {
            if (index < 0) index = 0;
            if (index > _steps.Length) index = _steps.Length;
            if (_current == index) return;
            _current = index;
            Invalidate();
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) _timer.Dispose();
            base.Dispose(disposing);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            e.Graphics.TextRenderingHint =
                System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
            for (int i = 0; i < _steps.Length; i++)
            {
                int cy = i * 30 + 15;
                RectangleF circle = new RectangleF(2f, cy - 10f, 20f, 20f);
                bool done = i < _current;
                bool active = i == _current;
                if (done)
                {
                    using (SolidBrush brush = new SolidBrush(Theme.Cyan))
                        e.Graphics.FillEllipse(brush, circle);
                    using (Pen pen = new Pen(Color.FromArgb(0x06, 0x2A, 0x33), 2.2f))
                    {
                        pen.StartCap = LineCap.Round;
                        pen.EndCap = LineCap.Round;
                        e.Graphics.DrawLines(pen, new[]
                        {
                            new PointF(7.5f, cy + 0.5f),
                            new PointF(11f, cy + 4f),
                            new PointF(17f, cy - 4.5f)
                        });
                    }
                }
                else if (active)
                {
                    using (Pen track = new Pen(_theme.TrackBackground, 2.6f))
                        e.Graphics.DrawEllipse(track, circle);
                    using (Pen arc = new Pen(Theme.Cyan, 2.6f))
                    {
                        arc.StartCap = LineCap.Round;
                        arc.EndCap = LineCap.Round;
                        e.Graphics.DrawArc(arc, circle, _spin, 110f);
                    }
                    using (SolidBrush brush = new SolidBrush(Theme.CyanDark))
                        e.Graphics.FillEllipse(brush,
                            new RectangleF(9f, cy - 3f, 6f, 6f));
                }
                else
                {
                    using (Pen pen = new Pen(_theme.CardBorder, 1.6f))
                        e.Graphics.DrawEllipse(pen, circle);
                }

                if (i < _steps.Length - 1)
                {
                    using (Pen pen = new Pen(
                        done ? Theme.Cyan : _theme.CardBorder, 1.6f))
                    {
                        e.Graphics.DrawLine(pen, 12f, cy + 12f, 12f, cy + 18f);
                    }
                }

                Font font = active ? Ui.Font(10f, true) : Font;
                Color color = active ? _theme.Text
                    : (done ? _theme.Text : _theme.Muted);
                TextRenderer.DrawText(e.Graphics, _steps[i], font,
                    new Rectangle(36, cy - 14, Width - 36, 28), color,
                    TextFormatFlags.Left | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
                if (active) font.Dispose();
            }
        }
    }

    // ----------------------------------------------------------------- form

    internal sealed class InstallerForm : Form
    {
        private readonly Theme _theme;
        private readonly bool _uninstallMode;

        private Panel _pageHost;
        private Panel _currentPage;
        private Panel _incomingPage;
        private readonly System.Windows.Forms.Timer _slideTimer;
        private DateTime _slideStart;
        private int _slideDirection = 1;
        private bool _busy;

        // Install state
        private string _installDir;
        private bool _updateMode;      // existing install found: update flow
        private bool _sameVersion;     // existing version == this version
        private string _existingVersion;
        private TextBox _dirBox;
        private FluentCheckBox _desktopCheck;
        private FluentCheckBox _startMenuCheck;
        private FluentCheckBox _launchCheck;
        private FluentProgressBar _progress;
        private Label _progressLabel;
        private Label _progressDetail;
        private Label _progressPercent;
        private StepIndicator _steps;
        private string _errorMessage;

        private const int PageWidth = 712;
        private const int PageHeight = 356;

        public InstallerForm(bool uninstallMode)
        {
            _uninstallMode = uninstallMode;
            _theme = Theme.FromSystem();
            _installDir = DefaultInstallDir();

            if (!uninstallMode)
            {
                string existing = ExistingInstallDir();
                if (existing != null)
                {
                    _updateMode = true;
                    _installDir = existing;
                    _existingVersion = ExistingVersion();
                    _sameVersion = VersionsEqual(_existingVersion, Program.DisplayVersion);
                }
            }

            Text = uninstallMode ? "Tidespeed アンインストール"
                : (_updateMode ? "Tidespeed を更新" : "Tidespeed セットアップ");
            ClientSize = new Size(760, 560);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = _theme.Background;
            Font = Ui.Font(10f, false);
            DoubleBuffered = true;
            try
            {
                Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            }
            catch { }

            _slideTimer = new System.Windows.Forms.Timer();
            _slideTimer.Interval = 16;
            _slideTimer.Tick += OnSlideTick;

            BuildChrome();
            ShowPage(uninstallMode ? BuildUninstallConfirmPage() : BuildWelcomePage(), 0);
        }

        private static string DefaultInstallDir()
        {
            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(local, "Programs", "Tidespeed");
        }

        private string ExistingInstallDir()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(Program.UninstallKeyPath))
                {
                    if (key != null)
                    {
                        string dir = key.GetValue("InstallLocation") as string;
                        if (!string.IsNullOrEmpty(dir) &&
                            File.Exists(Path.Combine(dir, Program.ExeName)))
                            return dir;
                    }
                }
            }
            catch { }
            return null;
        }

        private string ExistingVersion()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(Program.UninstallKeyPath))
                {
                    if (key != null)
                    {
                        string version = key.GetValue("DisplayVersion") as string;
                        if (!string.IsNullOrEmpty(version)) return version.Trim();
                    }
                }
            }
            catch { }
            return null;
        }

        private static string NormalizeVersion(string version)
        {
            if (string.IsNullOrEmpty(version)) return "";
            string v = version.Trim();
            if (v.StartsWith("v") || v.StartsWith("V")) v = v.Substring(1);
            int plus = v.IndexOf('+');
            if (plus >= 0) v = v.Substring(0, plus);
            return v;
        }

        private static bool VersionsEqual(string a, string b)
        {
            string na = NormalizeVersion(a);
            string nb = NormalizeVersion(b);
            if (na.Length == 0 || nb.Length == 0) return false;
            if (string.Equals(na, nb, StringComparison.OrdinalIgnoreCase))
                return true;
            Version va;
            Version vb;
            if (Version.TryParse(na, out va) && Version.TryParse(nb, out vb))
            {
                // Treat 2.0 and 2.0.0 as the same version.
                return va.Major == vb.Major && va.Minor == vb.Minor &&
                    Math.Max(va.Build, 0) == Math.Max(vb.Build, 0) &&
                    Math.Max(va.Revision, 0) == Math.Max(vb.Revision, 0);
            }
            return false;
        }

        private string ExistingVersionLabel()
        {
            return string.IsNullOrEmpty(_existingVersion)
                ? "不明なバージョン" : _existingVersion;
        }

        // ---------------------------------------------------------- chrome

        private void BuildChrome()
        {
            Panel header = new Panel();
            header.Dock = DockStyle.Top;
            header.Height = 132;
            header.BackColor = Theme.Navy;
            header.Paint += PaintHeader;
            Controls.Add(header);

            Label title = new Label();
            title.Text = _uninstallMode ? "Tidespeed をアンインストール"
                : (_updateMode ? "Tidespeed を更新" : "Tidespeed セットアップ");
            title.Font = Ui.Font(19f, true);
            title.ForeColor = Color.White;
            title.BackColor = Color.Transparent;
            title.Location = new Point(108, 34);
            title.AutoSize = true;
            header.Controls.Add(title);

            Label subtitle = new Label();
            subtitle.Text = _uninstallMode
                ? "バージョン " + Program.DisplayVersion
                : (_updateMode
                    ? (_sameVersion
                        ? "バージョン " + Program.DisplayVersion + "（最新版）"
                        : "バージョン " + ExistingVersionLabel() + "  →  " +
                          Program.DisplayVersion)
                    : "高速で、シンプルなダウンロードマネージャー。  バージョン " +
                      Program.DisplayVersion);
            subtitle.Font = Ui.Font(10f, false);
            subtitle.ForeColor = Color.FromArgb(0xC7, 0xDE, 0xE6);
            subtitle.BackColor = Color.Transparent;
            subtitle.Location = new Point(110, 76);
            subtitle.AutoSize = true;
            header.Controls.Add(subtitle);

            _pageHost = new Panel();
            _pageHost.Location = new Point(24, 156);
            _pageHost.Size = new Size(PageWidth, PageHeight);
            _pageHost.BackColor = Color.Transparent;
            Controls.Add(_pageHost);

            Label footer = new Label();
            footer.Text = "インストール先は現在のユーザーのみです。管理者権限は不要です。";
            footer.Font = Ui.Font(8.5f, false);
            footer.ForeColor = _theme.Muted;
            footer.Location = new Point(24, 528);
            footer.AutoSize = true;
            Controls.Add(footer);
        }

        private void PaintHeader(object sender, PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Panel header = (Panel)sender;

            // App mark: rounded square, waves, down arrow (flat, no glow).
            RectangleF mark = new RectangleF(32, 30, 64, 64);
            using (GraphicsPath path = Ui.RoundedRect(mark, 14f))
            using (SolidBrush fill = new SolidBrush(Color.FromArgb(0x10, 0x3D, 0x54)))
            using (Pen border = new Pen(Color.FromArgb(0x1E, 0x55, 0x6E)))
            {
                g.FillPath(fill, path);
                g.DrawPath(border, path);
            }
            using (GraphicsPath clip = Ui.RoundedRect(mark, 14f))
            {
                Region old = g.Clip;
                g.SetClip(clip);
                DrawWave(g, mark, 50f, Theme.CyanDark, 5f);
                DrawWave(g, mark, 60f, Theme.Cyan, 5f);
                g.Clip = old;
            }
            using (Pen pen = new Pen(Color.White, 6f))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                pen.LineJoin = LineJoin.Round;
                g.DrawLines(pen, new[]
                {
                    new PointF(64, 42),
                    new PointF(64, 66),
                    new PointF(52, 55),
                    new PointF(64, 68),
                    new PointF(76, 55)
                });
            }

            // Quiet wave lines along the bottom edge of the header.
            DrawWave(g, new RectangleF(0, 0, header.Width, header.Height),
                header.Height - 16f, Color.FromArgb(0x14, 0x4A, 0x61), 3f);
            DrawWave(g, new RectangleF(0, 0, header.Width, header.Height),
                header.Height - 7f, Color.FromArgb(0x17, 0x5C, 0x75), 3f);
        }

        private static void DrawWave(Graphics g, RectangleF area, float baseY, Color color, float width)
        {
            List<PointF> points = new List<PointF>();
            for (float x = area.X - 4; x <= area.Right + 4; x += 4f)
            {
                double phase = (x - area.X) / Math.Max(24f, area.Width) * Math.PI * 2.0;
                float y = baseY + (float)Math.Sin(phase) * 4f;
                points.Add(new PointF(x, y));
            }
            using (Pen pen = new Pen(color, width))
            {
                pen.StartCap = LineCap.Round;
                pen.EndCap = LineCap.Round;
                g.DrawCurve(pen, points.ToArray(), 0.5f);
            }
        }

        // ------------------------------------------------------ page utils

        private Panel NewPage()
        {
            Panel page = new Panel();
            page.Size = new Size(PageWidth, PageHeight);
            page.Location = new Point(0, 0);
            page.BackColor = Color.Transparent;
            return page;
        }

        private Label Heading(Panel page, string text, int y)
        {
            Label label = new Label();
            label.Text = text;
            label.Font = Ui.Font(14f, true);
            label.ForeColor = _theme.Text;
            label.Location = new Point(4, y);
            label.AutoSize = true;
            page.Controls.Add(label);
            return label;
        }

        private Label Body(Panel page, string text, int x, int y, int width)
        {
            Label label = new Label();
            label.Text = text;
            label.Font = Ui.Font(10f, false);
            label.ForeColor = _theme.Muted;
            label.Location = new Point(x, y);
            label.Size = new Size(width, 64);
            page.Controls.Add(label);
            return label;
        }

        private FluentButton Button(Panel page, string text, bool primary, int x, int y,
            EventHandler onClick)
        {
            FluentButton button = new FluentButton(_theme, text, primary);
            button.Location = new Point(x, y);
            button.Click += onClick;
            page.Controls.Add(button);
            return button;
        }

        private void ShowPage(Panel page, int direction)
        {
            if (_currentPage == null || direction == 0)
            {
                if (_currentPage != null)
                {
                    _pageHost.Controls.Remove(_currentPage);
                    _currentPage.Dispose();
                }
                _currentPage = page;
                page.Location = new Point(0, 0);
                _pageHost.Controls.Add(page);
                page.BringToFront();
                FocusFirst(page);
                return;
            }

            _slideDirection = direction;
            _incomingPage = page;
            page.Location = new Point(direction * 56, 0);
            _pageHost.Controls.Add(page);
            page.BringToFront();
            _slideStart = DateTime.UtcNow;
            _slideTimer.Start();
        }

        private void OnSlideTick(object sender, EventArgs e)
        {
            const double durationMs = 260.0;
            double t = (DateTime.UtcNow - _slideStart).TotalMilliseconds / durationMs;
            if (t >= 1.0)
            {
                _slideTimer.Stop();
                Panel old = _currentPage;
                _currentPage = _incomingPage;
                _incomingPage = null;
                if (_currentPage != null) _currentPage.Location = new Point(0, 0);
                if (old != null)
                {
                    _pageHost.Controls.Remove(old);
                    old.Dispose();
                }
                if (_currentPage != null) FocusFirst(_currentPage);
                return;
            }

            double eased = Ui.EaseOutCubic(t);
            int offset = (int)Math.Round(56 * (1.0 - eased));
            if (_incomingPage != null)
                _incomingPage.Location = new Point(_slideDirection * offset, 0);
            if (_currentPage != null)
                _currentPage.Location = new Point(-_slideDirection * (56 - offset) / 2, 0);
        }

        private static void FocusFirst(Panel page)
        {
            foreach (Control control in page.Controls)
            {
                FluentButton button = control as FluentButton;
                if (button != null && button.Primary && button.Enabled)
                {
                    button.Focus();
                    return;
                }
            }
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (_busy)
            {
                DialogResult result = MessageBox.Show(this,
                    "処理の途中です。閉じると中途半端な状態になる可能性があります。\n本当に閉じますか？",
                    "確認", MessageBoxButtons.YesNo, MessageBoxIcon.Warning);
                if (result != DialogResult.Yes)
                {
                    e.Cancel = true;
                    return;
                }
            }
            base.OnFormClosing(e);
        }

        // ---------------------------------------------------- install flow

        private Panel BuildWelcomePage()
        {
            Panel page = NewPage();

            if (_updateMode && _sameVersion)
            {
                Heading(page, "最新版がインストールされています", 6);
                Body(page,
                    "Tidespeed " + Program.DisplayVersion +
                    " はすでにインストールされています。
" +
                    "調子が悪いときは、同じバージョンを再インストールできます。
" +
                    "設定とダウンロード履歴はそのまま残ります。",
                    4, 44, 680);
                AddInfoCard(page, "現在のインストール",
                    "・ バージョン: " + ExistingVersionLabel() + "
" +
                    "・ インストール先: " + _installDir + "
" +
                    "・ ショートカットはそのまま使えます");
                Button(page, "閉じる", false, PageWidth - 272, PageHeight - 48,
                    delegate { Close(); });
                FluentButton reinstall = Button(page, "再インストール", true,
                    PageWidth - 164, PageHeight - 48,
                    delegate { StartUpdate(); });
                reinstall.Width = 160;
                return page;
            }

            if (_updateMode)
            {
                Heading(page, "Tidespeedを更新", 6);
                Body(page,
                    "新しいバージョンへ更新します。インストール先やショートカットは
" +
                    "今のままです。設定とダウンロード履歴もそのまま残ります。",
                    4, 44, 680);
                AddInfoCard(page, "更新内容",
                    "・ バージョン: " + ExistingVersionLabel() + "  →  " +
                        Program.DisplayVersion + "
" +
                    "・ インストール先: " + _installDir + "（変更なし）
" +
                    "・ ショートカットはそのまま使えます");
                Button(page, "キャンセル", false, PageWidth - 272, PageHeight - 48,
                    delegate { Close(); });
                Button(page, "更新する", true, PageWidth - 132, PageHeight - 48,
                    delegate { StartUpdate(); });
                return page;
            }

            Heading(page, "ようこそ", 6);
            Body(page,
                "Tidespeed をこのPCにインストールします。
" +
                "日本語UI、同時ダウンロード強化、Chrome拡張連携つきです。",
                4, 44, 640);
            AddInfoCard(page, "インストール内容",
                "・ アプリ本体（現在のユーザーのみ、管理者権限不要）
" +
                "・ スタートメニューとデスクトップのショートカット（次の画面で選択）
" +
                "・ アンインストーラーは「設定 → アプリ」から実行できます");
            Button(page, "キャンセル", false, PageWidth - 272, PageHeight - 48,
                delegate { Close(); });
            Button(page, "次へ", true, PageWidth - 132, PageHeight - 48,
                delegate { ShowPage(BuildOptionsPage(), 1); });
            return page;
        }

        private void AddInfoCard(Panel page, string title, string body)
        {
            CardPanel card = new CardPanel(_theme);
            card.Location = new Point(0, 122);
            card.Size = new Size(PageWidth, 118);
            page.Controls.Add(card);

            Label cardTitle = new Label();
            cardTitle.Text = title;
            cardTitle.Font = Ui.Font(10.5f, true);
            cardTitle.ForeColor = _theme.Text;
            cardTitle.Location = new Point(20, 16);
            cardTitle.AutoSize = true;
            card.Controls.Add(cardTitle);

            Label cardBody = new Label();
            cardBody.Text = body;
            cardBody.Font = Ui.Font(10f, false);
            cardBody.ForeColor = _theme.Muted;
            cardBody.Location = new Point(20, 44);
            cardBody.Size = new Size(660, 64);
            card.Controls.Add(cardBody);
        }

        private Panel BuildOptionsPage()
        {
            Panel page = NewPage();
            Heading(page, "インストール先とオプション", 6);

            Label dirLabel = new Label();
            dirLabel.Text = "インストール先フォルダー";
            dirLabel.Font = Ui.Font(10f, true);
            dirLabel.ForeColor = _theme.Text;
            dirLabel.Location = new Point(4, 48);
            dirLabel.AutoSize = true;
            page.Controls.Add(dirLabel);

            _dirBox = new TextBox();
            _dirBox.Text = _installDir;
            _dirBox.Font = Ui.Font(10f, false);
            _dirBox.BackColor = _theme.InputBackground;
            _dirBox.ForeColor = _theme.Text;
            _dirBox.BorderStyle = BorderStyle.FixedSingle;
            _dirBox.Location = new Point(4, 76);
            _dirBox.Size = new Size(PageWidth - 148, 32);
            page.Controls.Add(_dirBox);

            FluentButton browse = new FluentButton(_theme, "参照...", false);
            browse.Width = 128;
            browse.Location = new Point(PageWidth - 132, 74);
            browse.Click += delegate
            {
                using (FolderBrowserDialog dialog = new FolderBrowserDialog())
                {
                    dialog.Description = "インストール先フォルダーを選んでください";
                    dialog.SelectedPath = _dirBox.Text;
                    if (dialog.ShowDialog(this) == DialogResult.OK)
                        _dirBox.Text = dialog.SelectedPath;
                }
            };
            page.Controls.Add(browse);

            CardPanel card = new CardPanel(_theme);
            card.Location = new Point(0, 132);
            card.Size = new Size(PageWidth, 112);
            page.Controls.Add(card);

            _desktopCheck = new FluentCheckBox(_theme, "デスクトップにショートカットを作成する", true);
            _desktopCheck.Location = new Point(20, 18);
            _desktopCheck.Width = 500;
            card.Controls.Add(_desktopCheck);

            _startMenuCheck = new FluentCheckBox(_theme, "スタートメニューにショートカットを作成する", true);
            _startMenuCheck.Location = new Point(20, 58);
            _startMenuCheck.Width = 500;
            card.Controls.Add(_startMenuCheck);

            Button(page, "戻る", false, PageWidth - 412, PageHeight - 48,
                delegate { ShowPage(BuildWelcomePage(), -1); });
            Button(page, "キャンセル", false, PageWidth - 272, PageHeight - 48,
                delegate { Close(); });
            Button(page, "インストール", true, PageWidth - 132, PageHeight - 48,
                delegate { StartInstall(); });
            return page;
        }

        private Panel BuildProgressPage(string heading, string initialLabel, string[] steps)
        {
            Panel page = NewPage();
            Heading(page, heading, 6);

            CardPanel card = new CardPanel(_theme);
            card.Location = new Point(0, 52);
            card.Size = new Size(PageWidth, 108);
            page.Controls.Add(card);

            _progressLabel = new Label();
            _progressLabel.Text = initialLabel;
            _progressLabel.Font = Ui.Font(10.5f, true);
            _progressLabel.ForeColor = _theme.Text;
            _progressLabel.Location = new Point(20, 16);
            _progressLabel.Size = new Size(560, 28);
            card.Controls.Add(_progressLabel);

            _progressPercent = new Label();
            _progressPercent.Text = "0%";
            _progressPercent.Font = Ui.Font(13f, true);
            _progressPercent.ForeColor = Theme.CyanDark;
            _progressPercent.Location = new Point(PageWidth - 100, 12);
            _progressPercent.Size = new Size(80, 32);
            _progressPercent.TextAlign = ContentAlignment.MiddleRight;
            card.Controls.Add(_progressPercent);

            _progress = new FluentProgressBar(_theme);
            _progress.Location = new Point(20, 54);
            _progress.Width = PageWidth - 40;
            card.Controls.Add(_progress);

            _progressDetail = new Label();
            _progressDetail.Text = "";
            _progressDetail.Font = Ui.Font(9f, false);
            _progressDetail.ForeColor = _theme.Muted;
            _progressDetail.Location = new Point(20, 76);
            _progressDetail.Size = new Size(PageWidth - 40, 26);
            _progressDetail.AutoEllipsis = true;
            card.Controls.Add(_progressDetail);

            _steps = new StepIndicator(_theme);
            _steps.Location = new Point(8, 172);
            _steps.Width = PageWidth - 16;
            _steps.SetSteps(steps);
            page.Controls.Add(_steps);

            Label note = new Label();
            note.Text = "このウィンドウを閉じないでください。";
            note.Font = Ui.Font(9f, false);
            note.ForeColor = _theme.Muted;
            note.Location = new Point(4, PageHeight - 26);
            note.AutoSize = true;
            page.Controls.Add(note);
            return page;
        }

        private Panel BuildDonePage()
        {
            Panel page = NewPage();
            string verb = _updateMode
                ? (_sameVersion ? "再インストール" : "更新") : "インストール";
            Heading(page, _errorMessage == null
                ? verb + "が完了しました" : verb + "に失敗しました", 6);
            Body(page,
                _errorMessage == null
                    ? (_updateMode
                        ? "Tidespeed を " + Program.DisplayVersion + " に" + verb +
                          "しました。\nインストール先: " + _installDir
                        : "Tidespeed を " + _installDir + " にインストールしました。")
                    : _errorMessage,
                4, 44, 680);

            if (_errorMessage == null)
            {
                _launchCheck = new FluentCheckBox(_theme, "今すぐ Tidespeed を起動する", true);
                _launchCheck.Location = new Point(4, 128);
                _launchCheck.Width = 420;
                page.Controls.Add(_launchCheck);
            }

            Button(page, "完了", true, PageWidth - 132, PageHeight - 48, delegate
            {
                if (_errorMessage == null && _launchCheck != null && _launchCheck.Checked)
                {
                    try
                    {
                        ProcessStartInfo info = new ProcessStartInfo();
                        info.FileName = Path.Combine(_installDir, Program.ExeName);
                        info.WorkingDirectory = _installDir;
                        info.UseShellExecute = true;
                        Process.Start(info);
                    }
                    catch (Exception ex)
                    {
                        MessageBox.Show(this, "起動できませんでした。\n" + ex.Message,
                            "Tidespeed", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    }
                }
                Close();
            });
            return page;
        }

        private void SetProgress(double value, string label)
        {
            if (InvokeRequired)
            {
                BeginInvoke(new Action<double, string>(SetProgress), value, label);
                return;
            }
            if (_progress != null) _progress.SetProgress(value);
            if (_progressPercent != null)
                _progressPercent.Text = ((int)Math.Round(value * 100)).ToString() + "%";
            if (_progressLabel != null && label != null)
                _progressLabel.Text = label;
        }

        private void SetStep(int index)
        {
            if (InvokeRequired)
            {
                BeginInvoke(new Action<int>(SetStep), index);
                return;
            }
            if (_steps != null) _steps.SetCurrent(index);
        }

        private void SetDetail(string text)
        {
            if (InvokeRequired)
            {
                BeginInvoke(new Action<string>(SetDetail), text);
                return;
            }
            if (_progressDetail != null)
                _progressDetail.Text = text != null ? text : "";
        }

        private static string TruncateMiddle(string text, int maxLength)
        {
            if (text == null || text.Length <= maxLength) return text;
            int keep = (maxLength - 1) / 2;
            return text.Substring(0, keep) + "…" +
                text.Substring(text.Length - keep);
        }

        private void StartInstall()
        {
            string dir = _dirBox.Text.Trim();
            if (dir.Length == 0)
            {
                MessageBox.Show(this, "インストール先を指定してください。", "確認",
                    MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            try
            {
                dir = Path.GetFullPath(dir);
            }
            catch (Exception ex)
            {
                MessageBox.Show(this, "インストール先が不正です。
" + ex.Message, "確認",
                    MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            _installDir = dir;
            RunInstall(dir, _desktopCheck.Checked, _startMenuCheck.Checked);
        }

        // Update flow: no destination or shortcut choices; the existing
        // install location and shortcuts are kept as they are.
        private void StartUpdate()
        {
            RunInstall(_installDir, false, false);
        }

        private void RunInstall(string dir, bool desktop, bool startMenu)
        {
            string verb = _updateMode
                ? (_sameVersion ? "再インストール" : "更新") : "インストール";
            if (IsAppRunning(dir))
            {
                DialogResult result = MessageBox.Show(this,
                    "Tidespeed が実行中です。" + verb + "のため閉じます。
続行しますか？",
                    "確認", MessageBoxButtons.YesNo, MessageBoxIcon.Question);
                if (result != DialogResult.Yes) return;
            }

            string[] steps = _updateMode
                ? new[]
                {
                    "アプリを終了しています",
                    "ファイルを" + verb + "しています",
                    "登録しています",
                    "完了"
                }
                : new[]
                {
                    "アプリを終了しています",
                    "ファイルを展開しています",
                    "ショートカットを作成しています",
                    "登録しています",
                    "完了"
                };

            _errorMessage = null;
            _busy = true;
            ShowPage(BuildProgressPage(verb + "中",
                "アプリを終了しています...", steps), 1);

            Thread thread = new Thread(delegate ()
            {
                try
                {
                    SetStep(0);
                    SetProgress(0.01, "アプリを終了しています...");
                    SetDetail(IsAppRunning(dir)
                        ? "実行中の Tidespeed を閉じています"
                        : "実行中のアプリはありません");
                    CloseRunningApp(dir);

                    SetStep(1);
                    SetProgress(0.05, _updateMode
                        ? "ファイルを" + verb + "しています..."
                        : "ファイルを展開しています...");
                    ExtractPayload(dir);

                    int step = 2;
                    if (!_updateMode)
                    {
                        SetStep(step++);
                        SetProgress(0.92, "ショートカットを作成しています...");
                        SetDetail(desktop || startMenu
                            ? "デスクトップとスタートメニューに作成しています"
                            : "ショートカットは作成しません");
                        if (desktop) CreateShortcut(DesktopShortcutPath(), dir);
                        if (startMenu) CreateShortcut(StartMenuShortcutPath(), dir);
                    }

                    SetStep(step++);
                    SetProgress(0.96, "登録しています...");
                    SetDetail("アンインストーラーとバージョン情報を登録しています");
                    InstallUninstaller(dir);
                    RegisterUninstall(dir);

                    SetStep(steps.Length);
                    SetProgress(1.0, "完了しました");
                    SetDetail("Tidespeed " + Program.DisplayVersion);
                    Thread.Sleep(600);
                }
                catch (Exception ex)
                {
                    _errorMessage = ex.Message;
                }
                finally
                {
                    _busy = false;
                    if (!IsDisposed)
                    {
                        BeginInvoke(new Action(delegate
                        {
                            ShowPage(BuildDonePage(), 1);
                        }));
                    }
                }
            });
            thread.IsBackground = true;
            thread.Start();
        }

        private bool IsAppRunning(string dir)
        {
            string exe = Path.Combine(dir, Program.ExeName);
            foreach (Process process in Process.GetProcessesByName("tidespeed"))
            {
                try
                {
                    string path = process.MainModule.FileName;
                    if (string.Equals(path, exe, StringComparison.OrdinalIgnoreCase))
                        return true;
                }
                catch { }
                finally { process.Dispose(); }
            }
            return false;
        }

        private void CloseRunningApp(string dir)
        {
            string exe = Path.Combine(dir, Program.ExeName);
            foreach (Process process in Process.GetProcessesByName("tidespeed"))
            {
                try
                {
                    string path = null;
                    try { path = process.MainModule.FileName; } catch { }
                    if (path != null &&
                        string.Equals(path, exe, StringComparison.OrdinalIgnoreCase))
                    {
                        SetProgress(0.02, "実行中の Tidespeed を閉じています...");
                        process.CloseMainWindow();
                        if (!process.WaitForExit(5000))
                        {
                            process.Kill();
                            process.WaitForExit(5000);
                        }
                    }
                }
                catch { }
                finally { process.Dispose(); }
            }
        }

        private void ExtractPayload(string dir)
        {
            Assembly assembly = Assembly.GetExecutingAssembly();
            using (Stream stream = assembly.GetManifestResourceStream("payload.zip"))
            {
                if (stream == null)
                    throw new InvalidOperationException(
                        "インストーラーにペイロードが含まれていません。");
                using (ZipArchive archive = new ZipArchive(stream, ZipArchiveMode.Read))
                {
                    long total = 0;
                    int fileCount = 0;
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        total += entry.Length;
                        if (!entry.FullName.EndsWith("/") &&
                            !entry.FullName.EndsWith("\\"))
                            fileCount++;
                    }

                    Directory.CreateDirectory(dir);
                    string root = Path.GetFullPath(dir).TrimEnd(
                        Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar)
                        + Path.DirectorySeparatorChar;

                    long done = 0;
                    int fileIndex = 0;
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        string target = Path.GetFullPath(Path.Combine(dir, entry.FullName));
                        // Zip-slip guard: never write outside the install dir.
                        if (!target.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                            continue;

                        if (entry.FullName.EndsWith("/") || entry.FullName.EndsWith("\\"))
                        {
                            Directory.CreateDirectory(target);
                            continue;
                        }

                        Directory.CreateDirectory(Path.GetDirectoryName(target));
                        fileIndex++;
                        SetProgress(total > 0 ? 0.05 + 0.85 * done / (double)total : 0.5,
                            null);
                        SetDetail(TruncateMiddle(entry.FullName, 64) +
                            "  （" + fileIndex + " / " + fileCount + "）");
                        using (Stream input = entry.Open())
                        using (FileStream output = new FileStream(target, FileMode.Create,
                            FileAccess.Write, FileShare.None))
                        {
                            byte[] buffer = new byte[81920];
                            int read;
                            while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                            {
                                output.Write(buffer, 0, read);
                                done += read;
                                if (total > 0)
                                    SetProgress(0.05 + 0.85 * done / (double)total, null);
                            }
                        }
                        try
                        {
                            File.SetLastWriteTime(target, entry.LastWriteTime.LocalDateTime);
                        }
                        catch { }
                    }
                }
            }
        }

        private static string DesktopShortcutPath()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                "Tidespeed.lnk");
        }

        private static string StartMenuShortcutPath()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.Programs),
                "Tidespeed.lnk");
        }

        private static void CreateShortcut(string shortcutPath, string installDir)
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) return;
            dynamic shell = Activator.CreateInstance(shellType);
            try
            {
                dynamic shortcut = shell.CreateShortcut(shortcutPath);
                shortcut.TargetPath = Path.Combine(installDir, Program.ExeName);
                shortcut.WorkingDirectory = installDir;
                shortcut.Description = "Tidespeed";
                shortcut.IconLocation = Path.Combine(installDir, Program.ExeName) + ",0";
                shortcut.Save();
            }
            finally
            {
                Marshal.FinalReleaseComObject(shell);
            }
        }

        private void InstallUninstaller(string dir)
        {
            string target = Path.Combine(dir, "uninstall.exe");
            string self = Application.ExecutablePath;
            if (!string.Equals(Path.GetFullPath(self), Path.GetFullPath(target),
                    StringComparison.OrdinalIgnoreCase))
            {
                File.Copy(self, target, true);
            }
        }

        private void RegisterUninstall(string dir)
        {
            long sizeKb = 0;
            try
            {
                foreach (string file in Directory.GetFiles(dir, "*", SearchOption.AllDirectories))
                {
                    try { sizeKb += new FileInfo(file).Length / 1024; } catch { }
                }
            }
            catch { }

            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(Program.UninstallKeyPath))
            {
                key.SetValue("DisplayName", "Tidespeed");
                key.SetValue("DisplayVersion", Program.DisplayVersion);
                key.SetValue("Publisher", Program.Publisher);
                key.SetValue("InstallLocation", dir);
                key.SetValue("DisplayIcon", Path.Combine(dir, Program.ExeName));
                key.SetValue("UninstallString",
                    "\"" + Path.Combine(dir, "uninstall.exe") + "\" /uninstall");
                key.SetValue("QuietUninstallString",
                    "\"" + Path.Combine(dir, "uninstall.exe") + "\" /uninstall");
                key.SetValue("EstimatedSize", (int)Math.Min(sizeKb, int.MaxValue),
                    RegistryValueKind.DWord);
                key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
        }

        // -------------------------------------------------- uninstall flow

        private string UninstallDir()
        {
            string exeDir = Path.GetDirectoryName(Application.ExecutablePath);
            // Only trust the exe folder when it really looks like an install.
            if (File.Exists(Path.Combine(exeDir, Program.ExeName)))
                return exeDir;
            string registered = ExistingInstallDir();
            return registered != null ? registered : exeDir;
        }

        private Panel BuildUninstallConfirmPage()
        {
            Panel page = NewPage();
            string dir = UninstallDir();
            Heading(page, "アンインストールしますか？", 6);
            Body(page,
                "Tidespeed をこのPCから削除します。\n" +
                "インストール先: " + dir + "\n\n" +
                "アプリ本体とショートカットが削除されます。ダウンロードしたファイルは残ります。",
                4, 44, 680);

            FluentButton cancel = Button(page, "キャンセル", false,
                PageWidth - 272, PageHeight - 48, delegate { Close(); });
            FluentButton uninstall = new FluentButton(_theme, "アンインストール", false);
            uninstall.Danger = true;
            uninstall.Width = 160;
            uninstall.Location = new Point(PageWidth - 164, PageHeight - 48);
            uninstall.Click += delegate { StartUninstall(dir); };
            page.Controls.Add(uninstall);
            cancel.Focus();
            return page;
        }

        private Panel BuildUninstallDonePage()
        {
            Panel page = NewPage();
            Heading(page,
                _errorMessage == null ? "アンインストールが完了しました" : "アンインストールに失敗しました", 6);
            Body(page,
                _errorMessage == null
                    ? "Tidespeed を削除しました。ご利用ありがとうございました。"
                    : _errorMessage,
                4, 44, 680);
            Button(page, "完了", true, PageWidth - 132, PageHeight - 48,
                delegate { Close(); });
            return page;
        }

        private void StartUninstall(string dir)
        {
            if (IsAppRunning(dir))
            {
                DialogResult result = MessageBox.Show(this,
                    "Tidespeed が実行中です。アンインストールのため閉じます。\n続行しますか？",
                    "確認", MessageBoxButtons.YesNo, MessageBoxIcon.Question);
                if (result != DialogResult.Yes) return;
            }

            _errorMessage = null;
            _busy = true;
            string[] steps = new[]
            {
                "アプリを終了しています",
                "ファイルを削除しています",
                "ショートカットを削除しています",
                "登録を削除しています",
                "完了"
            };
            ShowPage(BuildProgressPage("アンインストール中",
                "アプリを終了しています...", steps), 1);

            Thread thread = new Thread(delegate ()
            {
                try
                {
                    SetStep(0);
                    SetProgress(0.05, "アプリを終了しています...");
                    SetDetail(IsAppRunning(dir)
                        ? "実行中の Tidespeed を閉じています"
                        : "実行中のアプリはありません");
                    CloseRunningApp(dir);
                    SetStep(1);
                    SetProgress(0.2, "ファイルを削除しています...");
                    DeleteInstallFiles(dir);
                    SetStep(2);
                    SetProgress(0.7, "ショートカットを削除しています...");
                    SetDetail("デスクトップとスタートメニューから削除しています");
                    TryDeleteFile(DesktopShortcutPath());
                    TryDeleteFile(StartMenuShortcutPath());
                    SetStep(3);
                    SetProgress(0.85, "登録を削除しています...");
                    SetDetail("「設定 → アプリ」の一覧から削除しています");
                    try
                    {
                        Registry.CurrentUser.DeleteSubKeyTree(Program.UninstallKeyPath, false);
                    }
                    catch { }
                    SetStep(steps.Length);
                    SetProgress(1.0, "完了しました");
                    SetDetail("");
                    ScheduleSelfDelete(dir);
                    Thread.Sleep(450);
                }
                catch (Exception ex)
                {
                    _errorMessage = ex.Message;
                }
                finally
                {
                    _busy = false;
                    if (!IsDisposed)
                    {
                        BeginInvoke(new Action(delegate
                        {
                            ShowPage(BuildUninstallDonePage(), 1);
                        }));
                    }
                }
            });
            thread.IsBackground = true;
            thread.Start();
        }

        private void DeleteInstallFiles(string dir)
        {
            if (!Directory.Exists(dir)) return;
            string self = Path.GetFullPath(Application.ExecutablePath);
            string[] files = Directory.GetFiles(dir, "*", SearchOption.AllDirectories);
            int done = 0;
            foreach (string file in files)
            {
                if (string.Equals(Path.GetFullPath(file), self,
                        StringComparison.OrdinalIgnoreCase))
                    continue; // removed later by the delayed cmd
                TryDeleteFile(file);
                done++;
                SetDetail(TruncateMiddle(Path.GetFileName(file), 64) +
                    "  （" + done + " / " + files.Length + "）");
                if (files.Length > 0)
                    SetProgress(0.2 + 0.45 * done / (double)files.Length, null);
            }
            // Remove now-empty subdirectories (deepest first).
            string[] dirs = Directory.GetDirectories(dir, "*", SearchOption.AllDirectories);
            Array.Sort(dirs, delegate (string a, string b) { return b.Length.CompareTo(a.Length); });
            foreach (string sub in dirs)
            {
                try { Directory.Delete(sub, false); } catch { }
            }
        }

        private static void TryDeleteFile(string path)
        {
            try
            {
                if (File.Exists(path))
                {
                    File.SetAttributes(path, FileAttributes.Normal);
                    File.Delete(path);
                }
            }
            catch { }
        }

        private void ScheduleSelfDelete(string dir)
        {
            // The running uninstall.exe cannot delete itself; hand the last
            // step to a delayed cmd that runs after this process exits.
            try
            {
                string self = Application.ExecutablePath;
                string command =
                    "/c timeout /t 2 /nobreak >nul & del /f /q \"" + self +
                    "\" & rmdir \"" + dir + "\" 2>nul";
                ProcessStartInfo info = new ProcessStartInfo();
                info.FileName = "cmd.exe";
                info.Arguments = command;
                info.CreateNoWindow = true;
                info.UseShellExecute = false;
                info.WindowStyle = ProcessWindowStyle.Hidden;
                Process.Start(info);
            }
            catch { }
        }
    }
}
