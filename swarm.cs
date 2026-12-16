// DevAction swarm overlay: AI-agent cursors flying over all monitors.
// Every cursor (and every click ring) is its own tiny click-through layered window, so the desktop
// underneath keeps working and nothing steals focus. The director tells it when windows open/close.
// C# 5 only (compiled by Windows PowerShell 5.1's Add-Type).
using System;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace DevAction {

  class LayerWin : Form {
    [StructLayout(LayoutKind.Sequential)] struct PT { public int X, Y; public PT(int x, int y) { X = x; Y = y; } }
    [StructLayout(LayoutKind.Sequential)] struct SZ { public int W, H; public SZ(int w, int h) { W = w; H = h; } }
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct BLEND { public byte Op, Flags, Alpha, Format; }
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, ref PT pos, ref SZ size, IntPtr src, ref PT srcPos, int key, ref BLEND b, int flags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);

    public LayerWin() {
      FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
      TopMost = true; Location = new Point(-32000, -32000); Size = new Size(1, 1);
    }
    protected override CreateParams CreateParams {
      get {
        CreateParams cp = base.CreateParams;
        // layered | click-through | tool window (no taskbar/alt-tab) | topmost | never activates
        cp.ExStyle |= 0x80000 | 0x20 | 0x80 | 0x8 | 0x08000000;
        return cp;
      }
    }
    protected override bool ShowWithoutActivation { get { return true; } }

    public void Push(Bitmap b, int x, int y) {
      IntPtr sdc = GetDC(IntPtr.Zero), mdc = CreateCompatibleDC(sdc);
      IntPtr hb = b.GetHbitmap(Color.FromArgb(0)), old = SelectObject(mdc, hb);
      PT dst = new PT(x, y), src = new PT(0, 0); SZ sz = new SZ(b.Width, b.Height);
      BLEND bl = new BLEND(); bl.Op = 0; bl.Flags = 0; bl.Alpha = 255; bl.Format = 1;
      UpdateLayeredWindow(Handle, sdc, ref dst, ref sz, mdc, ref src, 0, ref bl, 2);
      SelectObject(mdc, old); DeleteObject(hb); DeleteDC(mdc); ReleaseDC(IntPtr.Zero, sdc);
    }
    public void MoveTo(int x, int y) { SetWindowPos(Handle, IntPtr.Zero, x, y, 0, 0, 0x0001 | 0x0004 | 0x0010); } // NOSIZE|NOZORDER|NOACTIVATE
  }

  class Step {
    public int K;                // 0 move, 1 click, 2 wait, 3 wait-until, 4 status, 5 sweep, 6 hover, 7 soft
    public double X, Y, X2, Rx, Ry, Rw, Rh;
    public int Ms; public string S; public DateTime At; public bool Fast;
    public bool Started; public DateTime T0; public DateTime NextHover;
  }

  class Agent {
    public string Name; public Color C; public LayerWin Win;
    public double X, Y, VX, VY, TX, TY, K = .11;
    public string Status = ""; public bool Dirty = true; public bool Soft = true;
    public Queue<Step> Steps = new Queue<Step>();
    public DateTime NextIdle = DateTime.MinValue;
    public int Lx = int.MinValue, Ly = int.MinValue;
  }

  class Ring { public LayerWin Win; public double X, Y; public Color C; public DateTime T0; public bool Busy; }

  class Job { public DateTime At; public int Kind; public int X, Y, W, H; public bool Page; public string Label; public DateTime CloseAt; }

  public static class Swarm {
    static Thread ui;
    static ConcurrentQueue<Action> inbox = new ConcurrentQueue<Action>();
    static List<Agent> agents = new List<Agent>();
    static List<Ring> rings = new List<Ring>();
    static List<Job> jobs = new List<Job>();
    static Random rnd = new Random();
    static System.Windows.Forms.Timer timer;
    static Rectangle virt;
    static bool orbit; static List<Rectangle> orbitRects = new List<Rectangle>(); static DateTime orbitT0;
    static Font fName = new Font("Segoe UI", 10.5f, FontStyle.Bold, GraphicsUnit.Pixel);
    static Font fStat = new Font("Segoe UI", 10f, FontStyle.Regular, GraphicsUnit.Pixel);

    static double R(double a, double b) { return a + rnd.NextDouble() * (b - a); }
    public static string LogPath;
    static void Log(string m) { try { if (LogPath != null) System.IO.File.AppendAllText(LogPath, DateTime.Now.ToString("HH:mm:ss.fff ") + m + Environment.NewLine); } catch { } }

    // ---------- public API (called from the director's thread) ----------
    public static void Start(string[] names, int[] colors) {
      if (ui != null) return;
      ManualResetEvent ready = new ManualResetEvent(false);
      ui = new Thread(() => { try {
        virt = SystemInformation.VirtualScreen;
        for (int i = 0; i < names.Length; i++) {
          Agent a = new Agent(); a.Name = names[i]; a.C = Color.FromArgb(colors[i]);
          Screen s = Screen.AllScreens[i % Screen.AllScreens.Length];
          a.X = a.TX = s.Bounds.X + R(.2, .8) * s.Bounds.Width; a.Y = a.TY = s.Bounds.Y + R(.2, .8) * s.Bounds.Height;
          a.Win = new LayerWin(); a.Win.Show(); a.Status = "online";
          agents.Add(a);
        }
        for (int i = 0; i < 10; i++) { Ring r = new Ring(); r.Win = new LayerWin(); r.Win.Show(); rings.Add(r); }
        timer = new System.Windows.Forms.Timer(); timer.Interval = 15; timer.Tick += (o, e) => { try { Tick(); } catch (Exception ex) { Log(ex.ToString()); } }; timer.Start();
        ready.Set();
        Application.Run();
        foreach (Agent a in agents) a.Win.Dispose();
        foreach (Ring r in rings) r.Win.Dispose();
      } catch (Exception ex) { Log("ui thread: " + ex); ready.Set(); } });
      ui.IsBackground = true; ui.SetApartmentState(ApartmentState.STA); ui.Start();
      ready.WaitOne(5000);
    }

    public static void Stop() {
      if (ui == null) return;
      inbox.Enqueue(() => { timer.Stop(); Application.ExitThread(); });
      ui.Join(3000); ui = null;
    }

    // a window is coming up: an agent flies to it, clicks the title bar, then works where the text is typed.
    // appear: seconds until the window is actually on screen; life: seconds until it closes (0 = no close click)
    public static void Open(int x, int y, int w, int h, bool page, string label, double appear, double life) {
      DateTime now = DateTime.Now;
      inbox.Enqueue(() => {
        Job j = new Job(); j.Kind = 0; j.At = now.AddSeconds(appear); j.X = x; j.Y = y; j.W = w; j.H = h; j.Page = page; j.Label = label;
        j.CloseAt = life > 0 ? now.AddSeconds(life) : DateTime.MaxValue; jobs.Add(j);
        if (life >= 3) { Job c = new Job(); c.Kind = 1; c.At = now.AddSeconds(life - 1.15); c.X = x; c.Y = y; c.W = w; c.H = h; c.Label = label; c.CloseAt = now.AddSeconds(life); jobs.Add(c); }
      });
    }

    // full-screen moments: every agent circles the centre of a screen
    public static void Orbit(int[] r) {
      inbox.Enqueue(() => {
        orbitRects.Clear();
        for (int i = 0; i + 3 < r.Length; i += 4) orbitRects.Add(new Rectangle(r[i], r[i + 1], r[i + 2], r[i + 3]));
        jobs.Clear(); orbit = true; orbitT0 = DateTime.Now;
        foreach (Agent a in agents) { a.Steps.Clear(); a.Soft = true; a.K = .06; SetStatus(a, "syncing"); }
      });
    }
    public static void Release() {
      inbox.Enqueue(() => { orbit = false; foreach (Agent a in agents) { a.K = .11; SetStatus(a, "ready"); a.NextIdle = DateTime.MinValue; } });
    }
    public static void ClearJobs() { inbox.Enqueue(() => jobs.Clear()); }

    // ---------- UI thread ----------
    static void SetStatus(Agent a, string s) { if (a.Status != s) { a.Status = s; a.Dirty = true; } }

    static void Click(Agent a) {
      foreach (Ring r in rings) if (!r.Busy) { r.Busy = true; r.X = a.X; r.Y = a.Y; r.C = a.C; r.T0 = DateTime.Now; return; }
    }

    static Step S(int k) { Step s = new Step(); s.K = k; return s; }
    static Step Mv(double x, double y, bool fast) { Step s = S(0); s.X = x; s.Y = y; s.Fast = fast; return s; }
    static Step St(string t) { Step s = S(4); s.S = t; return s; }

    static Agent Nearest(double x, double y) {
      Agent best = null; double bd = double.MaxValue;
      foreach (Agent a in agents) {
        if (!a.Soft) continue;
        double d = (a.X - x) * (a.X - x) + (a.Y - y) * (a.Y - y);
        if (d < bd) { bd = d; best = a; }
      }
      return best;
    }

    static void RunJob(Job j, DateTime now) {
      // visible frame of a moved window: ~7px invisible resize border on left/right/bottom
      double l = j.X + 8, r = j.X + j.W - 8, t = j.Y + 1, b = j.Y + j.H - 8;
      if (j.Kind == 1) {
        double cx = r - 23, cy = t + 15;
        Agent a = Nearest(cx, cy); if (a == null) return;
        a.Steps.Clear(); a.Soft = false;
        a.Steps.Enqueue(St("closing " + j.Label));
        a.Steps.Enqueue(Mv(cx, cy, true));
        Step w = S(3); w.At = j.CloseAt.AddMilliseconds(-70); a.Steps.Enqueue(w);
        a.Steps.Enqueue(S(1));
        a.Steps.Enqueue(St("done"));
        a.Steps.Enqueue(S(7));
        return;
      }
      Agent g = Nearest(l + (r - l) * .4, t + 15); if (g == null) return;
      g.Steps.Clear(); g.Soft = false;
      g.Steps.Enqueue(St(j.Label));
      g.Steps.Enqueue(Mv(l + (r - l) * R(.25, .6), t + 15, true));
      g.Steps.Enqueue(S(1));
      if (j.Page) {
        // grab something in the page and drag it, like rearranging a chart
        double px = l + (r - l) * R(.3, .6), py = t + 40 + (b - t - 40) * R(.25, .55);
        g.Steps.Enqueue(Mv(px, py, false)); g.Steps.Enqueue(S(1));
        Step sw = S(5); sw.X = px; sw.X2 = Math.Min(r - 30, px + R(120, 260)); sw.Y = py + R(-20, 40); sw.Ms = (int)R(700, 1100); g.Steps.Enqueue(sw);
        g.Steps.Enqueue(S(1));
      } else {
        // sit at the prompt (first line) and follow the command being typed
        double ty = t + 31 + 8 + R(0, 3);
        g.Steps.Enqueue(Mv(l + 30, ty, false)); g.Steps.Enqueue(S(1));
        Step sw = S(5); sw.X = l + 30; sw.X2 = Math.Min(r - 40, l + 30 + R(260, 560)); sw.Y = ty; sw.Ms = (int)R(1300, 2200); g.Steps.Enqueue(sw);
      }
      g.Steps.Enqueue(S(7));
      Step hv = S(6); hv.Rx = l + 20; hv.Ry = t + 45; hv.Rw = Math.Max(40, r - l - 60); hv.Rh = Math.Max(30, b - t - 70);
      DateTime until = now.AddSeconds(R(3, 6)); if (j.CloseAt < until.AddSeconds(1.3)) until = j.CloseAt.AddSeconds(-1.3);
      hv.At = until; g.Steps.Enqueue(hv);
      g.Steps.Enqueue(St("thinking"));
    }

    static void Tick() {
      Action act; while (inbox.TryDequeue(out act)) { try { act(); } catch { } }
      DateTime now = DateTime.Now;

      for (int i = jobs.Count - 1; i >= 0; i--) if (jobs[i].At <= now) { Job j = jobs[i]; jobs.RemoveAt(i); if (!orbit) RunJob(j, now); }

      double ot = (now - orbitT0).TotalSeconds;
      for (int ai = 0; ai < agents.Count; ai++) {
        Agent a = agents[ai];
        if (orbit && orbitRects.Count > 0) {
          int n = orbitRects.Count, si = ai % n, per = (agents.Count + n - 1 - si) / n, idx = ai / n;
          Rectangle sr = orbitRects[si];
          double rad = Math.Min(sr.Width, sr.Height) * .36, ang = ot * .9 + idx * 2 * Math.PI / Math.Max(1, per) + si;
          a.TX = sr.X + sr.Width / 2.0 + Math.Cos(ang) * rad * 1.25; a.TY = sr.Y + sr.Height / 2.0 + Math.Sin(ang) * rad * .8;
        } else RunSteps(a, now);

        a.VX = a.VX * .7 + (a.TX - a.X) * a.K; a.VY = a.VY * .7 + (a.TY - a.Y) * a.K;
        a.X += a.VX; a.Y += a.VY;
        if (a.Dirty) { Render(a); a.Dirty = false; }
        int px = (int)Math.Round(a.X) - 2, py = (int)Math.Round(a.Y) - 2;
        if (px != a.Lx || py != a.Ly) { a.Win.MoveTo(px, py); a.Lx = px; a.Ly = py; }
      }

      foreach (Ring r in rings) {
        if (!r.Busy) continue;
        double k = Math.Max(0, (now - r.T0).TotalMilliseconds / 480.0);
        if (k >= 1) { r.Busy = false; r.Win.MoveTo(-32000, -32000); continue; }
        using (Bitmap bm = new Bitmap(96, 96, System.Drawing.Imaging.PixelFormat.Format32bppPArgb))
        using (Graphics g = Graphics.FromImage(bm)) {
          g.SmoothingMode = SmoothingMode.AntiAlias;
          float rad = (float)(7 + 38 * k); int al = (int)(255 * (1 - k));
          using (Pen p = new Pen(Color.FromArgb(al, r.C), (float)(3.5 - 1.8 * k))) g.DrawEllipse(p, 48 - rad, 48 - rad, rad * 2, rad * 2);
          using (SolidBrush sb = new SolidBrush(Color.FromArgb((int)(al * .35), r.C))) g.FillEllipse(sb, 48 - rad * .5f, 48 - rad * .5f, rad, rad);
          r.Win.Push(bm, (int)r.X - 48, (int)r.Y - 48);
        }
      }
    }

    static void RunSteps(Agent a, DateTime now) {
      while (a.Steps.Count > 0) {
        Step s = a.Steps.Peek();
        if (!s.Started) {
          s.Started = true; s.T0 = now;
          switch (s.K) {
            case 0: a.TX = s.X; a.TY = s.Y; a.K = s.Fast ? .2 : .12; break;
            case 1: Click(a); break;
            case 4: SetStatus(a, s.S); break;
            case 5: a.K = .25; break;
            case 6: s.NextHover = now; a.K = .09; break;
            case 7: a.Soft = true; break;
          }
        }
        bool done = true;
        switch (s.K) {
          case 0:
            done = (Math.Abs(a.TX - a.X) < 2 && Math.Abs(a.TY - a.Y) < 2 && Math.Abs(a.VX) + Math.Abs(a.VY) < .8) || (now - s.T0).TotalMilliseconds > 1700;
            break;
          case 2: done = (now - s.T0).TotalMilliseconds >= s.Ms; break;
          case 3: done = now >= s.At; break;
          case 5: {
            double p = Math.Min(1, (now - s.T0).TotalMilliseconds / s.Ms);
            a.TX = s.X + (s.X2 - s.X) * p; a.TY = s.Y + Math.Sin(p * 40) * .8;
            done = p >= 1; break;
          }
          case 6:
            if (now >= s.At) break;
            done = false;
            if (now >= s.NextHover) {
              if (rnd.NextDouble() < .3) Click(a);
              a.TX = s.Rx + R(0, s.Rw); a.TY = s.Ry + R(0, s.Rh); s.NextHover = now.AddMilliseconds(R(500, 1400));
            }
            break;
        }
        if (!done) return;
        a.Steps.Dequeue();
      }
      // idle: small drift so nobody freezes
      if (now >= a.NextIdle) {
        a.K = .06;
        a.TX = Math.Max(virt.Left + 10, Math.Min(virt.Right - 40, a.X + R(-70, 70)));
        a.TY = Math.Max(virt.Top + 10, Math.Min(virt.Bottom - 40, a.Y + R(-50, 50)));
        a.NextIdle = now.AddMilliseconds(R(900, 2200));
      }
    }

    static void Render(Agent a) {
      string name = a.Name, st = a.Status ?? "";
      if (st.Length > 34) st = st.Substring(0, 33) + "…";
      Size n1, n2;
      using (Bitmap tmp = new Bitmap(1, 1)) using (Graphics g0 = Graphics.FromImage(tmp)) {
        g0.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        n1 = Size.Ceiling(g0.MeasureString(name, fName)); n1.Width -= 4;
        n2 = st.Length > 0 ? Size.Ceiling(g0.MeasureString(st, fStat)) : Size.Empty;
      }
      const float SC = 1.4f;   // cursors are drawn 1.4x so they read well in a 3-screen recording
      int tagW = 14 + n1.Width + (st.Length > 0 ? 6 + n2.Width : 0), W = (int)((24 + tagW + 8) * SC), H = (int)(50 * SC);
      using (Bitmap bm = new Bitmap(W, H, System.Drawing.Imaging.PixelFormat.Format32bppPArgb))
      using (Graphics g = Graphics.FromImage(bm)) {
        g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit; g.ScaleTransform(SC, SC);
        PointF[] arrow = { new PointF(2, 2), new PointF(2, 22), new PointF(7.2f, 17.4f), new PointF(10.8f, 25.6f), new PointF(14.4f, 24f), new PointF(10.8f, 16f), new PointF(17.8f, 16f) };
        using (GraphicsPath p = new GraphicsPath()) {
          p.AddPolygon(arrow);
          using (Matrix m = new Matrix()) {
            for (int s = 3; s >= 1; s--) {   // soft shadow
              using (GraphicsPath sh = (GraphicsPath)p.Clone()) { m.Reset(); m.Translate(s * .7f, s * 1.1f); sh.Transform(m);
                using (SolidBrush sb = new SolidBrush(Color.FromArgb(38, 0, 0, 0))) g.FillPath(sb, sh); }
            }
          }
          using (SolidBrush b = new SolidBrush(a.C)) g.FillPath(b, p);
          using (Pen pw = new Pen(Color.White, 1.5f)) { pw.LineJoin = LineJoin.Round; g.DrawPath(pw, p); }
        }
        // name tag
        RectangleF tr = new RectangleF(18, 26, tagW, 19);
        using (GraphicsPath rp = new GraphicsPath()) {
          float rr = 9.5f;
          rp.AddArc(tr.X, tr.Y, 6, 6, 180, 90);
          rp.AddArc(tr.Right - rr * 2, tr.Y, rr * 2, rr * 2, 270, 90);
          rp.AddArc(tr.Right - rr * 2, tr.Bottom - rr * 2, rr * 2, rr * 2, 0, 90);
          rp.AddArc(tr.X, tr.Bottom - rr * 2, rr * 2, rr * 2, 90, 90);
          rp.CloseFigure();
          using (SolidBrush sb = new SolidBrush(Color.FromArgb(70, 0, 0, 0))) { g.TranslateTransform(0, 2); g.FillPath(sb, rp); g.TranslateTransform(0, -2); }
          using (SolidBrush b = new SolidBrush(a.C)) g.FillPath(b, rp);
        }
        using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 5, 7, 13))) g.DrawString(name, fName, tb, tr.X + 6, tr.Y + 2.5f);
        if (st.Length > 0) using (SolidBrush tb = new SolidBrush(Color.FromArgb(170, 5, 7, 13))) g.DrawString(st, fStat, tb, tr.X + 6 + n1.Width + 6, tr.Y + 3.5f);
        a.Win.Push(bm, (int)Math.Round(a.X) - 2, (int)Math.Round(a.Y) - 2);
        a.Lx = (int)Math.Round(a.X) - 2; a.Ly = (int)Math.Round(a.Y) - 2;
      }
    }
  }
}
