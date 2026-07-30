using UnityEngine;
using System.Collections.Generic;

using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.Utils
{
    public static class SpriteGenerator
    {
        private static readonly Color DarkWarmGray = new Color(0.227f, 0.227f, 0.243f);
        private static readonly Color MidGray = new Color(0.31f, 0.31f, 0.33f);
        private static readonly Color WarmBrown = new Color(0.545f, 0.435f, 0.278f);
        private static readonly Color LightBrown = new Color(0.627f, 0.502f, 0.325f);
        private static readonly Color CoolSteel = new Color(0.353f, 0.412f, 0.478f);
        private static readonly Color LightSteel = new Color(0.427f, 0.486f, 0.553f);
        private static readonly Color WallColor = new Color(0.32f, 0.31f, 0.30f);
        private static readonly Color PlantGreen = new Color(0.255f, 0.486f, 0.255f);
        private static readonly Color DarkGreen = new Color(0.157f, 0.333f, 0.157f);
        private static readonly Color CashColor = new Color(0.6f, 0.55f, 0.4f);
        private static readonly Color SeatColor = new Color(0.29f, 0.29f, 0.33f);
        private static readonly Color DoorColor = new Color(0.459f, 0.325f, 0.188f);
        private static readonly Color RugColor = new Color(0.4f, 0.18f, 0.18f);
        private static readonly Color AccentBlue = new Color(0.29f, 0.62f, 1.0f);
        private static readonly Color AccentGold = new Color(1.0f, 0.843f, 0.0f);

        private static readonly int Px = 4;

        public static Sprite CreateFloor()
        {
            int s = 64;
            var tex = new Texture2D(s, s);
            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    bool border = (x % 16 < Px) || (y % 16 < Px);
                    bool dark = ((x / 16) + (y / 16)) % 2 == 0;
                    Color baseCol = dark ? DarkWarmGray : MidGray;
                    tex.SetPixel(x, y, border ? Color.Lerp(baseCol, Color.black, 0.15f) : baseCol);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateWall()
        {
            int s = 64;
            var tex = new Texture2D(s, s);
            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    Color c = WallColor;
                    if (y < Px || y >= s - Px) c = Color.Lerp(c, Color.black, 0.2f);
                    else if (y < Px * 3) c = Color.Lerp(c, Color.black, 0.08f);
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateWood()
        {
            int s = 64;
            var tex = new Texture2D(s, s);
            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    float grain = Mathf.Sin(y * 0.3f + x * 0.05f) * 0.04f + 0.5f;
                    Color c = Color.Lerp(WarmBrown, LightBrown, grain);
                    if (x < Px || x >= s - Px || y < Px || y >= s - Px)
                        c = Color.Lerp(c, Color.black, 0.15f);
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateBench()
        {
            int w = 96, h = 48;
            var tex = new Texture2D(w, h);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = CoolSteel;
                    if (y < 6) c = LightSteel;
                    else if (y < 12) c = CoolSteel;
                    else if (y < 14) c = Color.Lerp(CoolSteel, Color.black, 0.3f);
                    else if (y > h - 8) c = LightSteel;
                    if (x < 4 || x > w - 5) c = Color.Lerp(c, Color.black, 0.2f);
                    if (y > 14 && y < h - 8 && x > 8 && x < w - 9)
                    {
                        float shade = Mathf.Sin(x * 0.15f) * 0.03f;
                        c = Color.Lerp(c, Color.Lerp(Color.black, Color.white, 0.5f), shade);
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateChair()
        {
            int s = 32;
            var tex = new Texture2D(s, s);
            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    Color c = SeatColor;
                    bool back = y > s - 12 && x > 6 && x < s - 7;
                    bool seat = y > 14 && y < s - 4 && x > 4 && x < s - 5;
                    bool leg = (x < 8 || x > s - 9) && y < 16;
                    if (back) c = Color.Lerp(SeatColor, Color.white, 0.08f);
                    else if (seat) c = LightSteel;
                    else if (leg) c = Color.Lerp(SeatColor, Color.black, 0.2f);
                    else c = Color.clear;
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateShelf()
        {
            int w = 96, h = 32;
            var tex = new Texture2D(w, h);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = WarmBrown;
                    bool top = y < 4;
                    bool bottom = y > h - 5;
                    bool mid = y > 10 && y < 18;
                    bool side = x < 4 || x > w - 5;
                    if (top || bottom || mid) c = LightBrown;
                    if (side) c = Color.Lerp(WarmBrown, Color.black, 0.2f);
                    if (top && y < 2) c = Color.Lerp(c, Color.white, 0.1f);
                    if (!top && !bottom && !mid && !side) c = Color.clear;
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateRegister()
        {
            int w = 32, h = 32;
            var tex = new Texture2D(w, h);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = CashColor;
                    if (y < 4) c = Color.Lerp(CashColor, Color.black, 0.2f);
                    else if (y < 16) c = CashColor;
                    else if (y < 24) c = LightSteel;
                    else if (y < 28) c = Color.Lerp(CashColor, Color.black, 0.3f);
                    else c = Color.clear;

                    if (x < 2 || x > w - 3) c = Color.Lerp(c, Color.black, 0.15f);

                    if (y > 18 && y < 22 && x > 6 && x < w - 7)
                    {
                        float px = (x - 8f) / (w - 16f);
                        c = Color.Lerp(Color.green, Color.Lerp(Color.green, Color.white, 0.3f), px);
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateRug()
        {
            int w = 96, h = 64;
            var tex = new Texture2D(w, h);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = RugColor;
                    float dx = Mathf.Abs(x - w / 2f) / (w / 2f);
                    float dy = Mathf.Abs(y - h / 2f) / (h / 2f);
                    float dist = Mathf.Max(dx, dy);
                    if (dist > 0.85f) c = Color.clear;
                    else
                    {
                        c = Color.Lerp(RugColor, Color.Lerp(RugColor, Color.black, 0.5f), dist * 0.3f);
                        if (dist < 0.1f)
                        {
                            float pat = Mathf.Sin(x * 0.5f) * 0.5f + 0.5f;
                            c = Color.Lerp(RugColor, Color.Lerp(RugColor, Color.black, 0.3f), pat * 0.2f);
                        }
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreatePlant()
        {
            int s = 40;
            var tex = new Texture2D(s, s);
            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    Color c = Color.clear;
                    float cx = x - s / 2f, cy = y - s / 2f;

                    if (cy < -8 && cy > -16 && Mathf.Abs(cx) < 8)
                        c = Color.Lerp(WarmBrown, Color.black, 0.2f);
                    else if (cy >= -8)
                    {
                        float d = Mathf.Sqrt(cx * cx + cy * cy);
                        if (d < 12)
                        {
                            float leaf = Mathf.Sin(cx * 0.4f + cy * 0.3f + x * 0.1f) * 0.5f + 0.5f;
                            c = Color.Lerp(PlantGreen, DarkGreen, leaf);
                            if (d > 10) c = Color.Lerp(c, Color.clear, (d - 10) / 2f);
                        }
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreateDoor()
        {
            int w = 20, h = 60;
            var tex = new Texture2D(w, h);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = DoorColor;
                    if (x < 2 || x > w - 3) c = Color.Lerp(c, Color.black, 0.2f);
                    if (y < 2 || y > h - 3) c = Color.Lerp(c, Color.black, 0.15f);
                    float grain = Mathf.Sin(y * 0.2f + x * 0.1f) * 0.03f;
                    c = Color.Lerp(c, Color.Lerp(Color.black, Color.white, 0.5f), grain);
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
        }

        public static Sprite CreatePerson(bool isTechnician)
        {
            int s = 32;
            var tex = new Texture2D(s, s);
            Color bodyColor = isTechnician ? new Color(0.2f, 0.55f, 0.9f) : Color.white;
            Color skinColor = new Color(1f, 0.8f, 0.6f);

            for (int y = 0; y < s; y++)
                for (int x = 0; x < s; x++)
                {
                    float cx = x - s / 2f, cy = y - s / 2f;
                    Color c = Color.clear;

                    if (cy > 6)
                    {
                        float head = Mathf.Sqrt(cx * cx + (cy - 10) * (cy - 10));
                        if (head < 5.5f)
                        {
                            c = skinColor;
                            if (head > 4.5f) c = Color.Lerp(skinColor, Color.clear, (head - 4.5f) / 1f);
                            if (isTechnician && Mathf.Abs(cx) < 2 && cy > 12 && cy < 15)
                                c = AccentBlue;
                        }
                    }
                    else if (cy > -2)
                    {
                        if (Mathf.Abs(cx) < 5)
                        {
                            c = bodyColor;
                            if (Mathf.Abs(cx) > 4) c = Color.Lerp(bodyColor, Color.clear, Mathf.Abs(cx) - 4);
                        }
                    }
                    else if (cy > -10)
                    {
                        if (Mathf.Abs(cx) < 3)
                        {
                            c = Color.Lerp(bodyColor, Color.black, 0.2f);
                            if (Mathf.Abs(cx) > 2.5f) c = Color.Lerp(c, Color.clear, Mathf.Abs(cx) - 2.5f);
                        }
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, s, s), new Vector2(0.5f, 0.5f), 32);
        }

        private static Dictionary<DeviceCategory, Sprite> _deviceIconCache = new Dictionary<DeviceCategory, Sprite>();

        public static Sprite CreateDeviceIcon(DeviceCategory category)
        {
            if (_deviceIconCache.TryGetValue(category, out Sprite cached))
                return cached;

            int w = 24, h = 32;
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);

            // Default colors
            Color frameColor = new Color(0.2f, 0.2f, 0.22f);
            Color screenColor = new Color(0.1f, 0.5f, 0.9f);
            Color frameHighlight = Color.Lerp(frameColor, Color.white, 0.2f);

            switch (category)
            {
                case DeviceCategory.Smartphone:
                    frameColor = new Color(0.2f, 0.2f, 0.22f);
                    screenColor = new Color(0.1f, 0.5f, 0.9f);
                    break;
                case DeviceCategory.Laptop:
                    frameColor = new Color(0.25f, 0.25f, 0.27f);
                    screenColor = new Color(0.05f, 0.4f, 0.85f);
                    break;
                case DeviceCategory.Console:
                    frameColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = AccentBlue;
                    break;
                case DeviceCategory.PC:
                    frameColor = new Color(0.22f, 0.22f, 0.24f);
                    screenColor = new Color(0.0f, 0.6f, 0.8f);
                    break;
                case DeviceCategory.TV:
                    frameColor = new Color(0.18f, 0.18f, 0.20f);
                    screenColor = new Color(0.9f, 0.2f, 0.2f);
                    break;
                case DeviceCategory.Drone:
                    frameColor = new Color(0.35f, 0.35f, 0.37f);
                    screenColor = new Color(0.3f, 0.7f, 0.7f);
                    break;
                case DeviceCategory.Smartwatch:
                    frameColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = new Color(0.2f, 0.8f, 0.5f);
                    break;
                case DeviceCategory.Tablette:
                    frameColor = new Color(0.22f, 0.22f, 0.24f);
                    screenColor = new Color(0.7f, 0.4f, 0.6f);
                    break;
            }

            frameHighlight = Color.Lerp(frameColor, Color.white, 0.2f);

            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    Color c = Color.clear;

                    if (category == DeviceCategory.Laptop)
                    {
                        if (y > 14 && y < h - 3 && x > 1 && x < w - 2)
                        {
                            c = (y > 14 && y < h - 6) ? screenColor : frameColor;
                            if (y == h - 3) c = frameHighlight;
                        }
                        else if (y >= h - 3)
                        {
                            if (x > 2 && x < w - 3) c = frameColor;
                        }
                    }
                    else if (category == DeviceCategory.Console)
                    {
                        if (y > 2 && y < h - 2 && x > 4 && x < w - 5)
                        {
                            c = frameColor;
                            if (y > 6 && y < h - 6 && x > 6 && x < w - 7)
                                c = screenColor;
                        }
                        if (y >= h - 3 && x > w / 2 - 4 && x < w / 2 + 4)
                            c = frameHighlight;
                    }
                    else if (category == DeviceCategory.PC || category == DeviceCategory.TV)
                    {
                        if (y > 2 && y < h - 8 && x > 1 && x < w - 2)
                        {
                            c = frameColor;
                            if (y > 4 && y < h - 10 && x > 3 && x < w - 4)
                                c = screenColor;
                        }
                        if (y >= h - 8 && x > 2 && x < w - 3)
                            c = frameColor;
                        // TV antenna / stand detail
                        if (category == DeviceCategory.TV && y > h - 6 && x == w / 2)
                            c = frameHighlight;
                    }
                    else if (category == DeviceCategory.Drone)
                    {
                        // Body
                        if (y > h / 2 - 3 && y < h / 2 + 3 && x > 6 && x < w - 7)
                        {
                            c = frameColor;
                            if (x > 8 && x < w - 9 && y > h / 2 - 2 && y < h / 2 + 2)
                                c = screenColor;
                        }
                        // Cross arms
                        if (Mathf.Abs(x - w / 2) < 4 && y > h / 2 - 1 && y < h / 2 + 1)
                            c = frameColor;
                        if (x > w / 2 - 2 && x < w / 2 + 2 && y > h / 2 - 4 && y < h / 2 + 4)
                            c = frameColor;
                    }
                    else if (category == DeviceCategory.Smartwatch)
                    {
                        // Watch body
                        if (x > 6 && x < w - 7 && y > 4 && y < h - 5)
                        {
                            c = frameColor;
                            if (x > 7 && x < w - 8 && y > 6 && y < h - 7)
                                c = screenColor;
                        }
                        // Straps
                        if (x > w / 2 - 2 && x < w / 2 + 2 && (y <= 5 || y >= h - 6))
                            c = frameColor;
                    }
                    else if (category == DeviceCategory.Tablette)
                    {
                        if (x > 0 && x < w - 1 && y > 4 && y < h - 5)
                        {
                            c = frameColor;
                            if (x > 2 && x < w - 3 && y > 6 && y < h - 7)
                                c = screenColor;
                        }
                    }
                    else // Smartphone default
                    {
                        if (x > 1 && x < w - 2 && y > 1 && y < h - 2)
                        {
                            c = frameColor;
                            if (x > 3 && x < w - 4 && y > 4 && y < h - 5)
                                c = screenColor;
                        }
                    }
                    tex.SetPixel(x, y, c);
                }
            tex.Apply();
            Sprite spr = Sprite.Create(tex, new Rect(0, 0, w, h), new Vector2(0.5f, 0.5f), 32);
            _deviceIconCache[category] = spr;
            return spr;
        }

        public static Sprite CreateSolid(Color color)
        {
            var tex = new Texture2D(1, 1);
            tex.SetPixel(0, 0, color);
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 1, 1), new Vector2(0.5f, 0.5f));
        }
    }
}
