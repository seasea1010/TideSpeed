// Tidespeed installer / uninstaller.
// Single-file C# WPF app targeting .NET Framework 4.8 (in-box on Windows
// 10/11, so no extra runtime) with a Windows 11 Fluent look: Mica system
// backdrop, WinUI-style controls drawn in WPF, Segoe UI Variable type
// ramp, light/dark following the system. The payload (the app's Release
// folder) is embedded as a zip resource named "payload.zip".
//
// Build (see .github/workflows/build.yml):
//   csc.exe /target:winexe /platform:anycpu /optimize+
//     /resource:payload.zip,payload.zip /resource:LICENSE,license.txt
//     /win32icon:..\ui\flutter\assets\icon\icon.ico
//     /reference:...System.dll /reference:...System.Core.dll
//     /reference:...Microsoft.CSharp.dll /reference:...System.Drawing.dll
//     /reference:...WPF\WindowsBase.dll
//     /reference:...WPF\PresentationCore.dll
//     /reference:...WPF\PresentationFramework.dll
//     /reference:...System.Xaml.dll
//     /reference:...System.IO.Compression.dll
//     /reference:...System.IO.Compression.FileSystem.dll
//     Program.cs
//
// Run with /uninstall to act as the uninstaller (a copy of this exe is
// placed in the install folder as uninstall.exe).

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using System.Windows.Threading;
// System.IO.Path and System.Windows.Shapes.Path collide; alias both.
using IoPath = System.IO.Path;
using ShapesPath = System.Windows.Shapes.Path;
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

        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr value);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        private static void EnableDpiAwareness()
        {
            try
            {
                // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 == -4
                if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return;
            }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
            try { SetProcessDPIAware(); }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
        }

        [STAThread]
        private static int Main(string[] args)
        {
            EnableDpiAwareness();
            bool uninstall = false;
            foreach (string arg in args)
            {
                if (string.Equals(arg, "/uninstall", StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(arg, "-uninstall", StringComparison.OrdinalIgnoreCase))
                {
                    uninstall = true;
                }
            }

            Application app = new Application();
            app.Run(new InstallerWindow(uninstall));
            return 0;
        }
    }

    // ---------------------------------------------------------------- theme

    internal sealed class Theme
    {
        public bool Dark;
        public SolidColorBrush Background;
        public SolidColorBrush Card;
        public SolidColorBrush CardBorder;
        public SolidColorBrush Text;
        public SolidColorBrush Muted;
        public SolidColorBrush InputBackground;
        public SolidColorBrush TrackBackground;
        public SolidColorBrush AccentText;
        public SolidColorBrush SecondaryFill;
        public SolidColorBrush SecondaryHover;
        public SolidColorBrush SecondaryPressed;
        public SolidColorBrush AccentFill;
        public SolidColorBrush AccentHover;
        public SolidColorBrush AccentPressed;

        public static readonly Color Navy = Color.FromRgb(0x0E, 0x3D, 0x52);
        public static readonly Color Cyan = Color.FromRgb(0x2E, 0xC5, 0xD3);
        public static readonly Color CyanDark = Color.FromRgb(0x14, 0x6B, 0x7D);

        private static SolidColorBrush Brush(byte r, byte g, byte b)
        {
            SolidColorBrush brush = new SolidColorBrush(Color.FromRgb(r, g, b));
            brush.Freeze();
            return brush;
        }

        private static SolidColorBrush Brush(Color color)
        {
            SolidColorBrush brush = new SolidColorBrush(color);
            brush.Freeze();
            return brush;
        }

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
            // Windows 11 / WinUI surface colors.
            if (dark)
            {
                t.Background = Brush(0x20, 0x20, 0x20);
                t.Card = Brush(0x2B, 0x2B, 0x2B);
                t.CardBorder = Brush(0x3D, 0x3D, 0x3D);
                t.Text = Brush(0xFF, 0xFF, 0xFF);
                t.Muted = Brush(0xC8, 0xC8, 0xC8);
                t.AccentText = Brush(Cyan);
                t.SecondaryFill = Brush(0x2D, 0x2D, 0x2D);
                t.SecondaryHover = Brush(0x3A, 0x3A, 0x3A);
                t.SecondaryPressed = Brush(0x32, 0x32, 0x32);
                t.InputBackground = Brush(0x1C, 0x1C, 0x1C);
                t.TrackBackground = Brush(0x38, 0x38, 0x38);
            }
            else
            {
                t.Background = Brush(0xF3, 0xF3, 0xF3);
                t.Card = Brush(0xFB, 0xFB, 0xFB);
                t.CardBorder = Brush(0xE5, 0xE5, 0xE5);
                t.Text = Brush(0x1A, 0x1A, 0x1A);
                t.Muted = Brush(0x5D, 0x5D, 0x5D);
                t.AccentText = Brush(CyanDark);
                t.SecondaryFill = Brush(0xFD, 0xFD, 0xFD);
                t.SecondaryHover = Brush(0xF5, 0xF5, 0xF5);
                t.SecondaryPressed = Brush(0xF0, 0xF0, 0xF0);
                t.InputBackground = Brush(0xFF, 0xFF, 0xFF);
                t.TrackBackground = Brush(0xE6, 0xE6, 0xE6);
            }
            // Brand accent, deepened so white text stays readable and the
            // button does not glow against the window.
            t.AccentFill = Brush(0x0E, 0x7A, 0x8A);
            t.AccentHover = Brush(0x12, 0x8D, 0x9E);
            t.AccentPressed = Brush(0x0A, 0x5F, 0x6E);
            return t;
        }
    }

    internal static class Ui
    {
        public static readonly FontFamily FontFamily = new FontFamily(
            "Segoe UI Variable Text, Yu Gothic UI, Segoe UI, Meiryo");

        // WinUI type ramp (px): Caption 12, Body 14, BodyStrong 14,
        // Subtitle 20, Title 28. WPF units are 1/96 inch, same scale.
        public static TextBlock Text(string text, double size, bool semibold,
            Brush foreground)
        {
            TextBlock block = new TextBlock();
            block.Text = text;
            block.FontFamily = FontFamily;
            block.FontSize = size;
            block.FontWeight = semibold ? FontWeights.SemiBold : FontWeights.Normal;
            block.Foreground = foreground;
            block.TextWrapping = TextWrapping.Wrap;
            TextOptions.SetTextFormattingMode(block, TextFormattingMode.Display);
            return block;
        }
    }

    // ------------------------------------------------------------- controls

    internal sealed class FluentButton : Border
    {
        private readonly Theme _theme;
        private readonly TextBlock _label;
        private bool _hover;
        private bool _pressed;
        public bool Primary;
        public bool Danger;
        public event EventHandler Click;

        public FluentButton(Theme theme, string text, bool primary)
        {
            _theme = theme;
            Primary = primary;
            Height = 36;
            MinWidth = 120;
            CornerRadius = new CornerRadius(8);
            BorderThickness = new Thickness(1);
            Cursor = Cursors.Hand;
            Focusable = true;
            FocusVisualStyle = null;
            _label = Ui.Text(text, 14, primary, theme.Text);
            _label.HorizontalAlignment = HorizontalAlignment.Center;
            _label.VerticalAlignment = VerticalAlignment.Center;
            _label.Margin = new Thickness(16, 0, 16, 1);
            Child = _label;
            MouseEnter += delegate { _hover = true; Update(); };
            MouseLeave += delegate { _hover = false; _pressed = false; Update(); };
            MouseLeftButtonDown += delegate(object sender, MouseButtonEventArgs e)
            {
                _pressed = true;
                Focus();
                CaptureMouse();
                Update();
            };
            MouseLeftButtonUp += delegate(object sender, MouseButtonEventArgs e)
            {
                bool wasPressed = _pressed;
                _pressed = false;
                ReleaseMouseCapture();
                Update();
                if (wasPressed && IsMouseOver && IsEnabled) RaiseClick();
            };
            GotKeyboardFocus += delegate { Update(); };
            LostKeyboardFocus += delegate { Update(); };
            KeyDown += delegate(object sender, KeyEventArgs e)
            {
                if ((e.Key == Key.Enter || e.Key == Key.Space) && IsEnabled)
                {
                    RaiseClick();
                    e.Handled = true;
                }
            };
            IsEnabledChanged += delegate { Update(); };
            Update();
        }

        private void RaiseClick()
        {
            EventHandler handler = Click;
            if (handler != null) handler(this, EventArgs.Empty);
        }

        private void Update()
        {
            if (!IsEnabled)
            {
                Background = _theme.TrackBackground;
                BorderBrush = _theme.CardBorder;
                _label.Foreground = _theme.Muted;
                Opacity = 0.7;
                return;
            }
            Opacity = 1.0;
            if (Primary)
            {
                Background = _pressed ? _theme.AccentPressed
                    : (_hover ? _theme.AccentHover : _theme.AccentFill);
                BorderBrush = _theme.AccentPressed;
                _label.Foreground = Brushes.White;
            }
            else if (Danger)
            {
                Background = new SolidColorBrush(_pressed
                    ? Color.FromRgb(0xB0, 0x2A, 0x2A)
                    : (_hover ? Color.FromRgb(0xD6, 0x3A, 0x3A)
                              : Color.FromRgb(0xC4, 0x33, 0x33)));
                BorderBrush = Background;
                _label.Foreground = Brushes.White;
            }
            else
            {
                Background = _pressed ? _theme.SecondaryPressed
                    : (_hover ? _theme.SecondaryHover : _theme.SecondaryFill);
                BorderBrush = _theme.CardBorder;
                _label.Foreground = _theme.Text;
            }
            if (IsKeyboardFocused)
            {
                BorderBrush = _theme.AccentText;
                BorderThickness = new Thickness(2);
            }
            else
            {
                BorderThickness = new Thickness(1);
            }
        }
    }

    internal sealed class FluentCheckBox : StackPanel
    {
        private readonly Theme _theme;
        private readonly Border _box;
        private readonly ShapesPath _check;
        private bool _checked;
        public event EventHandler CheckedChanged;

        public FluentCheckBox(Theme theme, string text, bool initial)
        {
            _theme = theme;
            _checked = initial;
            Orientation = Orientation.Horizontal;
            Cursor = Cursors.Hand;
            Focusable = true;
            FocusVisualStyle = null;
            Background = Brushes.Transparent;

            Grid boxGrid = new Grid();
            boxGrid.Width = 20;
            boxGrid.Height = 20;
            boxGrid.VerticalAlignment = VerticalAlignment.Center;
            _box = new Border();
            _box.CornerRadius = new CornerRadius(6);
            _box.BorderThickness = new Thickness(1);
            boxGrid.Children.Add(_box);
            _check = new ShapesPath();
            _check.Data = Geometry.Parse("M 4,10.5 L 8,14.5 L 16,5.5");
            _check.Stroke = Brushes.White;
            _check.StrokeThickness = 2.2;
            _check.StrokeStartLineCap = PenLineCap.Round;
            _check.StrokeEndLineCap = PenLineCap.Round;
            _check.StrokeLineJoin = PenLineJoin.Round;
            boxGrid.Children.Add(_check);
            Children.Add(boxGrid);

            TextBlock label = Ui.Text(text, 14, false, theme.Text);
            label.Margin = new Thickness(10, 0, 0, 1);
            label.VerticalAlignment = VerticalAlignment.Center;
            Children.Add(label);

            MouseLeftButtonUp += delegate { if (IsEnabled) Checked = !_checked; };
            KeyDown += delegate(object sender, KeyEventArgs e)
            {
                if (e.Key == Key.Space && IsEnabled)
                {
                    Checked = !_checked;
                    e.Handled = true;
                }
            };
            GotKeyboardFocus += delegate { Update(); };
            LostKeyboardFocus += delegate { Update(); };
            IsEnabledChanged += delegate { Update(); };
            Update();
        }

        public bool Checked
        {
            get { return _checked; }
            set
            {
                if (_checked == value) return;
                _checked = value;
                Update();
                EventHandler handler = CheckedChanged;
                if (handler != null) handler(this, EventArgs.Empty);
            }
        }

        private void Update()
        {
            if (_checked && IsEnabled)
            {
                _box.Background = _theme.AccentFill;
                _box.BorderBrush = _theme.AccentPressed;
            }
            else
            {
                _box.Background = _theme.InputBackground;
                _box.BorderBrush = _theme.Muted;
            }
            if (IsKeyboardFocused && IsEnabled)
            {
                _box.BorderBrush = _theme.AccentText;
                _box.BorderThickness = new Thickness(2);
            }
            else
            {
                _box.BorderThickness = new Thickness(1);
            }
            _check.Visibility = _checked ? Visibility.Visible : Visibility.Hidden;
            Opacity = IsEnabled ? 1.0 : 0.6;
        }
    }

    internal sealed class FluentTextBox : Border
    {
        private readonly Theme _theme;
        private readonly TextBox _inner;

        public FluentTextBox(Theme theme)
        {
            _theme = theme;
            CornerRadius = new CornerRadius(6);
            BorderThickness = new Thickness(1);
            BorderBrush = theme.CardBorder;
            Background = theme.InputBackground;
            Padding = new Thickness(10, 5, 10, 5);
            _inner = new TextBox();
            _inner.BorderThickness = new Thickness(0);
            _inner.Background = Brushes.Transparent;
            _inner.Foreground = theme.Text;
            _inner.CaretBrush = theme.Text;
            _inner.FontFamily = Ui.FontFamily;
            _inner.FontSize = 14;
            _inner.VerticalContentAlignment = VerticalAlignment.Center;
            _inner.GotKeyboardFocus += delegate { UpdateFocus(true); };
            _inner.LostKeyboardFocus += delegate { UpdateFocus(false); };
            Child = _inner;
        }

        private void UpdateFocus(bool focused)
        {
            // WinUI text box: accent border + thicker bottom edge on focus.
            BorderBrush = focused
                ? (Brush)new SolidColorBrush(Color.FromRgb(0x0E, 0x7A, 0x8A))
                : _theme.CardBorder;
            BorderThickness = focused
                ? new Thickness(1, 1, 1, 2) : new Thickness(1);
        }

        public string Text
        {
            get { return _inner.Text; }
            set { _inner.Text = value; }
        }

        public FontFamily TextFontFamily
        {
            set { _inner.FontFamily = value; }
        }

        public double TextFontSize
        {
            set { _inner.FontSize = value; }
        }

        public bool Multiline
        {
            set
            {
                _inner.AcceptsReturn = value;
                _inner.TextWrapping = value ? TextWrapping.NoWrap : TextWrapping.NoWrap;
                _inner.VerticalContentAlignment = value
                    ? VerticalAlignment.Top : VerticalAlignment.Center;
            }
        }

        public bool ReadOnly
        {
            set { _inner.IsReadOnly = value; }
        }

        public ScrollBarVisibility VerticalScrollBarVisibility
        {
            set { _inner.VerticalScrollBarVisibility = value; }
        }

        public int SelectionStart
        {
            set { _inner.SelectionStart = value; }
        }
    }

    internal sealed class FluentProgressBar : Grid
    {
        private readonly Border _fill;
        private readonly DispatcherTimer _timer;
        private double _target;
        private double _shown;
        private double _pulse;

        public FluentProgressBar(Theme theme)
        {
            Height = 6;
            Border track = new Border();
            track.CornerRadius = new CornerRadius(3);
            track.Background = theme.TrackBackground;
            Children.Add(track);
            _fill = new Border();
            _fill.CornerRadius = new CornerRadius(3);
            _fill.Background = new SolidColorBrush(
                Color.FromRgb(0x14, 0x9B, 0xAD));
            _fill.HorizontalAlignment = HorizontalAlignment.Left;
            _fill.Width = 0;
            Children.Add(_fill);
            _timer = new DispatcherTimer();
            _timer.Interval = TimeSpan.FromMilliseconds(16);
            _timer.Tick += OnTick;
            _timer.Start();
            Unloaded += delegate { _timer.Stop(); };
        }

        public void SetProgress(double value)
        {
            if (value < 0) value = 0;
            if (value > 1) value = 1;
            _target = value;
        }

        private void OnTick(object sender, EventArgs e)
        {
            double width = ActualWidth;
            if (width <= 0) return;
            double diff = _target - _shown;
            if (Math.Abs(diff) > 0.0005)
            {
                _shown += diff * 0.14;
                if (Math.Abs(_target - _shown) <= 0.0005) _shown = _target;
                _fill.Margin = new Thickness(0);
                _fill.Width = Math.Max(_shown > 0 ? 6 : 0, width * _shown);
            }
            else if (_target <= 0.0)
            {
                // Waiting for the first byte: gentle sweep.
                _pulse += 0.012;
                if (_pulse > 1.4) _pulse = -0.4;
                double sweep = width * 0.28;
                double x = _pulse * width;
                double left = Math.Max(0, x);
                double right = Math.Min(width, x + sweep);
                _fill.Margin = new Thickness(left, 0, 0, 0);
                _fill.Width = Math.Max(0, right - left);
            }
        }
    }

    // --------------------------------------------------------------- window

    internal sealed class InstallerWindow : Window
    {
        private readonly Theme _theme;
        private readonly bool _uninstallMode;
        private Grid _pageHost;
        private StackPanel _footerButtons;
        private FrameworkElement _currentPage;
        private bool _busy;

        private string _installDir;
        private bool _updateMode;
        private bool _sameVersion;
        private string _existingVersion;
        private FluentTextBox _dirBox;
        private FluentCheckBox _desktopCheck;
        private FluentCheckBox _startMenuCheck;
        private FluentCheckBox _launchCheck;
        private FluentProgressBar _progress;
        private TextBlock _progressLabel;
        private TextBlock _progressDetail;
        private TextBlock _progressPercent;
        private string _errorMessage;

        public InstallerWindow(bool uninstallMode)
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
                    _sameVersion = VersionsEqual(
                        _existingVersion, Program.DisplayVersion);
                }
            }

            Title = uninstallMode ? "Tidespeed アンインストール"
                : (_updateMode ? "Tidespeed を更新" : "Tidespeed セットアップ");
            Width = 640;
            Height = 452;
            ResizeMode = ResizeMode.NoResize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            FontFamily = Ui.FontFamily;
            FontSize = 14;
            Foreground = _theme.Text;
            Background = _theme.Background;
            TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
            try
            {
                using (System.Drawing.Icon icon =
                    System.Drawing.Icon.ExtractAssociatedIcon(
                        System.Reflection.Assembly.GetExecutingAssembly().Location))
                {
                    if (icon != null)
                        Icon = Imaging.CreateBitmapSourceFromHIcon(
                            icon.Handle, Int32Rect.Empty,
                            System.Windows.Media.Imaging.BitmapSizeOptions
                                .FromEmptyOptions());
                }
            }
            catch { }

            Resources.Add(typeof(System.Windows.Controls.Primitives.ScrollBar),
                ScrollBarStyle());

            Content = BuildChrome();
            SourceInitialized += delegate { ApplyFluentChrome(); };
            Closing += OnClosing;
            ShowPage(uninstallMode
                ? BuildUninstallConfirmPage() : BuildWelcomePage(), 0);
        }

        // Slim WinUI-like scrollbar so the license text does not get a
        // bright white classic scrollbar in dark mode.
        private Style ScrollBarStyle()
        {
            Style style = new Style(
                typeof(System.Windows.Controls.Primitives.ScrollBar));
            FrameworkElementFactory trackFactory =
                new FrameworkElementFactory(
                    typeof(System.Windows.Controls.Primitives.Track));
            trackFactory.Name = "PART_Track";
            trackFactory.SetValue(
                System.Windows.Controls.Primitives.Track.IsDirectionReversedProperty,
                true);
            FrameworkElementFactory thumbFactory =
                new FrameworkElementFactory(
                    typeof(System.Windows.Controls.Primitives.Thumb));
            FrameworkElementFactory thumbBorder =
                new FrameworkElementFactory(typeof(Border));
            thumbBorder.SetValue(Border.CornerRadiusProperty, new CornerRadius(3));
            thumbBorder.SetValue(Border.BackgroundProperty, _theme.Muted);
            thumbBorder.SetValue(Border.MarginProperty, new Thickness(2, 0, 2, 0));
            ControlTemplate thumbControlTemplate = new ControlTemplate(
                typeof(System.Windows.Controls.Primitives.Thumb));
            thumbControlTemplate.VisualTree = thumbBorder;
            thumbFactory.SetValue(
                System.Windows.Controls.Primitives.Thumb.TemplateProperty,
                thumbControlTemplate);
            trackFactory.AppendChild(thumbFactory);

            FrameworkElementFactory grid = new FrameworkElementFactory(typeof(Grid));
            FrameworkElementFactory background =
                new FrameworkElementFactory(typeof(Border));
            background.SetValue(Border.BackgroundProperty,
                _theme.InputBackground);
            grid.AppendChild(background);
            grid.AppendChild(trackFactory);

            ControlTemplate template = new ControlTemplate(
                typeof(System.Windows.Controls.Primitives.ScrollBar));
            template.VisualTree = grid;
            style.Setters.Add(new Setter(
                System.Windows.Controls.Primitives.ScrollBar.TemplateProperty,
                template));
            style.Setters.Add(new Setter(FrameworkElement.WidthProperty, 12.0));
            return style;
        }

        // ---------------------------------------------------- DWM / Mica

        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(
            IntPtr hWnd, int attribute, ref int value, int size);

        [StructLayout(LayoutKind.Sequential)]
        private struct Margins
        {
            public int Left;
            public int Right;
            public int Top;
            public int Bottom;
        }

        [DllImport("dwmapi.dll")]
        private static extern int DwmExtendFrameIntoClientArea(
            IntPtr hWnd, ref Margins margins);

        private void ApplyFluentChrome()
        {
            try
            {
                IntPtr hwnd = new WindowInteropHelper(this).Handle;
                int dark = _theme.Dark ? 1 : 0;
                DwmSetWindowAttribute(hwnd, 20, ref dark, sizeof(int));
                int round = 2; // DWMWCP_ROUND
                DwmSetWindowAttribute(hwnd, 33, ref round, sizeof(int));

                bool windows11 = Environment.OSVersion.Version.Build >= 22000;
                if (windows11)
                {
                    int mica = 2; // DWMSBT_MAINWINDOW
                    int result = DwmSetWindowAttribute(
                        hwnd, 38, ref mica, sizeof(int));
                    if (result == 0)
                    {
                        Margins margins = new Margins();
                        margins.Left = -1;
                        margins.Right = -1;
                        margins.Top = -1;
                        margins.Bottom = -1;
                        if (DwmExtendFrameIntoClientArea(hwnd, ref margins) == 0)
                        {
                            HwndSource source = HwndSource.FromHwnd(hwnd);
                            if (source != null && source.CompositionTarget != null)
                                source.CompositionTarget.BackgroundColor =
                                    Colors.Transparent;
                            // Translucent tint over Mica for readability.
                            Color tint = _theme.Background.Color;
                            tint.A = 0xB8;
                            Background = new SolidColorBrush(tint);
                        }
                    }
                }
            }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
        }

        // ---------------------------------------------------------- chrome

        private UIElement BuildChrome()
        {
            DockPanel root = new DockPanel();
            root.LastChildFill = true;

            Grid header = new Grid();
            header.Height = 76;
            header.Margin = new Thickness(24, 0, 24, 0);
            DockPanel.SetDock(header, Dock.Top);
            header.Children.Add(AppMark());

            StackPanel titles = new StackPanel();
            titles.Margin = new Thickness(58, 13, 0, 0);
            TextBlock title = Ui.Text(
                _uninstallMode ? "Tidespeed アンインストール"
                    : (_updateMode ? "Tidespeed の更新" : "Tidespeed セットアップ"),
                20, true, _theme.Text);
            titles.Children.Add(title);
            string subtitleText = _uninstallMode
                ? "バージョン " + Program.DisplayVersion
                : (_updateMode
                    ? (_sameVersion
                        ? "バージョン " + Program.DisplayVersion + "（最新版）"
                        : "バージョン " + ExistingVersionLabel() + "  \u2192  " +
                          Program.DisplayVersion)
                    : "高速で、シンプルなダウンロードマネージャー。  バージョン " +
                      Program.DisplayVersion);
            TextBlock subtitle = Ui.Text(subtitleText, 13, false, _theme.Muted);
            subtitle.Margin = new Thickness(1, 2, 0, 0);
            titles.Children.Add(subtitle);
            header.Children.Add(titles);
            root.Children.Add(header);

            Border footerBorder = new Border();
            footerBorder.BorderBrush = _theme.CardBorder;
            footerBorder.BorderThickness = new Thickness(0, 1, 0, 0);
            footerBorder.Height = 60;
            DockPanel.SetDock(footerBorder, Dock.Bottom);
            _footerButtons = new StackPanel();
            _footerButtons.Orientation = Orientation.Horizontal;
            _footerButtons.HorizontalAlignment = HorizontalAlignment.Right;
            _footerButtons.VerticalAlignment = VerticalAlignment.Center;
            _footerButtons.Margin = new Thickness(24, 0, 24, 0);
            footerBorder.Child = _footerButtons;
            root.Children.Add(footerBorder);

            _pageHost = new Grid();
            _pageHost.Margin = new Thickness(24, 8, 24, 8);
            root.Children.Add(_pageHost);
            return root;
        }

        private UIElement AppMark()
        {
            Grid mark = new Grid();
            mark.Width = 44;
            mark.Height = 44;
            mark.HorizontalAlignment = HorizontalAlignment.Left;
            mark.VerticalAlignment = VerticalAlignment.Center;

            Border body = new Border();
            body.CornerRadius = new CornerRadius(11);
            body.Background = new SolidColorBrush(Theme.Navy);
            body.BorderThickness = new Thickness(1);
            body.BorderBrush = new SolidColorBrush(_theme.Dark
                ? Color.FromRgb(0x3D, 0x63, 0x7A)
                : Color.FromRgb(0xC9, 0xD6, 0xDD));
            mark.Children.Add(body);

            Canvas canvas = new Canvas();
            canvas.Clip = new RectangleGeometry(
                new Rect(0, 0, 44, 44), 11, 11);
            canvas.Children.Add(Wave(27, Theme.CyanDark));
            canvas.Children.Add(Wave(34, Theme.Cyan));
            Polyline arrow = new Polyline();
            arrow.Points = new PointCollection(new[]
            {
                new Point(22, 9), new Point(22, 25),
                new Point(14, 17), new Point(22, 27), new Point(30, 17)
            });
            arrow.Stroke = Brushes.White;
            arrow.StrokeThickness = 4.5;
            arrow.StrokeStartLineCap = PenLineCap.Round;
            arrow.StrokeEndLineCap = PenLineCap.Round;
            arrow.StrokeLineJoin = PenLineJoin.Round;
            canvas.Children.Add(arrow);
            mark.Children.Add(canvas);
            return mark;
        }

        private static ShapesPath Wave(double baseY, Color color)
        {
            PathGeometry geometry = new PathGeometry();
            PathFigure figure = new PathFigure();
            figure.StartPoint = new Point(-4, baseY);
            for (double x = -4; x <= 48; x += 4)
            {
                double phase = x / 44.0 * Math.PI * 2.0;
                figure.Segments.Add(new LineSegment(
                    new Point(x, baseY + Math.Sin(phase) * 3), true));
            }
            geometry.Figures.Add(figure);
            ShapesPath path = new ShapesPath();
            path.Data = geometry;
            path.Stroke = new SolidColorBrush(color);
            path.StrokeThickness = 4;
            path.StrokeStartLineCap = PenLineCap.Round;
            path.StrokeEndLineCap = PenLineCap.Round;
            return path;
        }

        // ------------------------------------------------------ page utils

        private StackPanel NewPage()
        {
            StackPanel page = new StackPanel();
            page.Tag = new List<FluentButton>();
            return page;
        }

        private TextBlock Heading(StackPanel page, string text)
        {
            TextBlock heading = Ui.Text(text, 20, true, _theme.Text);
            heading.Margin = new Thickness(0, 2, 0, 10);
            page.Children.Add(heading);
            return heading;
        }

        private TextBlock Body(StackPanel page, string text)
        {
            TextBlock body = Ui.Text(text, 14, false, _theme.Muted);
            body.LineHeight = 21;
            page.Children.Add(body);
            return body;
        }

        private FluentButton Button(StackPanel page, string text, bool primary,
            EventHandler onClick)
        {
            FluentButton button = new FluentButton(_theme, text, primary);
            button.Click += onClick;
            button.Margin = new Thickness(10, 0, 0, 0);
            ((List<FluentButton>)page.Tag).Add(button);
            return button;
        }

        private void ShowPage(StackPanel page, int direction)
        {
            _footerButtons.Children.Clear();
            foreach (FluentButton button in (List<FluentButton>)page.Tag)
                _footerButtons.Children.Add(button);

            FrameworkElement old = _currentPage;
            _currentPage = page;
            _pageHost.Children.Add(page);
            if (direction != 0 && old != null)
            {
                TranslateTransform transform = new TranslateTransform(
                    direction * 16, 0);
                page.RenderTransform = transform;
                page.Opacity = 0;
                DoubleAnimation slide = new DoubleAnimation(
                    direction * 16, 0, TimeSpan.FromMilliseconds(180));
                slide.EasingFunction = new CubicEase
                {
                    EasingMode = EasingMode.EaseOut
                };
                transform.BeginAnimation(
                    TranslateTransform.XProperty, slide);
                DoubleAnimation fade = new DoubleAnimation(
                    0, 1, TimeSpan.FromMilliseconds(180));
                page.BeginAnimation(OpacityProperty, fade);
                _pageHost.Children.Remove(old);
            }
            else if (old != null)
            {
                _pageHost.Children.Remove(old);
            }
            foreach (FluentButton button in (List<FluentButton>)page.Tag)
            {
                if (button.Primary && button.IsEnabled)
                {
                    button.Focus();
                    break;
                }
            }
        }

        private void OnClosing(object sender,
            System.ComponentModel.CancelEventArgs e)
        {
            if (_busy)
            {
                MessageBoxResult result = MessageBox.Show(this,
                    "処理の途中です。閉じると中途半端な状態になる可能性があります。\n本当に閉じますか？",
                    "確認", MessageBoxButton.YesNo, MessageBoxImage.Warning);
                if (result != MessageBoxResult.Yes) e.Cancel = true;
            }
        }

        // ---------------------------------------------------- install flow

        private StackPanel BuildWelcomePage()
        {
            StackPanel page = NewPage();

            if (_updateMode && _sameVersion)
            {
                Heading(page, "最新版がインストールされています");
                Body(page,
                    "Tidespeed " + Program.DisplayVersion +
                    " はすでにインストールされています。\n" +
                    "調子が悪いときは、同じバージョンを再インストールできます。\n" +
                    "設定とダウンロード履歴はそのまま残ります。");
                AddInfoCard(page, "現在のインストール", new[]
                {
                    "バージョン: " + ExistingVersionLabel(),
                    "インストール先: " + _installDir,
                    "ショートカットはそのまま使えます"
                });
                Button(page, "閉じる", false, delegate { Close(); });
                FluentButton reinstall = Button(page, "再インストール", true,
                    delegate { StartUpdate(); });
                reinstall.MinWidth = 160;
                return page;
            }

            if (_updateMode)
            {
                Heading(page, "Tidespeedを更新");
                Body(page,
                    "新しいバージョンへ更新します。インストール先やショートカットは\n" +
                    "今のままです。設定とダウンロード履歴もそのまま残ります。");
                AddInfoCard(page, "更新内容", new[]
                {
                    "バージョン: " + ExistingVersionLabel() + "  \u2192  " +
                        Program.DisplayVersion,
                    "インストール先: " + _installDir + "（変更なし）",
                    "ショートカットはそのまま使えます"
                });
                Button(page, "更新する", true, delegate { StartUpdate(); });
                Button(page, "キャンセル", false, delegate { Close(); });
                return page;
            }

            Heading(page, "ようこそ");
            Body(page,
                "Tidespeed をこのPCにインストールします。\n" +
                "日本語UI、同時ダウンロード強化、Chrome拡張連携つきです。");
            AddInfoCard(page, "インストール内容", new[]
            {
                "アプリ本体（現在のユーザーのみ、管理者権限不要）",
                "スタートメニューとデスクトップのショートカット（次の画面で選択）",
                "アンインストーラーは「設定 \u2192 アプリ」から実行できます"
            });
            Button(page, "次へ", true,
                delegate { ShowPage(BuildLicensePage(), 1); });
            Button(page, "キャンセル", false, delegate { Close(); });
            return page;
        }

        private void AddInfoCard(StackPanel page, string title, string[] lines)
        {
            Border card = new Border();
            card.CornerRadius = new CornerRadius(10);
            card.Background = _theme.Card;
            card.BorderBrush = _theme.CardBorder;
            card.BorderThickness = new Thickness(1);
            card.Padding = new Thickness(18, 14, 18, 14);
            card.Margin = new Thickness(0, 18, 0, 0);

            StackPanel stack = new StackPanel();
            TextBlock cardTitle = Ui.Text(title, 14, true, _theme.Text);
            cardTitle.Margin = new Thickness(0, 0, 0, 8);
            stack.Children.Add(cardTitle);
            foreach (string line in lines)
            {
                Grid row = new Grid();
                row.Margin = new Thickness(0, 2, 0, 2);
                row.ColumnDefinitions.Add(new ColumnDefinition
                {
                    Width = new GridLength(18)
                });
                row.ColumnDefinitions.Add(new ColumnDefinition
                {
                    Width = new GridLength(1, GridUnitType.Star)
                });
                TextBlock bullet = Ui.Text("\u2022", 14, true, _theme.AccentText);
                row.Children.Add(bullet);
                TextBlock text = Ui.Text(line, 14, false, _theme.Muted);
                text.LineHeight = 20;
                Grid.SetColumn(text, 1);
                row.Children.Add(text);
                stack.Children.Add(row);
            }
            card.Child = stack;
            page.Children.Add(card);
        }

        // License agreement (install only; updates skip it).
        private StackPanel BuildLicensePage()
        {
            StackPanel page = NewPage();
            Heading(page, "利用規約");
            Body(page,
                "Tidespeed は GNU General Public License v3.0（GPL-3.0）で提供されます。" +
                "内容を確認し、同意する場合のみ次へ進んでください。");

            FluentTextBox license = new FluentTextBox(_theme);
            license.Multiline = true;
            license.ReadOnly = true;
            license.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
            license.TextFontFamily = new FontFamily("Consolas, Yu Gothic UI");
            license.TextFontSize = 12.5;
            license.Height = 132;
            license.Margin = new Thickness(0, 14, 0, 0);
            license.Padding = new Thickness(12, 10, 6, 10);
            license.Text = LicenseText();
            license.SelectionStart = 0;
            page.Children.Add(license);

            // Consent starts unchecked; the user must opt in.
            FluentCheckBox agree = new FluentCheckBox(
                _theme, "利用規約に同意する", false);
            agree.Margin = new Thickness(0, 16, 0, 0);
            page.Children.Add(agree);

            Button(page, "戻る", false,
                delegate { ShowPage(BuildWelcomePage(), -1); });
            FluentButton next = Button(page, "次へ", true,
                delegate { ShowPage(BuildOptionsPage(), 1); });
            next.IsEnabled = false;
            Button(page, "キャンセル", false, delegate { Close(); });
            agree.CheckedChanged += delegate { next.IsEnabled = agree.Checked; };
            return page;
        }

        private static string LicenseText()
        {
            try
            {
                Assembly assembly = Assembly.GetExecutingAssembly();
                using (Stream stream =
                    assembly.GetManifestResourceStream("license.txt"))
                {
                    if (stream != null)
                    {
                        using (StreamReader reader = new StreamReader(stream))
                        {
                            string text = reader.ReadToEnd();
                            if (!string.IsNullOrEmpty(text))
                                return text.Replace("\r\n", "\n")
                                           .Replace("\n", "\r\n");
                        }
                    }
                }
            }
            catch { }
            return "GNU GENERAL PUBLIC LICENSE\r\nVersion 3, 29 June 2007\r\n\r\n" +
                "ライセンス本文を読み込めませんでした。全文は次のURLで確認できます:\r\n" +
                "https://www.gnu.org/licenses/gpl-3.0.txt";
        }

        private StackPanel BuildOptionsPage()
        {
            StackPanel page = NewPage();
            Heading(page, "インストール先とオプション");

            TextBlock dirLabel = Ui.Text(
                "インストール先フォルダー", 14, true, _theme.Text);
            dirLabel.Margin = new Thickness(0, 6, 0, 8);
            page.Children.Add(dirLabel);

            Grid dirRow = new Grid();
            dirRow.ColumnDefinitions.Add(new ColumnDefinition
            {
                Width = new GridLength(1, GridUnitType.Star)
            });
            dirRow.ColumnDefinitions.Add(new ColumnDefinition
            {
                Width = GridLength.Auto
            });
            _dirBox = new FluentTextBox(_theme);
            _dirBox.Text = _installDir;
            _dirBox.Height = 36;
            dirRow.Children.Add(_dirBox);

            FluentButton browse = new FluentButton(_theme, "参照...", false);
            browse.Margin = new Thickness(10, 0, 0, 0);
            browse.Click += delegate
            {
                string picked = PickFolder(_dirBox.Text);
                if (picked != null) _dirBox.Text = picked;
            };
            Grid.SetColumn(browse, 1);
            dirRow.Children.Add(browse);
            page.Children.Add(dirRow);

            _desktopCheck = new FluentCheckBox(
                _theme, "デスクトップにショートカットを作成する", true);
            _desktopCheck.Margin = new Thickness(0, 26, 0, 0);
            page.Children.Add(_desktopCheck);

            _startMenuCheck = new FluentCheckBox(
                _theme, "スタートメニューにショートカットを作成する", true);
            _startMenuCheck.Margin = new Thickness(0, 16, 0, 0);
            page.Children.Add(_startMenuCheck);

            Button(page, "戻る", false,
                delegate { ShowPage(BuildLicensePage(), -1); });
            Button(page, "インストール", true,
                delegate { StartInstall(); });
            Button(page, "キャンセル", false, delegate { Close(); });
            return page;
        }

        private string PickFolder(string initial)
        {
            // Folder picker via the common file dialog (no WinForms).
            OpenFileDialog dialog = new OpenFileDialog();
            dialog.Title = "インストール先フォルダーを選んでください";
            dialog.FileName = "フォルダーを選択";
            dialog.Filter = "フォルダー|*.none";
            dialog.ValidateNames = false;
            dialog.CheckFileExists = false;
            dialog.CheckPathExists = true;
            try
            {
                if (!string.IsNullOrEmpty(initial) && Directory.Exists(initial))
                    dialog.InitialDirectory = initial;
            }
            catch { }
            if (dialog.ShowDialog(this) == true)
            {
                string dir = IoPath.GetDirectoryName(dialog.FileName);
                if (!string.IsNullOrEmpty(dir)) return dir;
            }
            return null;
        }

        private StackPanel BuildProgressPage(string heading, string initialLabel)
        {
            StackPanel page = NewPage();
            Heading(page, heading);

            Grid labelRow = new Grid();
            labelRow.Margin = new Thickness(0, 14, 0, 0);
            labelRow.ColumnDefinitions.Add(new ColumnDefinition
            {
                Width = new GridLength(1, GridUnitType.Star)
            });
            labelRow.ColumnDefinitions.Add(new ColumnDefinition
            {
                Width = GridLength.Auto
            });
            _progressLabel = Ui.Text(initialLabel, 14, false, _theme.Text);
            _progressLabel.TextTrimming = TextTrimming.CharacterEllipsis;
            labelRow.Children.Add(_progressLabel);
            _progressPercent = Ui.Text("0%", 16, true, _theme.AccentText);
            Grid.SetColumn(_progressPercent, 1);
            labelRow.Children.Add(_progressPercent);
            page.Children.Add(labelRow);

            _progress = new FluentProgressBar(_theme);
            _progress.Margin = new Thickness(0, 12, 0, 0);
            page.Children.Add(_progress);

            _progressDetail = Ui.Text("", 12, false, _theme.Muted);
            _progressDetail.Margin = new Thickness(0, 10, 0, 0);
            _progressDetail.TextTrimming = TextTrimming.CharacterEllipsis;
            page.Children.Add(_progressDetail);

            TextBlock note = Ui.Text(
                "このウィンドウを閉じないでください。", 12, false, _theme.Muted);
            note.Margin = new Thickness(0, 28, 0, 0);
            page.Children.Add(note);
            return page;
        }

        private StackPanel BuildDonePage()
        {
            StackPanel page = NewPage();
            string verb = _updateMode
                ? (_sameVersion ? "再インストール" : "更新") : "インストール";
            Heading(page, _errorMessage == null
                ? verb + "が完了しました" : verb + "に失敗しました");
            Body(page,
                _errorMessage == null
                    ? (_updateMode
                        ? "Tidespeed を " + Program.DisplayVersion + " に" + verb +
                          "しました。\nインストール先: " + _installDir
                        : "Tidespeed を " + _installDir + " にインストールしました。")
                    : _errorMessage);

            if (_errorMessage == null)
            {
                _launchCheck = new FluentCheckBox(
                    _theme, "今すぐ Tidespeed を起動する", true);
                _launchCheck.Margin = new Thickness(0, 22, 0, 0);
                page.Children.Add(_launchCheck);
            }

            Button(page, "完了", true, delegate
            {
                if (_errorMessage == null && _launchCheck != null &&
                    _launchCheck.Checked)
                {
                    try
                    {
                        ProcessStartInfo info = new ProcessStartInfo();
                        info.FileName = IoPath.Combine(_installDir, Program.ExeName);
                        info.WorkingDirectory = _installDir;
                        info.UseShellExecute = true;
                        Process.Start(info);
                    }
                    catch (Exception ex)
                    {
                        MessageBox.Show(this, "起動できませんでした。\n" + ex.Message,
                            "Tidespeed", MessageBoxButton.OK,
                            MessageBoxImage.Warning);
                    }
                }
                Close();
            });
            return page;
        }

        private void SetProgress(double value, string label)
        {
            if (!Dispatcher.CheckAccess())
            {
                Dispatcher.BeginInvoke(new Action<double, string>(
                    SetProgress), value, label);
                return;
            }
            if (_progress != null) _progress.SetProgress(value);
            if (_progressPercent != null)
                _progressPercent.Text =
                    ((int)Math.Round(value * 100)).ToString() + "%";
            if (_progressLabel != null && label != null)
                _progressLabel.Text = label;
        }

        private void SetDetail(string text)
        {
            if (!Dispatcher.CheckAccess())
            {
                Dispatcher.BeginInvoke(new Action<string>(SetDetail), text);
                return;
            }
            if (_progressDetail != null)
                _progressDetail.Text = text != null ? text : "";
        }

        private static string TruncateMiddle(string text, int maxLength)
        {
            if (text == null || text.Length <= maxLength) return text;
            int keep = (maxLength - 1) / 2;
            return text.Substring(0, keep) + "\u2026" +
                text.Substring(text.Length - keep);
        }

        private void StartInstall()
        {
            string dir = _dirBox.Text.Trim();
            if (dir.Length == 0)
            {
                MessageBox.Show(this, "インストール先を指定してください。", "確認",
                    MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            try
            {
                dir = IoPath.GetFullPath(dir);
            }
            catch (Exception ex)
            {
                MessageBox.Show(this, "インストール先が不正です。\n" + ex.Message,
                    "確認", MessageBoxButton.OK, MessageBoxImage.Warning);
                return;
            }
            _installDir = dir;
            RunInstall(dir, _desktopCheck.Checked, _startMenuCheck.Checked);
        }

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
                MessageBoxResult result = MessageBox.Show(this,
                    "Tidespeed が実行中です。" + verb + "のため閉じます。\n続行しますか？",
                    "確認", MessageBoxButton.YesNo, MessageBoxImage.Question);
                if (result != MessageBoxResult.Yes) return;
            }

            _errorMessage = null;
            _busy = true;
            ShowPage(BuildProgressPage(verb + "中",
                "アプリを終了しています..."), 1);

            Thread thread = new Thread(delegate()
            {
                try
                {
                    SetProgress(0.01, "アプリを終了しています...");
                    SetDetail(IsAppRunning(dir)
                        ? "実行中の Tidespeed を閉じています"
                        : "実行中のアプリはありません");
                    CloseRunningApp(dir);
                    SetProgress(0.05, _updateMode
                        ? "ファイルを" + verb + "しています..."
                        : "ファイルを展開しています...");
                    ExtractPayload(dir);

                    if (!_updateMode)
                    {
                        SetProgress(0.92, "ショートカットを作成しています...");
                        SetDetail(desktop || startMenu
                            ? "デスクトップとスタートメニューに作成しています"
                            : "ショートカットは作成しません");
                        if (desktop) CreateShortcut(DesktopShortcutPath(), dir);
                        if (startMenu) CreateShortcut(StartMenuShortcutPath(), dir);
                    }
                    SetProgress(0.96, "登録しています...");
                    SetDetail("アンインストーラーとバージョン情報を登録しています");
                    InstallUninstaller(dir);
                    RegisterUninstall(dir);
                    SetProgress(1.0, "完了しました");
                    SetDetail("Tidespeed " + Program.DisplayVersion);
                    Thread.Sleep(600);
                }
                catch (Exception ex)
                {
                    _errorMessage = FriendlyError(ex);
                }
                finally
                {
                    _busy = false;
                    Dispatcher.BeginInvoke(new Action(delegate
                    {
                        ShowPage(BuildDonePage(), 1);
                    }));
                }
            });
            thread.IsBackground = true;
            thread.Start();
        }

        private static string FriendlyError(Exception ex)
        {
            IOException io = ex as IOException;
            if (io != null)
            {
                return "ファイルを書き換えられませんでした。\n" +
                    "Tidespeed がまだ動いているか、別のアプリがファイルを使っている可能性があります。\n" +
                    "Tidespeed を完全に終了してから、もう一度お試しください。\n\n" +
                    "詳細: " + io.Message;
            }
            UnauthorizedAccessException denied = ex as UnauthorizedAccessException;
            if (denied != null)
            {
                return "インストール先に書き込む権限がありませんでした。\n" +
                    "別のフォルダーを選ぶか、フォルダーの権限を確認してください。\n\n" +
                    "詳細: " + denied.Message;
            }
            return ex.Message;
        }

        // Processes that can lock files in the install dir: the app exe
        // itself plus helper processes (native host, webview) running
        // from the same folder. Matching only "tidespeed" by name and
        // only the exact exe path missed helpers holding DLLs mapped,
        // which surfaced as "user-mapped section" write failures.
        private List<Process> LockingProcesses(string dir)
        {
            List<Process> result = new List<Process>();
            string root = IoPath.GetFullPath(dir).TrimEnd(
                IoPath.DirectorySeparatorChar, IoPath.AltDirectorySeparatorChar)
                + IoPath.DirectorySeparatorChar;
            foreach (Process process in Process.GetProcesses())
            {
                try
                {
                    if (process.Id == Process.GetCurrentProcess().Id) continue;
                    string path = null;
                    try { path = process.MainModule.FileName; }
                    catch { /* access denied / already exited */ }
                    if (path == null) continue;
                    string full = IoPath.GetFullPath(path);
                    if (full.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                        result.Add(process);
                    else
                        process.Dispose();
                }
                catch
                {
                    try { process.Dispose(); } catch { }
                }
            }
            return result;
        }

        private bool IsAppRunning(string dir)
        {
            List<Process> processes = LockingProcesses(dir);
            bool running = processes.Count > 0;
            foreach (Process process in processes) process.Dispose();
            return running;
        }

        private void CloseRunningApp(string dir)
        {
            List<Process> processes = LockingProcesses(dir);
            foreach (Process process in processes)
            {
                try
                {
                    SetProgress(0.02, "実行中の Tidespeed を閉じています...");
                    bool closed = false;
                    try { closed = process.CloseMainWindow(); }
                    catch { }
                    if (!closed || !process.WaitForExit(4000))
                    {
                        try { process.Kill(); } catch { }
                        process.WaitForExit(5000);
                    }
                }
                catch { }
                finally { process.Dispose(); }
            }
            // Give the OS a moment to release memory-mapped sections
            // after the processes are gone.
            for (int i = 0; i < 20 && IsAppRunning(dir); i++)
                Thread.Sleep(250);
            Thread.Sleep(300);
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
                    string root = IoPath.GetFullPath(dir).TrimEnd(
                        IoPath.DirectorySeparatorChar, IoPath.AltDirectorySeparatorChar)
                        + IoPath.DirectorySeparatorChar;

                    long done = 0;
                    int fileIndex = 0;
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        string target = IoPath.GetFullPath(
                            IoPath.Combine(dir, entry.FullName));
                        // Zip-slip guard: never write outside the install dir.
                        if (!target.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                            continue;

                        if (entry.FullName.EndsWith("/") ||
                            entry.FullName.EndsWith("\\"))
                        {
                            Directory.CreateDirectory(target);
                            continue;
                        }

                        Directory.CreateDirectory(IoPath.GetDirectoryName(target));
                        fileIndex++;
                        SetDetail(TruncateMiddle(entry.FullName, 64) +
                            "  （" + fileIndex + " / " + fileCount + "）");
                        long entryDone = 0;
                        WriteEntryWithRetry(entry, target, delegate(long written)
                        {
                            entryDone = written;
                            if (total > 0)
                                SetProgress(0.05 + 0.85 * (done + entryDone) /
                                    (double)total, null);
                        });
                        done += entry.Length;
                        try
                        {
                            File.SetLastWriteTime(
                                target, entry.LastWriteTime.LocalDateTime);
                        }
                        catch { }
                    }
                }
            }
        }

        // A just-closed app can keep files memory-mapped for a moment;
        // delete-then-create with retries rides that out instead of
        // failing the whole install on the first locked DLL.
        private void WriteEntryWithRetry(ZipArchiveEntry entry, string target,
            Action<long> onWritten)
        {
            Exception lastError = null;
            for (int attempt = 0; attempt < 8; attempt++)
            {
                try
                {
                    if (File.Exists(target))
                    {
                        File.SetAttributes(target, FileAttributes.Normal);
                        File.Delete(target);
                    }
                    using (Stream input = entry.Open())
                    using (FileStream output = new FileStream(target,
                        FileMode.Create, FileAccess.Write, FileShare.None))
                    {
                        byte[] buffer = new byte[81920];
                        long written = 0;
                        int read;
                        while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                        {
                            output.Write(buffer, 0, read);
                            written += read;
                            onWritten(written);
                        }
                    }
                    return;
                }
                catch (IOException ex)
                {
                    lastError = ex;
                    SetDetail("ファイルの解放を待っています: " +
                        IoPath.GetFileName(target));
                    Thread.Sleep(400 + attempt * 300);
                }
                catch (UnauthorizedAccessException ex)
                {
                    lastError = ex;
                    Thread.Sleep(400 + attempt * 300);
                }
            }
            throw new IOException(
                IoPath.GetFileName(target) + " を書き換えられませんでした。" +
                (lastError != null ? " " + lastError.Message : ""), lastError);
        }

        private static string DesktopShortcutPath()
        {
            return IoPath.Combine(
                Environment.GetFolderPath(
                    Environment.SpecialFolder.DesktopDirectory),
                "Tidespeed.lnk");
        }

        private static string StartMenuShortcutPath()
        {
            return IoPath.Combine(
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
                shortcut.TargetPath = IoPath.Combine(installDir, Program.ExeName);
                shortcut.WorkingDirectory = installDir;
                shortcut.Description = "Tidespeed";
                shortcut.IconLocation =
                    IoPath.Combine(installDir, Program.ExeName) + ",0";
                shortcut.Save();
            }
            finally
            {
                Marshal.FinalReleaseComObject(shell);
            }
        }

        private void InstallUninstaller(string dir)
        {
            string target = IoPath.Combine(dir, "uninstall.exe");
            string self = Assembly.GetExecutingAssembly().Location;
            if (!string.Equals(IoPath.GetFullPath(self), IoPath.GetFullPath(target),
                    StringComparison.OrdinalIgnoreCase))
            {
                Exception lastError = null;
                for (int attempt = 0; attempt < 8; attempt++)
                {
                    try
                    {
                        File.Copy(self, target, true);
                        return;
                    }
                    catch (IOException ex)
                    {
                        lastError = ex;
                        Thread.Sleep(400 + attempt * 300);
                    }
                }
                throw new IOException(
                    "アンインストーラーを配置できませんでした。" +
                    (lastError != null ? " " + lastError.Message : ""),
                    lastError);
            }
        }

        private void RegisterUninstall(string dir)
        {
            long sizeKb = 0;
            try
            {
                foreach (string file in Directory.GetFiles(
                    dir, "*", SearchOption.AllDirectories))
                {
                    try { sizeKb += new FileInfo(file).Length / 1024; }
                    catch { }
                }
            }
            catch { }

            using (RegistryKey key =
                Registry.CurrentUser.CreateSubKey(Program.UninstallKeyPath))
            {
                key.SetValue("DisplayName", "Tidespeed");
                key.SetValue("DisplayVersion", Program.DisplayVersion);
                key.SetValue("Publisher", Program.Publisher);
                key.SetValue("InstallLocation", dir);
                key.SetValue("DisplayIcon", IoPath.Combine(dir, Program.ExeName));
                key.SetValue("UninstallString",
                    "\"" + IoPath.Combine(dir, "uninstall.exe") + "\" /uninstall");
                key.SetValue("QuietUninstallString",
                    "\"" + IoPath.Combine(dir, "uninstall.exe") + "\" /uninstall");
                key.SetValue("EstimatedSize",
                    (int)Math.Min(sizeKb, int.MaxValue),
                    RegistryValueKind.DWord);
                key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
        }

        private static string DefaultInstallDir()
        {
            string local = Environment.GetFolderPath(
                Environment.SpecialFolder.LocalApplicationData);
            return IoPath.Combine(local, "Programs", "Tidespeed");
        }

        private string ExistingInstallDir()
        {
            try
            {
                using (RegistryKey key =
                    Registry.CurrentUser.OpenSubKey(Program.UninstallKeyPath))
                {
                    if (key != null)
                    {
                        string dir = key.GetValue("InstallLocation") as string;
                        if (!string.IsNullOrEmpty(dir) &&
                            File.Exists(IoPath.Combine(dir, Program.ExeName)))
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
                using (RegistryKey key =
                    Registry.CurrentUser.OpenSubKey(Program.UninstallKeyPath))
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

        // -------------------------------------------------- uninstall flow

        private string UninstallDir()
        {
            string exeDir = IoPath.GetDirectoryName(
                Assembly.GetExecutingAssembly().Location);
            if (File.Exists(IoPath.Combine(exeDir, Program.ExeName)))
                return exeDir;
            string registered = ExistingInstallDir();
            return registered != null ? registered : exeDir;
        }

        private StackPanel BuildUninstallConfirmPage()
        {
            StackPanel page = NewPage();
            string dir = UninstallDir();
            Heading(page, "アンインストールしますか？");
            Body(page,
                "Tidespeed をこのPCから削除します。\n" +
                "インストール先: " + dir + "\n\n" +
                "アプリ本体とショートカットが削除されます。ダウンロードしたファイルは残ります。");
            FluentButton uninstall = Button(page, "アンインストール", false,
                delegate { StartUninstall(dir); });
            uninstall.Danger = true;
            uninstall.MinWidth = 160;
            Button(page, "キャンセル", false, delegate { Close(); });
            return page;
        }

        private StackPanel BuildUninstallDonePage()
        {
            StackPanel page = NewPage();
            Heading(page, _errorMessage == null
                ? "アンインストールが完了しました" : "アンインストールに失敗しました");
            Body(page, _errorMessage == null
                ? "Tidespeed を削除しました。ご利用ありがとうございました。"
                : _errorMessage);
            Button(page, "完了", true, delegate { Close(); });
            return page;
        }

        private void StartUninstall(string dir)
        {
            if (IsAppRunning(dir))
            {
                MessageBoxResult result = MessageBox.Show(this,
                    "Tidespeed が実行中です。アンインストールのため閉じます。\n続行しますか？",
                    "確認", MessageBoxButton.YesNo, MessageBoxImage.Question);
                if (result != MessageBoxResult.Yes) return;
            }

            _errorMessage = null;
            _busy = true;
            ShowPage(BuildProgressPage("アンインストール中",
                "アプリを終了しています..."), 1);

            Thread thread = new Thread(delegate()
            {
                try
                {
                    SetProgress(0.05, "アプリを終了しています...");
                    SetDetail(IsAppRunning(dir)
                        ? "実行中の Tidespeed を閉じています"
                        : "実行中のアプリはありません");
                    CloseRunningApp(dir);
                    SetProgress(0.2, "ファイルを削除しています...");
                    DeleteInstallFiles(dir);
                    SetProgress(0.7, "ショートカットを削除しています...");
                    SetDetail("デスクトップとスタートメニューから削除しています");
                    TryDeleteFile(DesktopShortcutPath());
                    TryDeleteFile(StartMenuShortcutPath());
                    SetProgress(0.85, "登録を削除しています...");
                    SetDetail("「設定 \u2192 アプリ」の一覧から削除しています");
                    try
                    {
                        Registry.CurrentUser.DeleteSubKeyTree(
                            Program.UninstallKeyPath, false);
                    }
                    catch { }
                    SetProgress(1.0, "完了しました");
                    SetDetail("");
                    ScheduleSelfDelete(dir);
                    Thread.Sleep(450);
                }
                catch (Exception ex)
                {
                    _errorMessage = FriendlyError(ex);
                }
                finally
                {
                    _busy = false;
                    Dispatcher.BeginInvoke(new Action(delegate
                    {
                        ShowPage(BuildUninstallDonePage(), 1);
                    }));
                }
            });
            thread.IsBackground = true;
            thread.Start();
        }

        private void DeleteInstallFiles(string dir)
        {
            if (!Directory.Exists(dir)) return;
            string self = IoPath.GetFullPath(
                Assembly.GetExecutingAssembly().Location);
            string[] files = Directory.GetFiles(
                dir, "*", SearchOption.AllDirectories);
            int done = 0;
            foreach (string file in files)
            {
                if (string.Equals(IoPath.GetFullPath(file), self,
                        StringComparison.OrdinalIgnoreCase))
                    continue;
                TryDeleteFile(file);
                done++;
                SetDetail(TruncateMiddle(IoPath.GetFileName(file), 64) +
                    "  （" + done + " / " + files.Length + "）");
                if (files.Length > 0)
                    SetProgress(0.2 + 0.45 * done / (double)files.Length, null);
            }
            string[] dirs = Directory.GetDirectories(
                dir, "*", SearchOption.AllDirectories);
            Array.Sort(dirs, delegate(string a, string b)
            {
                return b.Length.CompareTo(a.Length);
            });
            foreach (string sub in dirs)
            {
                try { Directory.Delete(sub, false); } catch { }
            }
        }

        private static void TryDeleteFile(string path)
        {
            for (int attempt = 0; attempt < 5; attempt++)
            {
                try
                {
                    if (File.Exists(path))
                    {
                        File.SetAttributes(path, FileAttributes.Normal);
                        File.Delete(path);
                    }
                    return;
                }
                catch
                {
                    Thread.Sleep(300);
                }
            }
        }

        private void ScheduleSelfDelete(string dir)
        {
            try
            {
                string self = Assembly.GetExecutingAssembly().Location;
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
